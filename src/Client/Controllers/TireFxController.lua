--!nonstrict
-- TireFxController: skid marks, tyre smoke, dust / clods / splashes and the slide and rolling
-- sounds for every A-Chassis car (player Roadsters) within range of the camera, from
-- Shared/AChassis/Tires (ported from DP VEXA Chassis' A-Chassis Tires plugin, rebuilt in the
-- 2026-10-20 feel pass; numbers in Shared/CarFeelConfig Skids / Surfaces). Local to each
-- client and built from the replicated wheel physics, so other players' drifts show too
-- without any remote. Your own car's surface rumble goes to CarShakeController.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tires = require(Shared:WaitForChild("AChassis"):WaitForChild("Tires"))
local CarFeelConfig = require(Shared:WaitForChild("CarFeelConfig"))
local BodyKits = require(Shared:WaitForChild("BodyKits"))

local player = Players.LocalPlayer

local TireFxController = {}

local RANGE = CarFeelConfig.Skids.Range
local recs: { [Model]: any } = {}
local Shake: any = nil

-- (2026-11-21) a hover body (its BodyKits row) draws no wheels: no marks, smoke or tyre sounds from the physics wheels under it
local function hovers(car: Model): boolean
	return BodyKits.get(car:GetAttribute("Body")).hover == true
end

local function update(dt: number)
	Tires.tick()
	local cam = workspace.CurrentCamera
	local cars = workspace:FindFirstChild("Cars")
	if not cam or not cars then
		return
	end
	local at = cam.CFrame.Position
	for car, t in recs do
		local ch = car.PrimaryPart
		if not car.Parent or not ch or (ch.Position - at).Magnitude > RANGE + 40 or hovers(car) then
			if t then
				Tires.destroy(t)
			end
			recs[car] = nil
		end
	end
	local rumble = 0
	for _, car in cars:GetChildren() do
		if car:IsA("Model") and car:GetAttribute("AChassis") == true and not hovers(car) then
			local ch = car.PrimaryPart
			if ch and (ch.Position - at).Magnitude < RANGE then
				local t = recs[car]
				if t == nil then
					local own = car:GetAttribute("Owner") == player.UserId and car:GetAttribute("Police") ~= true
					t = Tires.new(car, own)
					recs[car] = t or false
				end
				if t then
					Tires.step(t, dt)
					if t.own then
						rumble = t.rumble or 0
					end
				end
			end
		end
	end
	if Shake then
		Shake.setRumble(if player:GetAttribute("ClientMode") == "Driving" then rumble else 0)
	end
end

-- Studio tests: { placed, live, pool, cap } of the mark pool
function TireFxController.stats()
	return Tires.stats()
end

function TireFxController:Init() end

function TireFxController:Start()
	local ok, sc = pcall(require, script.Parent:WaitForChild("CarShakeController"))
	Shake = if ok then sc else nil
	RunService.Heartbeat:Connect(function(dt)
		local ok2, err = pcall(update, dt)
		if not ok2 then
			warn("[TireFxController]", err)
		end
	end)
end

return TireFxController
