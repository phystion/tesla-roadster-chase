--!strict
-- PadRumbleController (feel agent, 2026-10-21; user: "make sure theres console support"): light
-- gamepad vibration (HapticService) while the last input was a gamepad and the motors exist.
--   crash / hard landing (the car's Arcade impact): large motor, by impact speed, ~0.25 s
--   hitting someone on foot / being hit (PedHitController counters): a short thump
--   BOOST: a light small-motor buzz while it burns, a kick when it lights
--   FLY: a faint small-motor hum while the jets burn
-- Everything is capped low (Max) and stops when the gamepad goes quiet, the window loses focus
-- or you leave the car. SETTINGS > VIBRATION off (player attribute SettingVibration = false,
-- 2026-10-26, user: "make it on controller only you can turn off controller vibrations") stops it
-- all at once.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local HapticService = game:GetService("HapticService")

local player = Players.LocalPlayer

local PadRumbleController = {}

local MAX = 0.7 -- never more than this on any motor
local PAD = Enum.UserInputType.Gamepad1
local LARGE, SMALL = Enum.VibrationMotor.Large, Enum.VibrationMotor.Small

local DC: any = nil
local PH: any = nil

local pulses: { { motor: Enum.VibrationMotor, amp: number, untilT: number } } = {}
local lastImpact = -math.huge
local lastHits, lastReacts = 0, 0
local wasBoost = false
local supported = { [LARGE] = false, [SMALL] = false }
local shown = { [LARGE] = 0, [SMALL] = 0 }

local function usingPad(): boolean
	local t = UserInputService:GetLastInputType()
	return t == Enum.UserInputType.Gamepad1 or t == Enum.UserInputType.Gamepad2
end

local function pulse(motor: Enum.VibrationMotor, amp: number, secs: number)
	table.insert(pulses, { motor = motor, amp = math.clamp(amp, 0, MAX), untilT = os.clock() + secs })
end

local function set(motor: Enum.VibrationMotor, v: number)
	if not supported[motor] then
		return
	end
	if math.abs(v - shown[motor]) < 0.02 then
		return
	end
	shown[motor] = v
	pcall(HapticService.SetMotor, HapticService, PAD, motor, v)
end

local function step()
	local now = os.clock()
	local large, small = 0, 0
	local active = usingPad() and UserInputService.WindowFocused ~= false and player:GetAttribute("SettingVibration") ~= false
	if active and DC then
		local driving = player:GetAttribute("ClientMode") == "Driving"
		local st = driving and DC.state and DC.state()
		local sim = driving and DC.sim and DC.sim()
		local a = sim and sim.arcade
		if a and a.impactAt and a.impactAt ~= lastImpact then
			-- a fresh impact (the first hit too: impactAt starts at -math.huge)
			if now - a.impactAt < 0.5 and (a.impact or 0) > 12 then
				pulse(LARGE, 0.2 + (a.impact or 0) / 160, 0.25)
			end
			lastImpact = a.impactAt
		end
		if st then
			if st.boostActive and not wasBoost then
				pulse(SMALL, 0.45, 0.15)
			end
			wasBoost = st.boostActive == true
			if st.boostActive then
				small = math.max(small, 0.18)
			elseif st.flying then
				small = math.max(small, 0.08)
			end
		else
			wasBoost = false
		end
	end
	if PH and PH.state then
		local ps = PH.state()
		if ps.hits > lastHits and active then
			pulse(LARGE, 0.55, 0.3) -- I got hit
		end
		if ps.reacts > lastReacts and active then
			pulse(LARGE, 0.4, 0.2) -- my car hit someone
		end
		lastHits, lastReacts = ps.hits, ps.reacts
	end
	local keep = {}
	for _, p in pulses do
		if now < p.untilT then
			table.insert(keep, p)
			if p.motor == LARGE then
				large = math.max(large, p.amp)
			else
				small = math.max(small, p.amp)
			end
		end
	end
	pulses = keep
	if not active then
		large, small = 0, 0
	end
	set(LARGE, math.min(large, MAX))
	set(SMALL, math.min(small, MAX))
end

function PadRumbleController:Init() end

function PadRumbleController:Start()
	local ok = pcall(function()
		if HapticService:IsVibrationSupported(PAD) then
			supported[LARGE] = HapticService:IsMotorSupported(PAD, LARGE)
			supported[SMALL] = HapticService:IsMotorSupported(PAD, SMALL)
		end
	end)
	if not ok then
		return
	end
	local folder = script.Parent
	local function lazy(name: string): any
		local m = folder:FindFirstChild(name)
		if not m then
			return nil
		end
		local okR, r = pcall(require, m)
		return if okR then r else nil
	end
	DC = lazy("DriveController")
	PH = lazy("PedHitController")
	UserInputService.GamepadConnected:Connect(function(g)
		if g == PAD then
			pcall(function()
				supported[LARGE] = HapticService:IsMotorSupported(PAD, LARGE)
				supported[SMALL] = HapticService:IsMotorSupported(PAD, SMALL)
			end)
		end
	end)
	RunService.Heartbeat:Connect(function()
		local okS, err = pcall(step)
		if not okS then
			warn("[PadRumbleController]", err)
		end
	end)
end

-- Studio: the motor levels being sent and whether the pad supports them
function PadRumbleController.debugState()
	return { supported = supported, shown = shown, pulses = #pulses, pad = usingPad(), vibration = player:GetAttribute("SettingVibration") ~= false }
end

return PadRumbleController
