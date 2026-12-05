--!nonstrict
-- CarShakeController: tiny camera offsets that make the car feel physical (2026-10-20 feel
-- pass, numbers in Shared/CarFeelConfig.Shake):
--   * a short kick on every up-shift (ExhaustFxController calls kick), x CarFeelConfig.Feel.Shake
--     (a gearbox only: the single-speed car since 2026-10-28 never shifts, nor judders);
--   * a continuous rumble on rough surfaces (grass, dirt, planks: TireFxController calls
--     setRumble with the own car's surface rumble at speed).
-- Layered after the driving camera has been placed (CameraController renders at Camera+1 and
-- only writes the CFrame, PropController's hit shake runs at Camera+2), so nothing
-- accumulates and the view is never steered: only a few hundredths of a stud of jitter.
-- API: CarShakeController.kick(amp?)  CarShakeController.setRumble(0..1)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CarFeelConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CarFeelConfig"))
local S = CarFeelConfig.Shake

local player = Players.LocalPlayer

local CarShakeController = {}

local kickAmp, kickAt = 0, -math.huge
local rumble, rumbleShown = 0, 0
local DriveController: any = nil

function CarShakeController.kick(amp: number?)
	kickAmp = math.max(kickAmp * math.max(0, 1 - (os.clock() - kickAt) / S.ShiftTime), amp or S.ShiftKick)
	kickAt = os.clock()
end

function CarShakeController.setRumble(v: number)
	rumble = math.clamp(tonumber(v) or 0, 0, 1)
end

local function step(dt: number)
	if player:GetAttribute("ClientMode") ~= "Driving" then
		rumbleShown = 0
		return
	end
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local now = os.clock()
	rumbleShown += (rumble - rumbleShown) * math.clamp(dt * 6, 0, 1)
	local fp = DriveController and DriveController.state().camera == "First"
	local scale = if fp then S.FirstPerson else 1
	local y, x, roll = 0, 0, 0
	-- shift kick: a quick dip back and up (the body lurching on the torque cut)
	local k = (now - kickAt) / S.ShiftTime
	if k >= 0 and k < 1 then
		local env = math.sin(k * math.pi) * (1 - k)
		y -= kickAmp * env
		roll += kickAmp * 0.4 * math.sin(k * math.pi * 3) * (1 - k)
	end
	-- engine-braking judder: the drive's pulses (AChassis/Drive d.judder) jolt the view a little
	local sim = DriveController and DriveController.sim()
	local judder = sim and sim.drive and sim.drive.judder or 0
	if judder > 0 then
		y -= S.JudderAmp * judder
	end
	-- surface rumble: two detuned sines read as road texture, not a wobble
	if rumbleShown > 0.01 then
		local a = S.RumbleAmp * rumbleShown
		local f = S.RumbleFreq * 2 * math.pi
		y += a * (math.sin(now * f) * 0.6 + math.sin(now * f * 1.73 + 1.3) * 0.4)
		x += a * 0.5 * math.sin(now * f * 0.87 + 0.6)
	end
	if y ~= 0 or x ~= 0 or roll ~= 0 then
		cam.CFrame = cam.CFrame * CFrame.new(x * scale, y * scale, 0) * CFrame.Angles(0, 0, math.rad(roll * 20 * scale))
	end
end

function CarShakeController:Init() end

function CarShakeController:Start()
	local ok, dc = pcall(require, script.Parent:WaitForChild("DriveController"))
	DriveController = if ok then dc else nil
	RunService:BindToRenderStep("RoadsterCarShake", Enum.RenderPriority.Camera.Value + 3, function(dt)
		local ok2, err = pcall(step, dt)
		if not ok2 then
			warn("[CarShakeController]", err)
		end
	end)
end

return CarShakeController
