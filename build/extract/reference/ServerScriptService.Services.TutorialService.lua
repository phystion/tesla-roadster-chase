--!strict
-- TutorialService: a new player's first ride, played for real in the town with
-- Mia, an AI friend. Steps: drive -> win a stop (first-place bonus) -> radio ->
-- pick the next stop -> swap seats -> makeup in the moving car -> a mini show.
-- Finishing (or skipping) saves TutorialDone and sends them to the title screen
-- in the Glam Station lobby. The client only displays steps; the server decides
-- when each one is complete.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Stops = require(Shared.Stops)

local Services = script.Parent
local CarService = require(Services.CarService)
local FriendNpcService = require(Services.FriendNpcService)
local DataService = require(Services.DataService)
local RadioService = require(Services.RadioService)
local MakeupService = require(Services.MakeupService)
local ShowService = require(Services.ShowService)
local CharacterService = require(Services.CharacterService)

local TutorialService = {}

type Session = {
	player: Player,
	car: Model,
	friend: Model,
	step: string,
	token: number,
	signals: { [string]: boolean },
	startPos: Vector3,
	choice: string?,
}

local sessions: { [Player]: Session } = {}
local tokens = 0
local THEME = "pastel"

local function marker(name: string): BasePart?
	local town = workspace:FindFirstChild("Town")
	local markers = town and town:FindFirstChild("Markers")
	return markers and markers:FindFirstChild(name) :: BasePart?
end

local function groundCFrame(part: BasePart): CFrame
	local look = part.CFrame.LookVector
	local flatLook = Vector3.new(look.X, 0, look.Z).Unit
	return CFrame.lookAt(part.Position, part.Position + flatLook)
end

local function alive(s: Session, token: number): boolean
	return sessions[s.player] == s and s.token == token and s.player.Parent ~= nil and s.car.Parent ~= nil
end

local function send(s: Session, step: string, data: any?)
	s.step = step
	Net.fire(s.player, "TutorialEvent", step, data or {})
end

-- waits until `check()` is true (polled), the session ends, or `timeout`
local function waitUntil(s: Session, token: number, check: () -> boolean, timeout: number?): boolean
	local t0 = os.clock()
	while alive(s, token) do
		if check() then
			return true
		end
		if timeout and os.clock() - t0 > timeout then
			return false
		end
		task.wait(0.15)
	end
	return false
end

local function carSpeed(car: Model): number
	local ch = car.PrimaryPart
	if not ch then
		return 0
	end
	local v = ch.AssemblyLinearVelocity
	return Vector3.new(v.X, 0, v.Z).Magnitude
end

local function carFlatPos(car: Model): Vector3
	local p = (car.PrimaryPart :: BasePart).Position
	return Vector3.new(p.X, 0, p.Z)
end

function TutorialService:IsInTutorial(player: Player): boolean
	return sessions[player] ~= nil
end

local function finish(player: Player, skipped: boolean)
	local s = sessions[player]
	if s then
		sessions[player] = nil
		if s.car.Parent then
			CarService:Unseat(s.car)
			CarService:Despawn(s.car)
		end
		if s.friend.Parent then
			s.friend:Destroy()
		end
	end
	player:SetAttribute("InTutorial", nil)
	if not player.Parent then
		return
	end
	local data = DataService:Peek(player)
	local first = data ~= nil and not data.TutorialDone
	DataService:Update(player, function(d)
		d.TutorialDone = true
	end)
	if first then
		DataService:Reward(player, Config.Rewards.TutorialCoins, Config.Rewards.TutorialXP, "tutorial")
	end
	MakeupService:Clear(player)
	local lobby = workspace:FindFirstChild("Lobby")
	local spawn = lobby and lobby:FindFirstChild("LobbySpawn", true) :: BasePart?
	if spawn then
		CharacterService:MovePlayer(player, CFrame.new(spawn.Position + Vector3.new(math.random(-6, 6), 4, math.random(-4, 4))))
	end
	Net.fire(player, "TutorialEvent", "done", { skipped = skipped, coins = if first then Config.Rewards.TutorialCoins else 0 })
end

