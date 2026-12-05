--!nonstrict
-- BlurController: a far-distance blur in the world, driving and on foot (user: "maybe we can add
-- a blur though"; later "should apply when walking too"). A local DepthOfFieldEffect under the
-- camera (never in Lighting, which the world agent owns): far blur only, rising a little with
-- speed while driving, no near blur, off in the driving first-person view (readability), in
-- the menu / garage / intro, and when the player turns the settings panel's blur toggle off
-- (profile.settings.blur, ProgressConfig.Settings). Numbers in Shared/CarFeelConfig.Blur.
-- No radial / screen-edge blur.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CarFeelConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CarFeelConfig"))
local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))
local B = CarFeelConfig.Blur

local player = Players.LocalPlayer

local BlurController = {}

local effect: DepthOfFieldEffect? = nil
local shown = 0
local allowed = true -- settings toggle
local DriveController: any = nil

local function ensure(cam: Camera): DepthOfFieldEffect
	if effect and effect.Parent == cam then
		return effect
	end
	if effect then
		effect:Destroy()
	end
	local e = Instance.new("DepthOfFieldEffect")
	e.Name = "RoadsterDistanceBlur"
	e.FocusDistance = B.FocusDistance
	e.InFocusRadius = B.InFocusRadius
	e.NearIntensity = B.NearIntensity
	e.FarIntensity = 0
	e.Enabled = false
	e.Parent = cam
	effect = e
	return e
end

-- Studio tests: the live numbers
function BlurController.state()
	return { enabled = effect ~= nil and effect.Enabled, far = effect and effect.FarIntensity or 0, near = effect and effect.NearIntensity or 0 }
end

local function step(dt: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local e = ensure(cam)
	local st = DriveController and DriveController.state()
	local mode = player:GetAttribute("ClientMode")
	local driving = mode == "Driving" and st and st.inCar
	-- on foot too (user: "should apply when walking too not just in car"); never in the menu,
	-- garage or intro, which own their own camera
	local onFoot = mode == "OnFoot"
	local fp = driving and st.camera == "First"
	local target = 0
	if allowed and player:GetAttribute("SettingBlur") ~= false and (driving or onFoot) and (B.FirstPerson or not fp) then
		target = B.FarIntensity
		if driving then
			local car = DriveController.getCar()
			local top = (car and car:GetAttribute("TopSpeed")) or 120
			target += B.FarIntensitySpeed * math.clamp((st.speed or 0) / top, 0, 1)
		end
	end
	shown += (target - shown) * math.clamp(dt * B.Fade, 0, 1)
	if shown < 0.004 and target == 0 then
		shown = 0
		if e.Enabled then
			e.Enabled = false
		end
		return
	end
	e.Enabled = true
	e.FarIntensity = shown
	e.NearIntensity = 0
end

function BlurController:Init()
	Net.listen("Profile", function(data)
		if type(data) == "table" and type(data.settings) == "table" then
			allowed = data.settings.blur ~= false
		end
	end)
end

function BlurController:Start()
	local ok, dc = pcall(require, script.Parent:WaitForChild("DriveController"))
	DriveController = if ok then dc else nil
	RunService.Heartbeat:Connect(function(dt)
		local ok2, err = pcall(step, dt)
		if not ok2 then
			warn("[BlurController]", err)
		end
	end)
end

return BlurController
