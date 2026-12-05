--!strict
-- RingSoundController (2026-11-07, the sounds agent; user: "going through the rings should give you a sfx when going through
-- each one"): the SKY PARK's air rings (tag StuntRing; Services/RingService pays them on the server, 0.1 s samples, so its
-- "RING +$8" comes a little late) sound on THIS client the frame your own car goes through one, by RingService's rule: the
-- chassis of the car you drive (DriverSeat) crossing the ring's plane within Radius + Margin of its centre, either way, not
-- across a teleport (a step over Rewards.Ring.MaxSpeed studs/s). A ring whose pay is still on its cooldown here
-- (Rewards.Ring.Cooldown, mirrored: the server pays nothing then) sounds at QUIET of the volume, so a pass always answers but
-- a paid one stands out. The sound: ProgressConfig.UISounds.ring through UI/UISounds (the SFX volume), at the ring streak's
-- pitch (UI/RingStreak, 2026-11-07, the user: "make it pitch up if you get more in a row up to a certain amount it stays at
-- that pitch if going through rings fast enough": one streak with CLOUD RINGS', a semitone up a ring passed soon after the
-- last, up to a cap; the quiet cooldown pass counts in it too).
-- CLOUD RINGS' quest rings are MissionController's (same sound, same streak); OPENING NIGHT's are these rings (MissionController
-- sounds none of them while you drive: one sound a pass); race hoops keep RaceFeatureController's boost sounds.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ChaseConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ChaseConfig"))

local RingSoundController = {}

local TAG = "StuntRing"
local QUIET = 0.5 -- volume share of a pass whose pay is on its cooldown
local GAP = 0.5 -- s: one ring sounds at most once per this (a car sitting in its plane)
local R = (ChaseConfig.Rewards and (ChaseConfig.Rewards :: any).Ring) or {}
local MARGIN = tonumber(R.Margin) or 2
local COOLDOWN = tonumber(R.Cooldown) or 20
local MAX_SPEED = tonumber(R.MaxSpeed) or 450

local player = Players.LocalPlayer
local rings: { [Instance]: boolean } = {}
local paidAt: { [Instance]: number } = {}
local soundedAt: { [Instance]: number } = {}
local driveController: any = nil
local uiSounds: any = nil
local lastPos: Vector3? = nil
local lastCar: Model? = nil
local lastT = 0

-- (tests) what the last passes did
RingSoundController.debug = { passes = 0, quiet = 0, last = nil :: any }

local function sounds(): any
	if uiSounds == nil then
		local ok, mod = pcall(function()
			local ui = (script.Parent :: Instance).Parent:FindFirstChild("UI")
			return require((ui :: Instance):FindFirstChild("UISounds") :: ModuleScript)
		end)
		uiSounds = if ok and type(mod) == "table" then mod else false
	end
	return uiSounds or nil
end

-- the ring streak's pitch for a pass at `now` (UI/RingStreak, shared with MissionController); 1 without it
local ringStreak: any = nil
local function streakPitch(now: number): number
	if ringStreak == nil then
		local ok, mod = pcall(function()
			local ui = (script.Parent :: Instance).Parent:FindFirstChild("UI")
			return require((ui :: Instance):FindFirstChild("RingStreak") :: ModuleScript)
		end)
		ringStreak = if ok and type(mod) == "table" then mod else false
	end
	if ringStreak and ringStreak.pass then
		local ok, p = pcall(ringStreak.pass, now)
		if ok and type(p) == "number" then
			return p
		end
	end
	return 1
end

local function ringFrame(inst: Instance): (CFrame?, number?)
	local r = inst:GetAttribute("Radius")
	if type(r) ~= "number" or r <= 0 or not inst:IsDescendantOf(workspace) then
		return nil, nil
	end
	if inst:IsA("Model") then
		return inst:GetPivot(), r
	elseif inst:IsA("BasePart") then
		return inst.CFrame, r
	end
	return nil, nil
end

-- a -> b crosses the ring's plane within its reach (RingService's crosses)
local function crosses(cf: CFrame, reach: number, a: Vector3, b: Vector3): boolean
	local c, n = cf.Position, cf.LookVector
	local s0, s1 = (a - c):Dot(n), (b - c):Dot(n)
	if not ((s0 < 0 and s1 >= 0) or (s0 > 0 and s1 <= 0)) then
		return false
	end
	local q = a + (b - a) * (s0 / (s0 - s1))
	return (q - c).Magnitude <= reach
end

local function driving(car: Model): boolean
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	return seat ~= nil and seat.Name == "DriverSeat" and seat:IsDescendantOf(car)
end

local function getCar(): Model?
	local dc = driveController
	if not dc or not dc.getCar then
		return nil
	end
	local ok, m = pcall(dc.getCar)
	return if ok and typeof(m) == "Instance" and m:IsA("Model") then m else nil
end

-- One sample: the car's chassis moved prev -> pos at time now. Exposed for code checks.
local function sample(prev: Vector3, pos: Vector3, dt: number, now: number)
	local len = (pos - prev).Magnitude
	if len < 0.01 or len > MAX_SPEED * math.max(dt, 1 / 120) then
		return
	end
	local mid = (prev + pos) / 2
	for inst in rings do
		local cf, r = ringFrame(inst)
		if cf and r then
			local reach = r + MARGIN
			if (cf.Position - mid).Magnitude <= reach + len / 2 and crosses(cf, reach, prev, pos) then
				if now - (soundedAt[inst] or -math.huge) >= GAP then
					soundedAt[inst] = now
					local paid = now - (paidAt[inst] or -math.huge) >= COOLDOWN
					if paid then
						paidAt[inst] = now
					end
					local pitch = streakPitch(now)
					local d = RingSoundController.debug
					d.passes += 1
					if not paid then
						d.quiet += 1
					end
					d.last = { ring = inst, paid = paid, pitch = pitch }
					local S = sounds()
					if S and S.play then
						pcall(S.play, "ring", pitch, if paid then 1 else QUIET)
					end
				end
			end
		end
	end
end

local function step()
	local now = os.clock()
	local car = getCar()
	local ch = car and car.PrimaryPart
	if not car or not ch or not driving(car) or car:GetAttribute("Frozen") == true or next(rings) == nil then
		lastPos, lastCar = nil, nil
		return
	end
	local pos = ch.Position
	local prev, dt = lastPos, now - lastT
	lastPos, lastT = pos, now
	if prev == nil or lastCar ~= car then
		lastCar = car
		return
	end
	sample(prev, pos, dt, now)
end

RingSoundController._test = {
	sample = sample,
	rings = rings,
	reset = function()
		table.clear(paidAt)
		table.clear(soundedAt)
		RingSoundController.debug.passes, RingSoundController.debug.quiet = 0, 0
	end,
	setSounds = function(s: any)
		uiSounds = s
	end,
	setStreak = function(s: any) -- (the shared UI/RingStreak, or a check's)
		ringStreak = s
	end,
}

function RingSoundController:Init() end

function RingSoundController:Start()
	local dc = (script.Parent :: Instance):FindFirstChild("DriveController")
	if dc and dc:IsA("ModuleScript") then
		local ok, m = pcall(require, dc)
		if ok then
			driveController = m
		end
	end
	for _, inst in CollectionService:GetTagged(TAG) do
		rings[inst] = true
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(function(inst: Instance)
		rings[inst] = true
	end)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(inst: Instance)
		rings[inst] = nil
		paidAt[inst] = nil
		soundedAt[inst] = nil
	end)
	RunService.PreSimulation:Connect(step)
end

return RingSoundController
