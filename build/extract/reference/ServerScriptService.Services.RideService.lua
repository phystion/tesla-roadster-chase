--!strict
-- RideService: one road trip at a time. Every ready crew gets a red car on the
-- start grid, the theme is revealed, and for RideSeconds drivers race to stops
-- (first arrivals earn bonus points and unlock perks for their glam artist)
-- while artists do the makeup in the moving car. When time is up the looks are
-- collected and ShowService runs the show; then everyone goes back to the lobby.
-- Quiet servers get AI friend crews so there is always someone to beat.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Stops = require(Shared.Stops)

local Services = script.Parent
local CarService = require(Services.CarService)
local FriendNpcService = require(Services.FriendNpcService)
local MakeupService = require(Services.MakeupService)
local RadioService = require(Services.RadioService)
local ShowService = require(Services.ShowService)
local CharacterService = require(Services.CharacterService)

local RideService = {}

export type RideCrew = {
	id: number,
	name: string,
	driver: any, -- Player or "AI:<name>"
	artist: any,
	kind: string,
	car: Model?,
	npcs: { [string]: Model }, -- role -> AI friend model
	ai: boolean, -- an all-AI rival crew
	arrivals: { [string]: number },
	bonus: number,
	firsts: number,
	look: buffer?,
	skill: number,
}

export type Ride = {
	id: number,
	theme: string,
	crews: { RideCrew },
	players: { Player },
	startedAt: number,
	endsAt: number,
	taken: { [string]: number },
	phase: string,
	tutorial: boolean,
}

local current: Ride? = nil
local endedListeners: { ({ number }) -> () } = {}
local rideCount = 0

local function isAi(m: any): boolean
	return type(m) == "string"
end

local function nameOf(m: any): string
	if isAi(m) then
		return string.sub(m, 4)
	end
	return (m :: Player).DisplayName
end

local function humans(crew: RideCrew): { Player }
	local list = {}
	for _, m in { crew.driver, crew.artist } do
		if m and not isAi(m) and (m :: Player).Parent then
			table.insert(list, m :: Player)
		end
	end
	return list
end

local function markers(name: string): { BasePart }
	local list = {}
	local town = workspace:FindFirstChild("Town")
	local folder = town and town:FindFirstChild("Markers")
	if folder then
		for _, m in folder:GetChildren() do
			if m.Name == name and m:IsA("BasePart") then
				table.insert(list, m)
			end
		end
	end
	return list
end

local function groundCFrame(part: BasePart): CFrame
	local look = part.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z).Unit
	return CFrame.lookAt(part.Position, part.Position + flat)
end

local function carsFolder(): Instance
	return workspace:FindFirstChild("Cars") or workspace
end

function RideService:IsRunning(): boolean
	return current ~= nil and not current.tutorial
end

function RideService:EndsAt(): number?
	return current and current.endsAt or nil
end

function RideService:IsInRide(player: Player): boolean
	return current ~= nil and table.find(current.players, player) ~= nil
end

function RideService:Current(): Ride?
	return current
end

function RideService:CrewOf(player: Player): RideCrew?
	if not current then
		return nil
	end
	for _, c in current.crews do
		if c.driver == player or c.artist == player then
			return c
		end
	end
	return nil
end

-- fn(crewIds) after a ride and its show finish
function RideService:OnEnded(fn: ({ number }) -> ())
	table.insert(endedListeners, fn)
end

local function driverIsAi(crew: RideCrew): boolean
	return isAi(crew.driver) or crew.driver == nil or not (crew.driver :: Player).Parent
end

