--!strict
-- CoinService: checks and counts coin pick-ups (Shared/CoinConfig; Controllers/CoinController draws them). A
-- player's client says "I took coin n"; it counts if that coin is up for them (each player's coins come back
-- CoinConfig.RespawnAfter s after they took them), their car or character is near it and they have a coin quest open
-- (clients draw coins only then). Quests count coins (ProgressionService, metric coins); nothing else is paid.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CoinConfig = require(Shared.CoinConfig)
local ProgressConfig = require(Shared.ProgressConfig)
local Net = require(Shared.Net)
local DataService = require(script.Parent.DataService)

local CoinService = {}
CoinService.debug = { ok = 0, tooFar = 0, notUp = 0, noQuest = 0 } -- (tests)

local taken: { [Player]: { [number]: number } } = {} -- coin -> os.clock() it was taken

local function svc(name: string): any
	local m = script.Parent:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m)
	return if ok then mod else nil
end

-- Is this body near enough to the coin, as the server sees it (a moving car a moment late)?
local function near(body: BasePart?, at: Vector3): boolean
	if not body then
		return false
	end
	local d = body.Position - at
	local reach = CoinConfig.ServerReach + body.AssemblyLinearVelocity.Magnitude * CoinConfig.ServerPerSpeed
	return Vector3.new(d.X, 0, d.Z).Magnitude <= reach and math.abs(d.Y) <= reach
end

local function onCoin(player: Player, i: number)
	local at = CoinConfig.points()[i]
	if not at then
		return
	end
	if not ProgressConfig.questOpen(DataService:get(player), "coins") then
		CoinService.debug.noQuest += 1
		return
	end
	local mine = taken[player]
	if not mine then
		mine = {}
		taken[player] = mine
	end
	local now = os.clock()
	-- (2 s of slack: a client's own timer starts a moment before this one)
	if now - (mine[i] or -math.huge) < CoinConfig.RespawnAfter - 2 then
		CoinService.debug.notUp += 1
		return
	end
	local VS = svc("VehicleService")
	local car = VS and VS:getCar(player)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not near(car and car.PrimaryPart, at) and not near(if root and root:IsA("BasePart") then root else nil, at) then
		CoinService.debug.tooFar += 1
		return
	end
	mine[i] = now
	CoinService.debug.ok += 1
	local PG = svc("ProgressionService")
	if PG then
		pcall(PG.record, PG, player, "coins", 1)
	end
end

function CoinService:Init()
	Net.on("Coin", onCoin)
	Players.PlayerRemoving:Connect(function(player)
		taken[player] = nil
	end)
end

return CoinService
