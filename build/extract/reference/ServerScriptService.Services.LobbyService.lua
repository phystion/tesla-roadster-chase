--!strict
-- LobbyService: crews of two friends (a driver + a glam artist) in the Glam
-- Station lobby. Players pair up four ways: invite someone, FIND A FRIEND
-- (random pairing with another player who is searching), hop into a car bay
-- someone is already waiting in, or (Studio tests only) take an AI friend.
-- A full crew where everyone is ready joins the ride queue; the queue starts a
-- ride after a short countdown, pulling in every ready crew.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)

local Services = script.Parent
local DataService = require(Services.DataService)
local RideService = require(Services.RideService)

local LobbyService = {}

export type Member = any -- a Player, or "AI:<name>" for an AI friend
export type Crew = {
	id: number,
	driver: Member?,
	artist: Member?,
	ready: { [any]: boolean },
	car: string,
	searching: boolean,
	searchSince: number,
	bay: Model?,
	queued: boolean,
	inRide: boolean,
}

local crews: { [number]: Crew } = {}
local crewOf: { [Player]: Crew } = {}
local invites: { [Player]: { [number]: number } } = {} -- invitee -> from userId -> expires (os.clock)
local bayCrew: { [Model]: Crew } = {}
local bayConns: { [Player]: RBXScriptConnection } = {}
local nextId = 0
local countdownEndsAt: number? = nil

local function isAi(m: Member?): boolean
	return type(m) == "string"
end

local function aiName(m: Member): string
	return string.sub(m :: string, 4)
end

local function humansOf(crew: Crew): { Player }
	local list = {}
	for _, m in { crew.driver, crew.artist } do
		if m and not isAi(m) then
			table.insert(list, m :: Player)
		end
	end
	return list
end

local function isFull(crew: Crew): boolean
	return crew.driver ~= nil and crew.artist ~= nil
end

local function inTutorial(p: Player): boolean
	return p:GetAttribute("InTutorial") == true
end

local function memberInfo(m: Member?)
	if not m then
		return nil
	end
	if isAi(m) then
		return { ai = true, name = aiName(m), userId = 0, level = 1, title = "AI Friend" }
	end
	local p = m :: Player
	return {
		ai = false,
		name = p.DisplayName,
		userId = p.UserId,
		level = p:GetAttribute("Level") or 1,
		title = p:GetAttribute("Title") or "",
	}
end

local function snapshot(crew: Crew, viewer: Player)
	return {
		id = crew.id,
		driver = memberInfo(crew.driver),
		artist = memberInfo(crew.artist),
		readyDriver = crew.driver ~= nil and (isAi(crew.driver) or crew.ready[crew.driver] == true),
		readyArtist = crew.artist ~= nil and (isAi(crew.artist) or crew.ready[crew.artist] == true),
		car = crew.car,
		searching = crew.searching,
		queued = crew.queued,
		inRide = crew.inRide,
		mySeat = if crew.driver == viewer then "Driver" else "Artist",
		bay = if crew.bay then crew.bay:GetAttribute("BayId") else nil,
	}
end

local function refreshBay(bay: Model)
	local crew = bayCrew[bay]
	local n = 0
	if crew then
		n = (if crew.driver then 1 else 0) + (if crew.artist then 1 else 0)
	end
	local ready = crew ~= nil and crew.queued
	local count = bay:FindFirstChild("PumpScreen", true)
	local gui = count and count:FindFirstChild("BayGui")
	local label = gui and gui:FindFirstChild("Count") :: TextLabel?
	if label then
		label.Text = if ready then "GO!" else ("%d/2"):format(n)
	end
	local sign = bay:FindFirstChild("BaySign", true)
	if sign then
		for _, g in sign:GetChildren() do
			local l = g:FindFirstChild("Label") :: TextLabel?
			if l then
				l.Text = if ready then "READY!" else ("DUO  %d/2"):format(n)
			end
		end
	end
	bay:SetAttribute("Count", n)
end

