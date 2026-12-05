--!nonstrict
-- BlurController: a far-distance blur in the world, driving and on foot (user: "maybe we can add
-- a blur though"; later "should apply when walking too"). A local DepthOfFieldEffect under the
-- camera (never in Lighting, which the world agent owns): far blur only, rising a little with
-- speed while driving, no near blur, off in the driving first-person view (readability), in
-- the menu / garage / intro, and when the player turns the settings panel's blur toggle off
-- (profile.settings.blur, ProgressConfig.Settings). Numbers in Shared/CarFeelConfig.Blur.
-- No radial / screen-edge blur.
--
-- The effect's only writer (2026-11-07, the user's "the ground just flashes its texture"): a talk's
-- lens (TalkController) hands its depth of field here with BlurController.setTalk and this blends
-- it over our own by its weight, once a frame in a render step after the talk camera's. Until now
-- both wrote the effect every frame, the talk's `Enabled = w > 0.01` last before the picture: the
-- blur went off for the first and last 6-10 frames of every talk and its strength jumped from
-- ours (0.55) to the talk's (0 at its start), so the background flashed sharp.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CarFeelConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CarFeelConfig"))
local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))
local B = CarFeelConfig.Blur

local player = Players.LocalPlayer

local BlurController = {}

-- after the drive camera (Camera + 1) and a talk's camera (TalkController, Camera + 20): the values
-- written here are the ones the frame is drawn with
BlurController.RenderPriority = Enum.RenderPriority.Camera.Value + 30

local effect: DepthOfFieldEffect? = nil
local shown = 0
local allowed = true -- settings toggle
local DriveController: any = nil
-- a talk's lens: { w = 0..1 (its share), focus, radius, far, near } (TalkController, every frame of a talk)
local talk: { w: number, focus: number, radius: number, far: number, near: number }? = nil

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
	return {
		enabled = effect ~= nil and effect.Enabled,
		far = effect and effect.FarIntensity or 0,
		near = effect and effect.NearIntensity or 0,
		focus = effect and effect.FocusDistance or 0,
		radius = effect and effect.InFocusRadius or 0,
		talk = talk ~= nil,
	}
end

-- TalkController: the talk lens's depth of field for this frame (nil = no talk); `w` = its share (0 = ours only,
-- 1 = the talk's only). The table may be reused by the caller.
function BlurController.setTalk(t: { w: number, focus: number, radius: number, far: number, near: number }?)
	talk = t
end

local function set(e: DepthOfFieldEffect, key: string, v: any)
	if (e :: any)[key] ~= v then
		(e :: any)[key] = v
	end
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
	end
	-- ours, then a talk's lens over it by its weight
	local far, near, focus, radius = shown, 0, B.FocusDistance, B.InFocusRadius
	local t = talk
	if t then
		local w = math.clamp(tonumber(t.w) or 0, 0, 1)
		far += ((tonumber(t.far) or 0) - far) * w
		near = (tonumber(t.near) or 0) * w
		focus += ((tonumber(t.focus) or focus) - focus) * w
		radius += ((tonumber(t.radius) or radius) - radius) * w
	end
	if far < 0.004 and near < 0.004 then
		set(e, "Enabled", false)
		return
	end
	set(e, "Enabled", true)
	set(e, "FarIntensity", far)
	set(e, "NearIntensity", near)
	set(e, "FocusDistance", focus)
	set(e, "InFocusRadius", radius)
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
	RunService:BindToRenderStep("RoadsterDistanceBlur", BlurController.RenderPriority, function(dt)
		local ok2, err = pcall(step, dt)
		if not ok2 then
			warn("[BlurController]", err)
		end
	end)
end

-- (checks: one frame of the step, with the module's own state)
BlurController._step = step

return BlurController
