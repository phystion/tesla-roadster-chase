--!nonstrict
-- PassengerController: ride along in another player's Roadster (2026-10-21, user: "make it so a
-- passenger can get in the car, only 1"). On foot next to someone else's car whose one
-- PassengerSeat is free, by its passenger (right) door, the HUD's ENTER (E, F, gamepad X, tap;
-- OnFootController) asks the server to seat you (RideCar, the owner's UserId; CharacterService:
-- the passenger door opens and shuts, you sit posed like the driver with your arms in your lap,
-- you never drive). While you ride, the HUD's EXIT (F, gamepad X, tap) gets you out by that door
-- (ExitCar), and CameraController gives you the driver's views from your seat (1st / 3rd person:
-- V, RB, the CAMERA button). The server checks everything again.
-- 2026-10-27 (user: "make it so player can get into passenger too"): the RIDE / EXIT
-- ProximityPrompts (hold E 0.3 s at the door, a text prompt on the seat) are gone; getting in
-- and out works like your own car, with the same buttons.
-- API: PassengerController.target() -> { owner: UserId, car: Model, dist: number }?  the nearest
--      free passenger door within RIDE_DISTANCE while you could ride (looked up every CHECK_EVERY s)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local player = Players.LocalPlayer
local PassengerController = {}

local DOOR = Vector3.new(3.4, -0.6, 0.2) -- chassis space, by the passenger (right) door
local RIDE_DISTANCE = 8 -- (the server allows 10 from its door point)
local CHECK_EVERY = 0.2

type Target = { owner: number, car: Model, dist: number }
local current: Target? = nil

local function seatPart(): Seat?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local s = hum and hum.SeatPart
	return if s and s:IsA("Seat") then s else nil
end

local function seatFree(car: Model): boolean
	local s = car:FindFirstChild("PassengerSeat")
	return s ~= nil and s:IsA("Seat") and s.Occupant == nil and s:FindFirstChild("SeatWeld") == nil
end

local function canRide(): boolean
	return (player:GetAttribute("ClientMode") or "OnFoot") == "OnFoot"
		and seatPart() == nil
		and player:GetAttribute("Cuffed") == nil
		and (player:GetAttribute("Heat") or 0) <= 0
end

local function rootPart(): BasePart?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local r = char and char:FindFirstChild("HumanoidRootPart")
	return if hum and hum.Health > 0 and r and r:IsA("BasePart") then r else nil
end

local function find(): Target?
	local root = rootPart()
	local cars = workspace:FindFirstChild("Cars")
	if not root or not cars or not canRide() then
		return nil
	end
	local best: Target? = nil
	for _, car in cars:GetChildren() do
		local ownerId = car:IsA("Model") and car:GetAttribute("Owner")
		local chassis = car:IsA("Model") and car.PrimaryPart
		if type(ownerId) == "number" and ownerId ~= player.UserId and car:GetAttribute("Police") ~= true and chassis
			and seatFree(car) and chassis.AssemblyLinearVelocity.Magnitude <= Config.OnFoot.ExitMaxSpeed then
			local d = (root.Position - chassis.CFrame:PointToWorldSpace(DOOR)).Magnitude
			if d <= RIDE_DISTANCE and (not best or d < best.dist) then
				best = { owner = ownerId, car = car, dist = d }
			end
		end
	end
	return best
end

function PassengerController.target(): Target?
	local t = current
	-- (a car that left, or a seat taken since the last look, no longer counts)
	if t and (not t.car.Parent or not seatFree(t.car) or not canRide()) then
		return nil
	end
	return t
end

function PassengerController.debugState()
	local t = PassengerController.target()
	local s = seatPart()
	return { target = t and t.owner, dist = t and t.dist, seat = s and s.Name }
end

function PassengerController:Init() end

function PassengerController:Start()
	local nextAt = 0
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now < nextAt then
			return
		end
		nextAt = now + CHECK_EVERY
		local ok, res = pcall(find)
		if ok then
			current = res
		else
			current = nil
			warn("[PassengerController]", res)
		end
	end)
end

return PassengerController