local function push(crew: Crew)
	for _, p in humansOf(crew) do
		if p.Parent then
			Net.fire(p, "CrewUpdate", snapshot(crew, p))
		end
	end
	if crew.bay then
		refreshBay(crew.bay)
	end
end

local function queuedCrews(): { Crew }
	local list = {}
	for _, c in crews do
		if c.queued and not c.inRide then
			table.insert(list, c)
		end
	end
	table.sort(list, function(a, b)
		return a.id < b.id
	end)
	return list
end

local function broadcastState()
	local searching = 0
	for _, c in crews do
		if c.searching then
			searching += 1
		end
	end
	local state = {
		riding = RideService:IsRunning(),
		rideEndsAt = RideService:EndsAt(),
		countdown = countdownEndsAt,
		queued = #queuedCrews(),
		searching = searching,
		players = #Players:GetPlayers(),
	}
	Net.fireAll("LobbyState", state)
end

local function updateQueue()
	local list = queuedCrews()
	if #list == 0 or RideService:IsRunning() then
		countdownEndsAt = nil
	else
		local now = workspace:GetServerTimeNow()
		if not countdownEndsAt then
			countdownEndsAt = now + Config.Match.QueueCountdown
		end
		if #list >= Config.Match.MaxTeams then
			countdownEndsAt = math.min(countdownEndsAt :: number, now + Config.Match.FullCountdown)
		end
	end
	broadcastState()
end

local function evaluate(crew: Crew)
	local was = crew.queued
	local ok = isFull(crew) and not crew.inRide
	if ok then
		for _, p in humansOf(crew) do
			if not crew.ready[p] then
				ok = false
			end
		end
	end
	crew.queued = ok
	if was ~= ok then
		updateQueue()
	end
end

local function newCrew(player: Player): Crew
	nextId += 1
	local data = DataService:Peek(player)
	local crew: Crew = {
		id = nextId,
		driver = player,
		artist = nil,
		ready = {},
		car = (data and data.Car) or Config.DefaultCar,
		searching = false,
		searchSince = 0,
		bay = nil,
		queued = false,
		inRide = false,
	}
	crews[crew.id] = crew
	crewOf[player] = crew
	return crew
end

local function dissolve(crew: Crew)
	crews[crew.id] = nil
	if crew.bay then
		bayCrew[crew.bay] = nil
		refreshBay(crew.bay)
		crew.bay = nil
	end
end

local function standUp(player: Player)
	local conn = bayConns[player]
	if conn then
		conn:Disconnect()
		bayConns[player] = nil
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum and hum.SeatPart and hum.SeatPart:IsDescendantOf(workspace:FindFirstChild("Lobby") or workspace) then
		hum.Sit = false
		local weld = hum.SeatPart:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
	end
end

-- Removes `player` from their crew; the friend left behind keeps the crew.
local function leaveCrew(player: Player, quiet: boolean?)
	local crew = crewOf[player]
	if not crew then
		return
	end
	if crew.inRide then
		return
	end
	crewOf[player] = nil
	crew.ready[player] = nil
	standUp(player)
	if crew.driver == player then
		crew.driver = crew.artist
		crew.artist = nil
	elseif crew.artist == player then
		crew.artist = nil
	end
	-- an AI friend never stays on its own
	if crew.driver and isAi(crew.driver) then
		crew.driver = nil
	end
	local left = humansOf(crew)
	if #left == 0 then
		dissolve(crew)
	else
		crew.queued = false
		for p in crew.ready do
			crew.ready[p] = nil
		end
		push(crew)
		if not quiet then
			for _, p in left do
				Net.fire(p, "Notify", "Info", ("%s left your crew"):format(player.DisplayName))
			end
		end
	end
	if player.Parent then
		local solo = newCrew(player)
		push(solo)
	end
	updateQueue()
end

-- Puts `player` into `crew`'s free seat.
local function joinCrew(player: Player, crew: Crew): boolean
	if isFull(crew) or crew.inRide then
		return false
	end
	local old = crewOf[player]
	if old and old ~= crew then
		if #humansOf(old) > 1 then
			leaveCrew(player, false)
			old = crewOf[player]
		end
		if old then
			crewOf[player] = nil
			dissolve(old)
		end
	end
	if crew.driver == nil then
		crew.driver = player
	else
		crew.artist = player
	end
	crewOf[player] = crew
	crew.searching = false
	crew.ready = {}
	crew.queued = false
	push(crew)
	updateQueue()
	return true
