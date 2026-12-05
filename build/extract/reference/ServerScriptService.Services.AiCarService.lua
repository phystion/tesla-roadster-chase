--!strict
-- AiCarService: drives the cars that have an AI friend at the wheel and no
-- player controlling them (AI crews in a quiet server). The server owns those
-- cars' physics and runs the same Shared/CarPhysics a player's client runs,
-- with the road-following autopilot as the input.

local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CarPhysics = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CarPhysics"))

local AiCarService = {}

local sims: { [Model]: CarPhysics.Car } = {}

local function wanted(model: Model): boolean
	local ch = model.PrimaryPart
	return model:GetAttribute("AiDriven") == true
		and model:GetAttribute("ControllerUserId") == nil
		and ch ~= nil
		and not ch.Anchored
		and model.Parent ~= nil
end

function AiCarService:Init() end

function AiCarService:Start()
	local cars: { [Model]: boolean } = {}
	local function add(m: Instance)
		if m:IsA("Model") then
			cars[m] = true
		end
	end
	for _, m in CollectionService:GetTagged("GlamCar") do
		add(m)
	end
	CollectionService:GetInstanceAddedSignal("GlamCar"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("GlamCar"):Connect(function(m)
		cars[m :: Model] = nil
		sims[m :: Model] = nil
	end)

	RunService.PreSimulation:Connect(function(dt)
		for model in cars do
			if wanted(model) then
				local s = sims[model]
				if not s then
					s = CarPhysics.new(model)
					sims[model] = s
				end
				assert(s)
				local throttle, steer = CarPhysics.autopilot(s)
				CarPhysics.step(s, dt, throttle, steer)
			elseif sims[model] then
				sims[model] = nil
			end
		end
	end)

	task.spawn(function()
		while true do
			task.wait(2)
			for _, s in sims do
				CarPhysics.refreshFilter(s)
			end
		end
	end)
end

return AiCarService
