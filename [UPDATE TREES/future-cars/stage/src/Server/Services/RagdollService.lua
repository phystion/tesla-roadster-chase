--!strict
-- RagdollService (feel agent, 2026-10-21; user: "make it so player if gets hit by a car flys and
-- ragdolls and the other car gets hit too"). Numbers: CarFeelConfig.PedHit.
--
-- The person who got hit detects it on their own client (it sees every car where it is drawn:
-- traffic is client-side) and sends PedHit(kind, ref, speed). Here we check it is plausible,
-- swap their joints for ball sockets (Shared/Ragdoll, so EVERY client sees the limp body; the
-- owner's client keeps simulating it and launches it), mark the character with attribute
-- "Ragdoll" = server time it ends, and put the joints back after that. Then PedHitFx tells
-- every client to thud at the spot (and the car's driver to react if their own client missed
-- it). A police car that hit someone loses speed here (server physics). Never damage or death.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Ragdoll = require(Shared:WaitForChild("Ragdoll"))
local CarFeelConfig = require(Shared:WaitForChild("CarFeelConfig"))
local SafeZone = require(Shared:WaitForChild("SafeZone"))

local PH = CarFeelConfig.PedHit

local RagdollService = {}

type Rec = { char: Model, endsAt: number, token: number }
local active: { [Player]: Rec } = {}
local lastEnd: { [Player]: number } = {}
local tokens = 0

local function policeService(): any
	local ok, m = pcall(function()
		return require(script.Parent:FindFirstChild("PoliceService") :: ModuleScript)
	end)
	return if ok then m else nil
end

local function finish(player: Player, rec: Rec)
	if active[player] ~= rec then
		return
	end
	active[player] = nil
	lastEnd[player] = os.clock()
	if rec.char.Parent then
		Ragdoll.unrig(rec.char)
		rec.char:SetAttribute("Ragdoll", nil)
	end
end

-- a police car that ran someone over loses speed (it is server physics); the chase agent's
-- PoliceService can take over with :pedestrianHit(car, speed) if it has one
local function slowCop(car: Model, speed: number)
	local ps = policeService()
	if ps and type(ps.pedestrianHit) == "function" then
		pcall(ps.pedestrianHit, ps, car, speed)
		return
	end
	local loss = math.clamp(PH.CarLossBase + speed * PH.CarLossPerSpeed, 0, PH.CarLossMax)
	for _, p in car:GetDescendants() do
		if p:IsA("BasePart") and not p.Anchored and p.AssemblyRootPart == p then
			local v = p.AssemblyLinearVelocity
			p.AssemblyLinearVelocity = Vector3.new(v.X * (1 - loss), v.Y + PH.CarHop, v.Z * (1 - loss))
		end
	end
end

local function onHit(player: Player, kind: string, ref: any, speed: number)
	if speed < PH.MinSpeed * 0.8 or speed > 600 then
		return
	end
	if active[player] or os.clock() - (lastEnd[player] or -math.huge) < PH.Cooldown * 0.5 then
		return
	end
	if player:GetAttribute("Cuffed") ~= nil or player:GetAttribute("Seat") ~= nil then
		return
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not char or not hum or not root or hum.Health <= 0 or hum.SeatPart then
		return
	end
	if SafeZone.at(root.Position) then
		return -- the spawn lot is a safe zone: nothing knocks you down there
	end
	local car: Model? = nil
	if kind == "Car" then
		local cars = workspace:FindFirstChild("Cars")
		if typeof(ref) ~= "Instance" or not ref:IsA("Model") or not cars or ref.Parent ~= cars then
			return
		end
		local m = ref :: Model
		if m:GetAttribute("Owner") == player.UserId and m:GetAttribute("Police") ~= true then
			return -- never your own car
		end
		local pp = m.PrimaryPart
		if not pp or (pp.Position - root.Position).Magnitude > 40 then
			return
		end
		car = m
	elseif kind == "Traffic" then
		if type(ref) ~= "number" then
			return
		end
	else
		return
	end
	if not Ragdoll.rig(char) then
		return
	end
	local dur = math.clamp(PH.TimeBase + speed * PH.TimePerSpeed, PH.TimeMin, PH.TimeMax)
	tokens += 1
	local rec: Rec = { char = char, endsAt = workspace:GetServerTimeNow() + dur, token = tokens }
	active[player] = rec
	char:SetAttribute("Ragdoll", rec.endsAt)
	task.delay(dur, finish, player, rec)
	if car and car:GetAttribute("Police") == true then
		slowCop(car, speed)
	end
	Net.fireAll("PedHitFx", {
		victim = player,
		car = car,
		traffic = if kind == "Traffic" then ref else nil,
		pos = root.Position,
		speed = speed,
	})
end

function RagdollService:Init()
	Net.on("PedHit", onHit)
	Players.PlayerRemoving:Connect(function(p)
		active[p] = nil
		lastEnd[p] = nil
	end)
	-- a character that dies or respawns mid-ragdoll: forget it (the new one starts clean)
	Players.PlayerAdded:Connect(function(p)
		p.CharacterAdded:Connect(function()
			active[p] = nil
		end)
	end)
	for _, p in Players:GetPlayers() do
		p.CharacterAdded:Connect(function()
			active[p] = nil
		end)
	end
end

function RagdollService:Start()
	-- (after every service's Init has registered its own groups: the limbs touch only the world. Clients rig the
	-- pedestrians they throw, PedController, and can't register a group themselves)
	Ragdoll.ensureGroup()
end

-- Studio tests: ragdoll a player as if hit (kind "Traffic", no car)
function RagdollService:debugHit(player: Player, speed: number?)
	onHit(player, "Traffic", 0, speed or 60)
end

return RagdollService