end

local function seatInBay(player: Player, bay: Model, role: string)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local car = bay:FindFirstChild("BayCar")
	local seat = car and car:FindFirstChild(if role == "Driver" then "DriverSeat" else "PassengerSeat", true) :: Seat?
	if not hum or not seat then
		return
	end
	if seat.Occupant and seat.Occupant ~= hum then
		return
	end
	seat:Sit(hum)
	local old = bayConns[player]
	if old then
		old:Disconnect()
	end
	bayConns[player] = hum:GetPropertyChangedSignal("SeatPart"):Connect(function()
		if hum.SeatPart == nil then
			local conn = bayConns[player]
			if conn then
				conn:Disconnect()
				bayConns[player] = nil
			end
			local crew = crewOf[player]
			if crew and crew.bay == bay and not crew.inRide then
				-- stepped out of the bay car: leave the bay (and a crew made there)
				if #humansOf(crew) > 1 then
					leaveCrew(player)
				else
					bayCrew[bay] = nil
					crew.bay = nil
					crew.ready[player] = nil
					evaluate(crew)
					refreshBay(bay)
					push(crew)
				end
			end
		end
	end)
end

local function onBayPrompt(bay: Model, player: Player)
	if inTutorial(player) or RideService:IsInRide(player) then
		return
	end
	local mine = crewOf[player] or newCrew(player)
	local waiting = bayCrew[bay]
	if waiting == mine then
		return
	end
	if waiting then
		if isFull(waiting) then
			Net.fire(player, "Notify", "Info", "This bay is full - try another one!")
			return
		end
		if isFull(mine) then
			Net.fire(player, "Notify", "Info", "You already have a crew! Leave it first to ride with someone new.")
			return
		end
		if joinCrew(player, waiting) then
			local role = if waiting.driver == player then "Driver" else "Artist"
			seatInBay(player, bay, role)
			for _, p in humansOf(waiting) do
				waiting.ready[p] = true
				Net.fire(p, "Notify", "Success", "Crew ready! The ride starts soon.")
			end
			evaluate(waiting)
			push(waiting)
		end
		return
	end
	-- an empty bay: wait here for a friend
	if mine.bay then
		bayCrew[mine.bay] = nil
		refreshBay(mine.bay)
	end
	bayCrew[bay] = mine
	mine.bay = bay
	mine.searching = false
	seatInBay(player, bay, if mine.driver == player then "Driver" else "Artist")
	mine.ready[player] = true
	evaluate(mine)
	push(mine)
	if not isFull(mine) then
		Net.fire(player, "Notify", "Info", "Waiting for a friend to hop in!")
	end
end

local function setupBays()
	for _, bay in CollectionService:GetTagged("CarBay") do
		if not bay:IsA("Model") then
			continue
		end
		local car = bay:FindFirstChild("BayCar")
		local chassis = car and (car :: Model).PrimaryPart
		if not chassis then
			continue
		end
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "HopIn"
		prompt.ActionText = "Hop in!"
		prompt.ObjectText = "Duo bay " .. tostring(bay:GetAttribute("BayId") or "")
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 14
		prompt.RequiresLineOfSight = false
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.Parent = chassis
		prompt.Triggered:Connect(function(player)
			onBayPrompt(bay :: Model, player)
		end)
		refreshBay(bay :: Model)
	end
end