local function run(s: Session, token: number)
	local player = s.player
	local car = s.car
	local friendName = Config.TutorialFriend

	-- 1. hello
	send(s, "intro", { friend = friendName, theme = THEME })
	waitUntil(s, token, function()
		return s.signals.next == true
	end, 25)

	-- 2. drive
	car:SetAttribute("Frozen", nil)
	send(s, "drive", {})
	if not waitUntil(s, token, function()
		return (carFlatPos(car) - s.startPos).Magnitude > 60
	end) then
		return
	end

	-- 3. win a stop
	local cafe = Stops.ById.cafe
	car:SetAttribute("Destination", cafe.id)
	send(s, "stop", { stop = cafe.id })
	if not waitUntil(s, token, function()
		return (carFlatPos(car) - cafe.zone).Magnitude <= Stops.ZONE_RADIUS and carSpeed(car) <= Stops.ARRIVE_SPEED
	end) then
		return
	end
	car:SetAttribute("Destination", nil)
	car:SetAttribute("Visited_cafe", 1)
	car:SetAttribute("Bonus", Stops.bonusFor("cafe", 1))
	car:SetAttribute("SteadyUntil", workspace:GetServerTimeNow() + 600)
	Net.fire(player, "Arrival", { stop = cafe.id, rank = 1, bonus = Stops.bonusFor("cafe", 1), perk = cafe.perk, name = cafe.name, tutorial = true })
	task.wait(3.5)
	if not alive(s, token) then
		return
	end

	-- 4. radio
	send(s, "radio", {})
	if not waitUntil(s, token, function()
		return car:GetAttribute("RadioOn") == true
	end) then
		return
	end
	task.wait(2)

	-- 5. choose the next stop
	send(s, "choose", {})
	if not waitUntil(s, token, function()
		local d = car:GetAttribute("Destination")
		return type(d) == "string" and d ~= "cafe"
	end) then
		return
	end
	s.choice = car:GetAttribute("Destination")
	task.wait(1.5)
	if not alive(s, token) then
		return
	end

	-- 6. swap seats: Mia drives, the player does the makeup
	send(s, "swap", { stop = s.choice })
	task.wait(2.5)
	if not alive(s, token) then
		return
	end
	car:SetAttribute("Frozen", true)
	waitUntil(s, token, function()
		return carSpeed(car) < 2
	end, 4)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local friendHum = s.friend:FindFirstChildOfClass("Humanoid")
	if not hum or not friendHum then
		return
	end
	CarService:SetLocked(car, false)
	CarService:SeatHumanoid(car, friendHum, "Driver")
	CarService:SeatHumanoid(car, hum, "Artist")
	FriendNpcService:Play(s.friend, "Sit", true)
	CarService:SetLocked(car, true)
	local stop = Stops.ById[s.choice or "beauty"] or Stops.ById.beauty
	car:SetAttribute("AutopilotSpeed", 34)
	CarService:SetAutopilot(car, true, stop.zone)
	CarService:SetController(car, player)
	car:SetAttribute("Frozen", nil)

	-- 7. makeup in the moving car
	MakeupService:Clear(player)
	send(s, "makeup", { theme = THEME })
	if not waitUntil(s, token, function()
		return MakeupService:IsFinal(player)
	end) then
		return
	end
	local look = MakeupService:GetLook(player) or MakeupService:EmptyLook()

	-- 8. the mini show
	car:SetAttribute("Frozen", true)
	send(s, "show", {})
	task.wait(2)
	if not alive(s, token) then
		return
	end
	local crew = {
		id = 0,
		name = player.DisplayName .. " & " .. friendName,
		driver = "AI:" .. friendName,
		artist = player,
		kind = car:GetAttribute("CarKind"),
		car = car,
		npcs = { Driver = s.friend },
		ai = false,
		arrivals = { cafe = 1 },
		bonus = Stops.bonusFor("cafe", 1),
		firsts = 1,
		look = look,
		skill = 1,
	}
	local ride = {
		id = 100000 + (player.UserId % 100000),
		theme = THEME,
		crews = { crew },
		players = { player },
		startedAt = workspace:GetServerTimeNow(),
		endsAt = workspace:GetServerTimeNow(),
		taken = {},
		phase = "show",
		tutorial = true,
	}
	local ok, err = pcall(function()
		ShowService:Run(ride)
	end)
	if not ok then
		warn("[TutorialService] mini show failed:", err)
	end
	if sessions[player] == s and s.token == token then
		finish(player, false)
	end
end

function TutorialService:Begin(player: Player)
	if sessions[player] then
		return
	end
	local char = player.Character or player.CharacterAdded:Wait()
	local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
	local root = char:WaitForChild("HumanoidRootPart", 10)
	if not hum or not root or not player.Parent then
		return
	end
	local start = marker("TutorialStart")
	if not start then
		warn("[TutorialService] no Town.Markers.TutorialStart")
		return
	end
	player:SetAttribute("InTutorial", true)
	local cf = groundCFrame(start)
	local car = CarService:Spawn(Config.DefaultCar, cf, { ghost = true, name = player.Name .. "_Tutorial" })
	car:SetAttribute("Theme", THEME)
	car:SetAttribute("Tutorial", true)
	car:SetAttribute("CrewName", player.DisplayName .. " & " .. Config.TutorialFriend)
	car:SetAttribute("Frozen", true)
	CarService:MountHead(car)
	RadioService:Attach(car)
	local friend = FriendNpcService:Create(Config.TutorialFriend, cf + Vector3.new(0, 8, 0))
	local friendHum = friend:FindFirstChildOfClass("Humanoid") :: Humanoid
	CarService:SeatHumanoid(car, hum, "Driver")
	CarService:SeatHumanoid(car, friendHum, "Artist")
	FriendNpcService:Play(friend, "Sit", true)
	CarService:SetLocked(car, true)
	task.wait(0.4)
	CarService:SetController(car, player)
	tokens += 1
	local s: Session = {
		player = player,
		car = car,
		friend = friend,
		step = "intro",
		token = tokens,
		signals = {},
		startPos = Vector3.new(cf.Position.X, 0, cf.Position.Z),
		choice = nil,
	}
	sessions[player] = s
	task.spawn(function()
		local ok, err = pcall(run, s, s.token)
		if not ok then
			warn("[TutorialService] tutorial failed:", err)
			if sessions[player] == s then
				finish(player, true)
			end
		end
	end)
end

function TutorialService:Init()
	Net.on("TutorialStep", function(player, what)
		local s = sessions[player]
		if what == "replay" then
			if not s and player:GetAttribute("InRide") ~= true and player:GetAttribute("TutorialDone") == true then
				task.spawn(function()
					self:Begin(player)
				end)
			end
			return
		end
		if s and (what == "next" or what == "painted") then
			s.signals[what] = true
		end
	end)
	Net.on("TutorialSkip", function(player)
		if sessions[player] or player:GetAttribute("InTutorial") then
			finish(player, true)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		local s = sessions[p]
		if s then
			sessions[p] = nil
			if s.car.Parent then
				CarService:Unseat(s.car)
				CarService:Despawn(s.car)
			end
			if s.friend.Parent then
				s.friend:Destroy()
			end
		end
	end)
end

function TutorialService:Start()
	DataService:OnLoaded(function(player, data)
		if not data.TutorialDone then
			self:Begin(player)
		end
	end)
end

return TutorialService
