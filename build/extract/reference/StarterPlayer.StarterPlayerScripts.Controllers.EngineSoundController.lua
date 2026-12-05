--!strict
-- EngineSoundController: every car near you hums, a little louder and higher as
-- it speeds up. Each car's chassis carries a looped Engine sound that starts
-- silent; this client sets its volume and pitch from the car's speed. Changes to
-- a replicated Sound stay local, so nothing goes over the network and each
-- player hears the cars around them.

local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)

local EngineSoundController = {}

local HEAR_DISTANCE = 140
local MAX_VOLUME = 0.3
local TICK = 0.1

local function update()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local at = cam.CFrame.Position
	for _, car in CollectionService:GetTagged("GlamCar") do
		if not car:IsA("Model") or not car:IsDescendantOf(workspace) then
			continue
		end
		local ch = car.PrimaryPart
		local engine = ch and ch:FindFirstChild("Engine")
		if not ch or not engine or not engine:IsA("Sound") then
			continue
		end
		local v = ch.AssemblyLinearVelocity
		local speed = Vector3.new(v.X, 0, v.Z).Magnitude
		local k = math.clamp(speed / Config.Drive.MaxSpeed, 0, 1)
		local hasDriver = car:GetAttribute("DriverUserId") ~= nil
		local running = (ch.Position - at).Magnitude < HEAR_DISTANCE and car:GetAttribute("Frozen") ~= true and (hasDriver or speed > 0.5)
		if running then
			if not engine.IsPlaying then
				engine.Looped = true
				engine:Play()
			end
			engine.Volume = MAX_VOLUME * (0.35 + 0.65 * k)
			engine.PlaybackSpeed = 0.72 + 0.55 * k
		elseif engine.IsPlaying then
			engine:Stop()
		end
	end
end

function EngineSoundController:Init() end

function EngineSoundController:Start()
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= TICK then
			acc = 0
			update()
		end
	end)
end

return EngineSoundController