local function pairSearching()
	local solo: { Crew } = {}
	for _, c in crews do
		if c.searching and not isFull(c) and not c.inRide then
			table.insert(solo, c)
		end
	end
	table.sort(solo, function(a, b)
		return a.searchSince < b.searchSince
	end)
	while #solo >= 2 do
		local a = table.remove(solo, 1) :: Crew
		local b = table.remove(solo, 1) :: Crew
		local joiner = humansOf(b)[1]
		if joiner and joinCrew(joiner, a) then
			for _, p in humansOf(a) do
				local other = if p == a.driver then a.artist else a.driver
				Net.fire(p, "Notify", "Success", ("You found a friend: %s!"):format(memberInfo(other).name))
			end
		end
	end
	-- Studio test: nobody else here, so an AI friend takes the empty seat
	if RunService:IsStudio() and Config.StudioSoloWithAI then
		local now = os.clock()
		for _, c in solo do
			if c.searching and now - c.searchSince >= Config.Lobby.FindPairDelay then
				local friend = Config.Friends[math.random(2, #Config.Friends)]
				c.artist = "AI:" .. friend.name
				c.searching = false
				c.ready = {}
				push(c)
				for _, p in humansOf(c) do
					Net.fire(p, "Notify", "Success", ("%s (AI friend) joined your crew - Studio test"):format(friend.name))
				end
			end
		end
	end
end

local function startRide()
	local list = queuedCrews()
	if #list == 0 then
		countdownEndsAt = nil
		return
	end
	countdownEndsAt = nil
	local picked = {}
	for i = 1, math.min(#list, Config.Match.MaxTeams) do
		local c = list[i]
		c.inRide = true
		c.queued = false
		if c.bay then
			bayCrew[c.bay] = nil
			refreshBay(c.bay)
			c.bay = nil
		end
		for _, p in humansOf(c) do
			local conn = bayConns[p]
			if conn then
				conn:Disconnect()
				bayConns[p] = nil
			end
		end
		table.insert(picked, { id = c.id, driver = c.driver, artist = c.artist, car = c.car })
		push(c)
	end
	RideService:Begin(picked)
	broadcastState()
end

function LobbyService:GetCrew(player: Player): Crew?
	return crewOf[player]
end

function LobbyService:Init()
	Net.on("CrewFind", function(player, on)
		if inTutorial(player) or RideService:IsInRide(player) then
			return
		end
		local crew = crewOf[player] or newCrew(player)
		if isFull(crew) then
			Net.fire(player, "Notify", "Info", "You already have a friend in your crew!")
			push(crew)
			return
		end
		crew.searching = on
		crew.searchSince = os.clock()
		push(crew)
		broadcastState()
	end)

	Net.on("CrewInvite", function(player, userId)
		local target = Players:GetPlayerByUserId(userId)
		if not target or target == player then
			return
		end
		if inTutorial(player) or RideService:IsInRide(player) then
			return
		end
		local mine = crewOf[player] or newCrew(player)
		if isFull(mine) then
			Net.fire(player, "Notify", "Info", "Your crew is already full!")
			return
		end
		if inTutorial(target) or RideService:IsInRide(target) then
			Net.fire(player, "Notify", "Info", ("%s is busy right now"):format(target.DisplayName))
			return
		end
		local theirs = crewOf[target]
		if theirs and isFull(theirs) then
			Net.fire(player, "Notify", "Info", ("%s already has a crew"):format(target.DisplayName))
			return
		end
		local list = invites[target] or {}
		invites[target] = list
		list[player.UserId] = os.clock() + Config.Lobby.InviteTimeout
		Net.fire(target, "InviteReceived", {
			from = player.UserId,
			name = player.DisplayName,
			level = player:GetAttribute("Level") or 1,
			title = player:GetAttribute("Title") or "",
			expires = Config.Lobby.InviteTimeout,
		})
		Net.fire(player, "Notify", "Success", ("Invite sent to %s!"):format(target.DisplayName))
	end)

	Net.on("CrewRespond", function(player, fromUserId, accept)
		local list = invites[player]
		local expires = list and list[fromUserId]
		if not expires then
			return
		end
		list[fromUserId] = nil
		local from = Players:GetPlayerByUserId(fromUserId)
		if not from then
			return
		end
		if not accept then
			Net.fire(from, "Notify", "Info", ("%s said maybe next time"):format(player.DisplayName))
			return
		end
		if os.clock() > expires then
			Net.fire(player, "Notify", "Info", "That invite expired")
			return
		end
		local crew = crewOf[from]
		if not crew or isFull(crew) or crew.inRide or RideService:IsInRide(player) then
			Net.fire(player, "Notify", "Info", "That crew is full now")
			return
		end
		if joinCrew(player, crew) then
			Net.fire(from, "Notify", "Success", ("%s joined your crew!"):format(player.DisplayName))
			Net.fire(player, "Notify", "Success", ("You joined %s's crew!"):format(from.DisplayName))
		end
	end)

	Net.on("CrewLeave", function(player)
		leaveCrew(player)
	end)

	Net.on("CrewSwap", function(player)
		local crew = crewOf[player]
		if not crew or crew.inRide or not isFull(crew) then
			return
		end
		crew.driver, crew.artist = crew.artist, crew.driver
		crew.ready = {}
		crew.queued = false
		updateQueue()
		push(crew)
		for _, p in humansOf(crew) do
			local seat = if crew.driver == p then "the DRIVER" else "the GLAM ARTIST"
			Net.fire(p, "Notify", "Info", "Swapped! You're " .. seat)
		end
	end)

	Net.on("CrewReady", function(player, on)
		local crew = crewOf[player]
		if not crew or crew.inRide then
			return
		end
		if on and not isFull(crew) then
			Net.fire(player, "Notify", "Info", "You need a friend first - invite someone or FIND A FRIEND")
			return
		end
		crew.ready[player] = on or nil
		evaluate(crew)
		push(crew)
	end)

	Net.on("CrewSetCar", function(player, kind)
		if not Config.Cars[kind] then
			return
		end
		DataService:Update(player, function(d)
			d.Car = kind
		end)
		local crew = crewOf[player]
		if crew and crew.driver == player and not crew.inRide then
			crew.car = kind
			push(crew)
		end
	end)

	Net.handle("GetLobbyPlayers", function(player)
		local list = {}
		for _, p in Players:GetPlayers() do
			if p ~= player then
				local c = crewOf[p]
				table.insert(list, {
					userId = p.UserId,
					name = p.DisplayName,
					level = p:GetAttribute("Level") or 1,
					title = p:GetAttribute("Title") or "",
					hasCrew = c ~= nil and isFull(c),
					searching = c ~= nil and c.searching,
					busy = inTutorial(p) or RideService:IsInRide(p),
				})
			end
		end
		return list
	end)

	Players.PlayerRemoving:Connect(function(p)
		leaveCrew(p, false)
		crewOf[p] = nil
		invites[p] = nil
		local conn = bayConns[p]
		if conn then
			conn:Disconnect()
			bayConns[p] = nil
		end
		task.defer(updateQueue)
	end)
end

function LobbyService:Start()
	setupBays()
	local function onPlayer(p: Player)
		if not crewOf[p] then
			newCrew(p)
		end
		task.spawn(function()
			DataService:Get(p, 20)
			local crew = crewOf[p]
			if crew and p.Parent then
				local d = DataService:Peek(p)
				if d and crew.driver == p then
					crew.car = d.Car
				end
				push(crew)
				broadcastState()
			end
		end)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		onPlayer(p)
	end

	RideService:OnEnded(function(ids: { number })
		for _, id in ids do
			local crew = crews[id]
			if crew then
				crew.inRide = false
				crew.queued = false
				crew.ready = {}
				-- an AI friend only rides once; a real friend stays in the crew
				if crew.artist and isAi(crew.artist) then
					crew.artist = nil
				end
				if #humansOf(crew) == 0 then
					dissolve(crew)
				else
					push(crew)
				end
			end
		end
		updateQueue()
	end)

	task.spawn(function()
		while true do
			task.wait(0.5)
			pairSearching()
			local now = os.clock()
			for _, list in invites do
				for from, t in list do
					if now > t then
						list[from] = nil
					end
				end
			end
			if countdownEndsAt and workspace:GetServerTimeNow() >= countdownEndsAt and not RideService:IsRunning() then
				startRide()
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(5)
			broadcastState()
		end
	end)
end

return LobbyService
