--!strict
--[[
	GadgetController (chase agent): the single entry for gadgets.
	  GadgetController.use("EMP" | "Oil") -> boolean   (sent to the server when ready)
	  GadgetController.readyIn(kind) -> seconds left (0 = ready)
	Cooldowns come from the server's EmpReadyAt / OilReadyAt player attributes
	(workspace:GetServerTimeNow() stamps); the server validates again.
	Keys: E / F and gamepad Y / B. DriveController already routes those keys (and the touch
	buttons) to use(); this controller binds them itself only when no DriveController exists,
	so one press never fires twice.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContextActionService = game:GetService("ContextActionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))

local player = Players.LocalPlayer
local GadgetController = {}

local lastUse: { [string]: number } = {}
local ATTR = { EMP = "EmpReadyAt", Oil = "OilReadyAt" }

function GadgetController.readyIn(kind: string): number
	local attr = ATTR[kind]
	if not attr then
		return math.huge
	end
	local readyAt = player:GetAttribute(attr)
	if type(readyAt) ~= "number" then
		return 0
	end
	return math.max(0, readyAt - workspace:GetServerTimeNow())
end

local function hasCar(): boolean
	local cars = workspace:FindFirstChild("Cars")
	return cars ~= nil and cars:FindFirstChild("Roadster_" .. player.UserId) ~= nil
end

function GadgetController.use(kind: any): boolean
	if kind ~= "EMP" and kind ~= "Oil" then
		return false
	end
	local now = os.clock()
	if now - (lastUse[kind] or 0) < 0.3 then
		return false
	end
	local mode = player:GetAttribute("ClientMode")
	if mode ~= nil and mode ~= "Driving" then
		return false
	end
	if not hasCar() or GadgetController.readyIn(kind) > 0.15 then
		return false
	end
	lastUse[kind] = now
	Net.send("Gadget", kind)
	return true
end

function GadgetController:Init() end

function GadgetController:Start()
	local controllers = script.Parent
	if controllers:FindFirstChild("DriveController") then
		return -- DriveController routes E/F/Y/B and the touch buttons here
	end
	ContextActionService:BindAction("RoadsterEMP", function(_, state)
		if state == Enum.UserInputState.Begin then
			GadgetController.use("EMP")
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.E, Enum.KeyCode.ButtonY)
	ContextActionService:BindAction("RoadsterOil", function(_, state)
		if state == Enum.UserInputState.Begin then
			GadgetController.use("Oil")
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.F, Enum.KeyCode.ButtonB)
end

return GadgetController
