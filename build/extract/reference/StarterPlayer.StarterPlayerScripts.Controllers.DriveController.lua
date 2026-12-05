--!strict
-- DriveController: runs the car this client controls (the server hands us
-- network ownership of it). Input comes from the driver's VehicleSeat (keyboard
-- / gamepad), the touch pedals (DriveHud), or the road-following autopilot
-- (an AI friend driving while we do makeup, or a driver who left).
-- The simulation itself is Shared/CarPhysics, the same code the server runs
-- for AI-driven cars.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CarPhysics = require(Shared.CarPhysics)

local player = Players.LocalPlayer

local DriveController = {}

local sim: CarPhysics.Car? = nil
local touch = { active = false, throttle = 0, steer = 0 }
local listeners: { (string, any) -> () } = {}

local function emit(what: string, data: any)
	for _, fn in listeners do
		task.spawn(fn, what, data)
	end
end

function DriveController:On(fn: (string, any) -> ())
	table.insert(listeners, fn)
end

function DriveController:SetTouch(active: boolean, throttle: number?, steerIn: number?)
	touch.active = active
	touch.throttle = throttle or 0
	touch.steer = steerIn or 0
end

function DriveController:GetCar(): Model?
	return if sim then sim.model else nil
end

function DriveController:GetSpeed(): number
	return if sim then sim.speed else 0
end

function DriveController:GetSteer(): number
	return if sim then sim.steer else 0
end

function DriveController:IsGrounded(): boolean
	return if sim then sim.grounded else true
end

local function isLocalDriver(model: Model): boolean
	return model:GetAttribute("DriverUserId") == player.UserId
end

function DriveController:IsDriving(): boolean
	return sim ~= nil and isLocalDriver(sim.model) and sim.model:GetAttribute("Autopilot") ~= true
end

function DriveController:GetTelemetry()
	return CarPhysics.telemetry(sim)
end

local function blockJump()
	return Enum.ContextActionResult.Sink
end

local function attach(model: Model)
	if sim and sim.model == model then
		return
	end
	if not model.PrimaryPart then
		return
	end
	sim = CarPhysics.new(model)
	ContextActionService:BindActionAtPriority("GlamBlockJump", blockJump, false, Enum.ContextActionPriority.High.Value + 10, Enum.PlayerActions.CharacterJump)
	emit("attached", model)
end

local function detach()
	if not sim then
		return
	end
	local old = sim.model
	sim = nil
	ContextActionService:UnbindAction("GlamBlockJump")
	emit("detached", old)
end

local function check(model: Model)
	if model:GetAttribute("ControllerUserId") == player.UserId then
		attach(model)
	elseif sim and sim.model == model then
		detach()
	end
end

local function step(dt: number)
	local s = sim
	if not s then
		return
	end
	local model = s.model
	if not model.Parent or not s.chassis.Parent then
		detach()
		return
	end
	local throttle, steerIn = 0, 0
	if model:GetAttribute("Autopilot") == true then
		throttle, steerIn = CarPhysics.autopilot(s)
	elseif isLocalDriver(model) then
		local seat = model:FindFirstChild("DriverSeat", true) :: VehicleSeat?
		if seat then
			throttle = seat.ThrottleFloat
			steerIn = seat.SteerFloat
		end
		if touch.active then
			throttle = touch.throttle
			steerIn = touch.steer
		end
	end
	CarPhysics.step(s, dt, throttle, steerIn)
end

function DriveController:Init() end

function DriveController:Start()
	local function watch(model: Instance)
		if not model:IsA("Model") then
			return
		end
		model:GetAttributeChangedSignal("ControllerUserId"):Connect(function()
			check(model)
		end)
		check(model)
	end
	for _, m in CollectionService:GetTagged("GlamCar") do
		watch(m)
	end
	CollectionService:GetInstanceAddedSignal("GlamCar"):Connect(watch)
	CollectionService:GetInstanceRemovedSignal("GlamCar"):Connect(function(m)
		if sim and m == sim.model then
			detach()
		end
	end)
	RunService.PreSimulation:Connect(step)
	task.spawn(function()
		while true do
			task.wait(2)
			if sim then
				CarPhysics.refreshFilter(sim)
			end
		end
	end)
end

return DriveController