-- An AI at the wheel heads for the nearest stop the crew has not visited yet.
local function chooseAiTarget(crew: RideCrew)
	local car = crew.car
	if not car or not car.PrimaryPart then
		return
	end
	local pos = car.PrimaryPart.Position
	local options = {}
	for _, stop in Stops.List do
		if not crew.arrivals[stop.id] then
			table.insert(options, { stop = stop, d = (Vector3.new(pos.X, 0, pos.Z) - stop.zone).Magnitude })
		end
	end
	if #options == 0 then
		car:SetAttribute("AutopilotTarget", nil)
		car:SetAttribute("Destination", nil)
		return
	end
	table.sort(options, function(a, b)
		return a.d < b.d
	end)
	local pick = options[math.random(1, math.min(2, #options))].stop
	car:SetAttribute("Destination", pick.id)
	car:SetAttribute("AutopilotTarget", pick.zone)
	car:SetAttribute("AutopilotArrived", nil)
end

local function arrive(ride: Ride, crew: RideCrew, stop)
	local car = crew.car :: Model
	local rank = (ride.taken[stop.id] or 0) + 1
	ride.taken[stop.id] = rank
	crew.arrivals[stop.id] = rank
	local bonus = Stops.bonusFor(stop.id, rank)
	crew.bonus += bonus
	if rank == 1 then
		crew.firsts += 1
	end
	car:SetAttribute("Visited_" .. stop.id, rank)
	car:SetAttribute("Bonus", crew.bonus)
	carsFolder():SetAttribute("Taken_" .. stop.id, rank)
	-- perks for this crew's glam artist for the rest of the ride
	for key, value in stop.unlocks do
		if key == "steady" then
			car:SetAttribute("SteadyUntil", workspace:GetServerTimeNow() + value)
		else
			car:SetAttribute(("Unlock_%s_%s"):format((string.gsub(key, "%d", "")), tostring(value)), true)
		end
	end
	if car:GetAttribute("Destination") == stop.id then
		car:SetAttribute("Destination", nil)
	end
	local info = { stop = stop.id, rank = rank, bonus = bonus, perk = stop.perk, name = stop.name }
	Net.fireList(humans(crew), "Arrival", info)
	if rank == 1 then
		for _, p in ride.players do
			if p.Parent and p ~= crew.driver and p ~= crew.artist then
				Net.fire(p, "Notify", "Info", ("%s got to %s first!"):format(crew.name, stop.name))
			end
		end
	end
	if driverIsAi(crew) then
		-- an AI friend parks for a treat before heading on (and gives humans a shot at firsts)
		task.delay(Config.Match.AiStopDwell + math.random() * 3, function()
			if current == ride then
				chooseAiTarget(crew)
			end
		end)
	end
end

local function seatMember(crew: RideCrew, member: any, role: string, cf: CFrame)
	local car = crew.car :: Model
	if isAi(member) then
		local npc = FriendNpcService:Create(string.sub(member, 4), cf + Vector3.new(0, 8, 0))
		crew.npcs[role] = npc
		CarService:SeatHumanoid(car, npc:FindFirstChildOfClass("Humanoid") :: Humanoid, role)
		FriendNpcService:Play(npc, "Sit", true)
	else
		local p = member :: Player
		local char = p.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then
			CarService:SeatHumanoid(car, hum, role)
		end
	end
end

local function spawnCrew(ride: Ride, crew: RideCrew, slot: CFrame)
	local car = CarService:Spawn(crew.kind, slot, { ghost = true, name = "Car_" .. crew.id })
	crew.car = car
	car:SetAttribute("CrewId", crew.id)
	car:SetAttribute("CrewName", crew.name)
	car:SetAttribute("Theme", ride.theme)
	car:SetAttribute("EndsAt", ride.endsAt)
	car:SetAttribute("RideId", ride.id)
	car:SetAttribute("Frozen", true)
	car:SetAttribute("Bonus", 0)
	car:SetAttribute("AutopilotSpeed", Config.Drive.AiSpeed)
	CarService:MountHead(car)
	RadioService:Attach(car)
	seatMember(crew, crew.driver, "Driver", slot)
	seatMember(crew, crew.artist, "Artist", slot)
	CarService:SetLocked(car, true)
	task.wait(0.3)
	if not isAi(crew.driver) then
		CarService:SetController(car, crew.driver)
	elseif not isAi(crew.artist) then
		-- the AI friend drives; the player's own client runs the autopilot (smooth for them)
		car:SetAttribute("Autopilot", true)
		CarService:SetController(car, crew.artist)
	else
		CarService:SetAiDriven(car, nil)
	end
end

local function aiCrews(count: number, taken: { [string]: boolean }): { RideCrew }
	local pool = {}
	for _, f in Config.Friends do
		if not taken[f.name] then
			table.insert(pool, f.name)
		end
	end
	local list = {}
	for i = 1, count do
		if #pool < 2 then
			break
		end
		local a = table.remove(pool, math.random(1, #pool)) :: string
		local b = table.remove(pool, math.random(1, #pool)) :: string
		table.insert(list, {
			id = -i,
			name = a .. " & " .. b,
			driver = "AI:" .. a,
			artist = "AI:" .. b,
			kind = Config.CarOrder[math.random(1, #Config.CarOrder)],
			car = nil,
			npcs = {},
			ai = true,
			arrivals = {},
			bonus = 0,
			firsts = 0,
			look = nil,
			skill = 0.35 + math.random() * 0.55,
		})
	end
	return list
end

local function collectLooks(ride: Ride)
	local waits = {}
	for _, crew in ride.crews do
		if isAi(crew.artist) or not (crew.artist :: Player).Parent then
			crew.look = MakeupService:AiLook(ride.theme, ride.id * 97 + crew.id, crew.skill)
		else
			local p = crew.artist :: Player
			table.insert(waits, task.spawn(function()
				crew.look = MakeupService:AwaitFinal(p, Config.Match.FinalLookWait) or MakeupService:EmptyLook()
			end))
		end
	end
	local t0 = os.clock()
	while os.clock() - t0 < Config.Match.FinalLookWait + 0.5 do
		local done = true
		for _, crew in ride.crews do
			if crew.look == nil then
				done = false
			end
		end
		if done then
			break
		end
		task.wait(0.1)
	end
end

local function cleanup(ride: Ride)
	local lobby = workspace:FindFirstChild("Lobby")
	local spawn = lobby and lobby:FindFirstChild("LobbySpawn", true) :: BasePart?
	for _, crew in ride.crews do
		if crew.car and crew.car.Parent then
			CarService:Unseat(crew.car)
			CarService:Despawn(crew.car)
		end
		for _, npc in crew.npcs do
			if npc.Parent then
				npc:Destroy()
			end
		end
	end
	for _, p in ride.players do
		if p.Parent then
			MakeupService:Clear(p)
			if spawn then
				local off = Vector3.new(math.random(-10, 10), 4, math.random(-6, 6))
				CharacterService:MovePlayer(p, CFrame.new(spawn.Position + off))
			end
		end
	end
	for _, stop in Stops.List do
		carsFolder():SetAttribute("Taken_" .. stop.id, nil)
	end
end

local function run(ride: Ride)
	-- grid
	local slots = markers("StartSlot")
	table.sort(slots, function(a, b)
		if math.abs(a.Position.X - b.Position.X) > 1 then
			return a.Position.X > b.Position.X
		end
		return a.Position.Z > b.Position.Z
	end)
	for i, crew in ride.crews do
		local slot = slots[(i - 1) % math.max(1, #slots) + 1]
		local cf = if slot then groundCFrame(slot) else CFrame.new(0, 1, 0)
		local ok, err = pcall(spawnCrew, ride, crew, cf)
		if not ok then
			warn("[RideService] could not spawn crew", crew.name, err)
		end
	end

	-- intro: theme reveal while the cars wait on the grid
	ride.phase = "intro"
	local now = workspace:GetServerTimeNow()
	local introEnds = now + Config.Match.IntroSeconds
	ride.endsAt = introEnds + Config.Match.RideSeconds
	local summary = {}
	for _, crew in ride.crews do
		if crew.car then
			crew.car:SetAttribute("EndsAt", ride.endsAt)
		end
		table.insert(summary, { id = crew.id, name = crew.name, ai = crew.ai })
	end
	Net.fireList(ride.players, "MatchEvent", "Intro", { theme = ride.theme, introEnds = introEnds, endsAt = ride.endsAt, crews = summary })
	task.wait(Config.Match.IntroSeconds)
	if current ~= ride then
		return
	end

	-- go!
	ride.phase = "ride"
	for _, crew in ride.crews do
		local car = crew.car
		if car then
			car:SetAttribute("Frozen", nil)
			if driverIsAi(crew) then
				chooseAiTarget(crew)
			end
		end
	end
	Net.fireList(ride.players, "MatchEvent", "Go", { endsAt = ride.endsAt })

	local warned = false
	while workspace:GetServerTimeNow() < ride.endsAt do
		task.wait(0.2)
		if current ~= ride then
			return
		end
		for _, crew in ride.crews do
			local car = crew.car
			local ch = car and car.PrimaryPart
			if not car or not ch or not car.Parent then
				continue
			end
			local p = ch.Position
			local v = ch.AssemblyLinearVelocity
			local speed = Vector3.new(v.X, 0, v.Z).Magnitude
			for _, stop in Stops.List do
				if not crew.arrivals[stop.id] then
					local d = (Vector3.new(p.X, 0, p.Z) - stop.zone).Magnitude
					if d <= Stops.ZONE_RADIUS and speed <= Stops.ARRIVE_SPEED then
						arrive(ride, crew, stop)
					end
				end
			end
			-- an AI driver that got stuck without a target picks one
			if driverIsAi(crew) and car:GetAttribute("AutopilotTarget") == nil then
				chooseAiTarget(crew)
			end
		end
		if not warned and ride.endsAt - workspace:GetServerTimeNow() <= Config.Match.WrapUpWarning then
			warned = true
			Net.fireList(ride.players, "MatchEvent", "WrapUp", { endsAt = ride.endsAt })
		end
	end

	-- time's up: stop the cars and collect every look
	ride.phase = "wrap"
	for _, crew in ride.crews do
		if crew.car then
			crew.car:SetAttribute("Frozen", true)
		end
	end
	Net.fireList(ride.players, "MatchEvent", "RideOver", {})
	collectLooks(ride)
	if current ~= ride then
		return
	end

	ride.phase = "show"
	local ok, err = pcall(function()
		ShowService:Run(ride)
	end)
	if not ok then
		warn("[RideService] show failed:", err)
	end
end

-- Starts a ride. crews: { { id, driver, artist, car } } from LobbyService (members are Players or "AI:<name>")
function RideService:Begin(crews: { any })
	if current then
		warn("[RideService] a ride is already running")
		return
	end
	rideCount += 1
	local theme = Config.Themes[math.random(1, #Config.Themes)].id
	local ride: Ride = {
		id = rideCount,
		theme = theme,
		crews = {},
		players = {},
		startedAt = workspace:GetServerTimeNow(),
		endsAt = workspace:GetServerTimeNow() + Config.Match.IntroSeconds + Config.Match.RideSeconds,
		taken = {},
		phase = "setup",
		tutorial = false,
	}
	local takenNames: { [string]: boolean } = {}
	for _, c in crews do
		local crew: RideCrew = {
			id = c.id,
			name = nameOf(c.driver) .. " & " .. nameOf(c.artist),
			driver = c.driver,
			artist = c.artist,
			kind = if Config.Cars[c.car] then c.car else Config.DefaultCar,
			car = nil,
			npcs = {},
			ai = false,
			arrivals = {},
			bonus = 0,
			firsts = 0,
			look = nil,
			skill = 0.6,
		}
		for _, m in { c.driver, c.artist } do
			if isAi(m) then
				takenNames[string.sub(m, 4)] = true
			else
				table.insert(ride.players, m)
			end
		end
		table.insert(ride.crews, crew)
	end
	local fill = math.max(0, Config.AiCrewsWhenQuiet - #ride.crews)
	for _, ai in aiCrews(fill, takenNames) do
		table.insert(ride.crews, ai)
	end
	current = ride
	for _, p in ride.players do
		p:SetAttribute("InRide", true)
	end
	task.spawn(function()
		local ok, err = pcall(run, ride)
		if not ok then
			warn("[RideService] ride failed:", err)
		end
		cleanup(ride)
		if current == ride then
			current = nil
		end
		local ids = {}
		for _, crew in ride.crews do
			if crew.id > 0 then
				table.insert(ids, crew.id)
			end
		end
		for _, p in ride.players do
			p:SetAttribute("InRide", nil)
		end
		Net.fireList(ride.players, "MatchEvent", "Ended", {})
		for _, fn in endedListeners do
			task.spawn(fn, ids)
		end
	end)
end

function RideService:Init()
	-- a rider who respawns mid-ride goes straight back to their seat
	local function watch(p: Player)
		p.CharacterAdded:Connect(function(char)
			local ride = current
			if not ride or ride.phase == "show" then
				return
			end
			local crew = self:CrewOf(p)
			if not crew or not crew.car then
				return
			end
			local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
			task.wait(0.5)
			if hum and crew.car and crew.car.Parent and current == ride and ride.phase ~= "show" then
				CarService:SeatHumanoid(crew.car, hum, if crew.driver == p then "Driver" else "Artist")
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		watch(p)
	end

	Players.PlayerRemoving:Connect(function(p)
		local ride = current
		if not ride then
			return
		end
		local i = table.find(ride.players, p)
		if i then
			table.remove(ride.players, i)
		end
		local crew = self:CrewOf(p)
		if crew and crew.driver == p and crew.car then
			-- CarService hands the car to the artist's client on autopilot
			task.delay(0.5, function()
				if current == ride then
					chooseAiTarget(crew)
				end
			end)
		end
	end)
end

function RideService:Start() end

return RideService
