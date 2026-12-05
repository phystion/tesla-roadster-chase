--!strict
-- CarFxService: mirrors the few engine-state values other players need to hear and see your
-- car right (2026-10-20 feel pass). The driver's client owns the gearbox; on change only it
-- sends CarFx(kind, value) (NetDefs: rate-limited, typed), and this service validates it and
-- sets an attribute on that player's own car, which replicates to everyone:
--   "Gear"       -> Gear (integer -1..8): forward / reverse (single-speed since 2026-10-28; with a
--                   gearbox: shift sounds, pops, flames, rpm estimate)
--   "Load"       -> EngineLoad (0 | 1): on / off-throttle engine layer, lift-off crackle
-- ("Mode" -> DriveMode went with the drive modes on 2026-10-28.)
-- No per-frame traffic: a full-throttle run is about one Gear and two Load messages per shift.
-- The last values are kept per player and put on every new car (respawns, garage).
-- Nothing here changes what the server judges (top speed, upgrades), so there is nothing to
-- cheat with; values out of range are dropped.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))

local CarFxService = {}

type Memo = { Gear: number?, EngineLoad: number? }
local memo: { [Player]: Memo } = {}

local function carOf(player: Player): Model?
	local cars = workspace:FindFirstChild("Cars")
	if not cars then
		return nil
	end
	for _, m in cars:GetChildren() do
		if m:IsA("Model") and m:GetAttribute("Owner") == player.UserId and m:GetAttribute("Police") ~= true then
			return m
		end
	end
	return nil
end

local function apply(car: Model, m: Memo)
	for k, v in m :: any do
		if car:GetAttribute(k) ~= v then
			car:SetAttribute(k, v)
		end
	end
end

function CarFxService:Init()
	Net.on("CarFx", function(player: Player, kind: string, value: number)
		local m = memo[player]
		if not m then
			m = {}
			memo[player] = m
		end
		if kind == "Gear" then
			if value ~= math.floor(value) or value < -1 or value > 8 then
				return
			end
			m.Gear = value
		elseif kind == "Load" then
			if value ~= 0 and value ~= 1 then
				return
			end
			m.EngineLoad = value
		else
			return
		end
		local car = carOf(player)
		if car then
			apply(car, m)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		memo[p] = nil
	end)
end

function CarFxService:Start()
	local cars = workspace:WaitForChild("Cars")
	cars.ChildAdded:Connect(function(car)
		if not car:IsA("Model") then
			return
		end
		task.defer(function()
			local owner = car:GetAttribute("Owner")
			local p = if type(owner) == "number" then Players:GetPlayerByUserId(owner) else nil
			local m = p and memo[p]
			if m and car.Parent and car:GetAttribute("Police") ~= true then
				apply(car, m)
			end
		end)
	end)
end

return CarFxService
