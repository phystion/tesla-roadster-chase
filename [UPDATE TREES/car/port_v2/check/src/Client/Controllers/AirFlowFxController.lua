--!nonstrict
-- AirFlowFxController (2026-11-05, the new car in the car model local copy; in the main game since 2026-11-06 as the ROADSTER V2's: only cars whose
-- Body is "V2" get it, the points below are its cells): air streaming out of the four cells
-- UNDER the BOOST rings while a Roadster drives on its own power (user: "when driving have like wind air vfx come out not of the boost jets but the
-- ones under it when excellerating normally"). BOOST keeps its own jets out of the rings (ExhaustFxController), so this stops while BOOST burns.
--   * stream: thin pale streaks stretched along their flight (VelocityParallel + a negative Squash), riding with the car (LockedToPart), so they stay one
--     stream at any speed instead of falling behind as dots;
--   * wisps: a few faint soft puffs left in the air behind (free, a little of the car's velocity), so the motion still shows.
-- When: gas down, wheels on the ground, moving, not BOOST, not FLY. How strong: AIR.Base with the gas held, up to 1 while the car is really gaining
-- speed (AIR.GainFull studs/s per second). My car from DriveController (the pedal, as pressed); another player's from its replicated EngineLoad /
-- BoostActive / Flying and how its own speed changes: nothing extra crosses the network.
-- Where: the bells' mouths (build/tools rear_model.py BELLS x -1.64 / -0.55 / 0.55 / 1.64, bell centre y 1.24, mouth a little behind the wall). The
-- visual root's space is the car's (Visuals builds every part round CFrame.identity: x across, y up from the road, +z = the tail).
-- Particles only (no Neon, no lights). Nothing built beyond AIR.MaxDistance; phones half, x the particle setting; rates written only when they change.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local AirFlowFxController = {}

local AIR = {
	Vents = { -1.64, -0.55, 0.55, 1.64 }, -- x of each cell's bell (rear_model.py BELLS)
	Y = 1.24, -- the bells' centre (rear_model.py make_bells cy)
	Z = 6.12, -- just inside the mouths: the wall leans, F(1.24) = 6.28, the bells sit 0.22 in
	MinSpeed = 4, -- studs/s: no air at a crawl
	Base = 0.35, -- with the gas held and not gaining speed (at top speed)
	GainFull = 45, -- studs/s per second of speed gained for the full stream
	Rise = 8, -- 1/s: how fast it builds
	Fall = 4, -- 1/s: how fast it dies away off the gas
	StreamRate = 90, -- per cell at full (as dense as before with the shorter streaks)
	WispRate = 8,
	MaxDistance = 170,
	Color = Color3.fromRGB(232, 240, 255),
}

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local VfxTextures = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("VfxTextures"))
local SHIMMER = VfxTextures.get("HeatShimmer", SMOKE)
local player = Players.LocalPlayer
local phone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local PHONE_K = if phone then 0.5 else 1

local CarVisual: any = nil
local Drive: any = nil
local recs: { [Model]: any } = {}

local function kp(t: number, v: number)
	return NumberSequenceKeypoint.new(t, v)
end

local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Rate = 0
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

-- air, not smoke: long thin fast streaks that are mostly see-through, and a faint shimmer, never round grey puffs
local function streamProps(): { [string]: any }
	return {
		Name = "AirStream",
		Texture = SMOKE,
		EmissionDirection = Enum.NormalId.Right, -- the attachment's X axis: straight back out of the tail
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Squash = NumberSequence.new({ kp(0, -2.2), kp(0.5, -1.8), kp(1, -1.2) }), -- (negative = long and thin along the flight)
		Size = NumberSequence.new({ kp(0, 0.3), kp(0.5, 0.45), kp(1, 0.6) }),
		Transparency = NumberSequence.new({ kp(0, 1), kp(0.1, 0.78), kp(0.6, 0.86), kp(1, 1) }),
		Lifetime = NumberRange.new(0.09, 0.13), -- (about 3.7 studs long; 0.13-0.19 at 36-46, about 6.5, was "a little too long", user 2026-11-05)
		Speed = NumberRange.new(30, 38),
		SpreadAngle = Vector2.new(3, 3),
		Drag = 1.5,
		Color = ColorSequence.new(AIR.Color),
		LightEmission = 0.45,
		LightInfluence = 0.5,
		LockedToPart = true,
		VelocityInheritance = 0,
		Rotation = NumberRange.new(0, 0),
		RotSpeed = NumberRange.new(0, 0),
		ZOffset = 0.2,
	}
end

local function wispProps(): { [string]: any }
	return {
		Name = "AirWisp",
		Texture = SHIMMER,
		EmissionDirection = Enum.NormalId.Right,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Squash = NumberSequence.new({ kp(0, -0.8), kp(1, -0.3) }),
		Size = NumberSequence.new({ kp(0, 0.35), kp(1, 1.1) }),
		Transparency = NumberSequence.new({ kp(0, 1), kp(0.15, 0.9), kp(0.6, 0.94), kp(1, 1) }),
		Lifetime = NumberRange.new(0.16, 0.26),
		Speed = NumberRange.new(12, 17),
		SpreadAngle = Vector2.new(6, 6),
		Drag = 2.5,
		Color = ColorSequence.new(AIR.Color),
		LightEmission = 0.3,
		LightInfluence = 0.6,
		LockedToPart = false,
		VelocityInheritance = 0.25,
		Rotation = NumberRange.new(0, 0),
		RotSpeed = NumberRange.new(0, 0),
	}
end

local function destroy(r)
	for _, inst in r.made do
		inst:Destroy()
	end
	table.clear(r.made)
	r.vents = {}
	r.visual = nil
	r.rates = {}
end

local function build(r, visual: Model)
	destroy(r)
	local root = visual.PrimaryPart
	if not root then
		return
	end
	r.visual = visual
	for i, x in AIR.Vents do
		local a = Instance.new("Attachment")
		a.Name = "FxAirVent" .. i
		a.CFrame = CFrame.fromMatrix(Vector3.new(x, AIR.Y, AIR.Z), Vector3.zAxis, Vector3.yAxis) -- X axis = +z of the car, straight back
		a.Parent = root
		table.insert(r.made, a)
		table.insert(r.vents, { stream = emitter(a, streamProps()), wisp = emitter(a, wispProps()) })
	end
end

local function setRate(r, key: string, e: ParticleEmitter, rate: number)
	rate = math.floor(rate + 0.5)
	if r.rates[key] ~= rate then
		r.rates[key] = rate
		e.Rate = rate
	end
end

-- 0..1: how much air this car wants now
local function wantOf(r, car: Model, ch: BasePart, dt: number): number
	local fwd = ch.AssemblyLinearVelocity:Dot(ch.CFrame.LookVector) -- forward speed (the chassis' nose is its -Z = LookVector)
	local last = r.lastFwd or fwd
	r.lastFwd = fwd
	-- speed gained per second, eased so one bump doesn't flash it
	local gain = (fwd - last) / math.max(dt, 1 / 240)
	r.gain = (r.gain or 0) + (gain - (r.gain or 0)) * math.min(1, dt * 10)
	local pedal, onGround, boosting, flying
	if car:GetAttribute("Owner") == player.UserId and Drive then
		local ok, s = pcall(Drive.state)
		if not ok or not s or not s.inCar then
			return 0
		end
		pedal = math.max(s.pedal or s.throttle or 0, 0)
		onGround = s.grounded == true
		boosting = s.boostActive == true
		flying = s.flying == true
		if (s.gear or 1) < 1 then
			return 0 -- reverse: no
		end
	else
		pedal = if car:GetAttribute("EngineLoad") == 1 then 1 else 0
		onGround = true
		boosting = car:GetAttribute("BoostActive") == true
		flying = car:GetAttribute("Flying") == true
	end
	if pedal < 0.05 or not onGround or boosting or flying or fwd < AIR.MinSpeed then
		return 0
	end
	return math.clamp(pedal, 0, 1) * (AIR.Base + (1 - AIR.Base) * math.clamp((r.gain or 0) / AIR.GainFull, 0, 1))
end

local function step(dt: number)
	local cars = workspace:FindFirstChild("Cars")
	local cam = workspace.CurrentCamera
	if not cars or not cam or not CarVisual then
		return
	end
	local camPos = cam.CFrame.Position
	local pk = PHONE_K * (tonumber(player:GetAttribute("SettingParticles")) or 1)
	for car, r in recs do
		if not car.Parent then
			destroy(r)
			recs[car] = nil
		end
	end
	for _, car in cars:GetChildren() do
		if not car:IsA("Model") or car:GetAttribute("AChassis") ~= true or car:GetAttribute("Police") == true then
			continue
		end
		if car:GetAttribute("Body") ~= "V2" then
			-- the Roadster V2's alone (the Roadster's tail is about a stud further back: these points would sit inside it)
			local r0 = recs[car]
			if r0 then
				destroy(r0)
				recs[car] = nil
			end
			continue
		end
		local ch = car.PrimaryPart
		if not ch then
			continue
		end
		local r = recs[car]
		if (ch.Position - camPos).Magnitude > AIR.MaxDistance then
			if r and r.visual then
				destroy(r)
			end
			continue
		end
		if not r then
			r = { made = {}, vents = {}, rates = {}, k = 0 }
			recs[car] = r
		end
		local visual = CarVisual.visualOf(car)
		if visual ~= r.visual then
			if visual and visual.Parent and visual.PrimaryPart and visual:GetAttribute("Body") == "V2" then
				build(r, visual)
			else
				destroy(r)
				continue
			end
		end
		local want = wantOf(r, car, ch, dt)
		local rate = if want > r.k then AIR.Rise else AIR.Fall
		r.k += (want - r.k) * math.min(1, dt * rate)
		if r.k < 0.02 and want == 0 then
			r.k = 0
		end
		for i, vent in r.vents do
			setRate(r, "s" .. i, vent.stream, AIR.StreamRate * r.k * pk)
			setRate(r, "w" .. i, vent.wisp, AIR.WispRate * r.k * pk)
		end
	end
end

-- Studio look checks (edit mode too): the vents on any Visuals car at strength k (0..1); returns a function that takes them off again
function AirFlowFxController.preview(visual: Model, k: number?)
	local r = { made = {}, vents = {}, rates = {}, k = k or 1 }
	build(r, visual)
	for i, vent in r.vents do
		setRate(r, "s" .. i, vent.stream, AIR.StreamRate * r.k)
		setRate(r, "w" .. i, vent.wisp, AIR.WispRate * r.k)
	end
	return function()
		destroy(r)
	end
end

-- Studio checks: the numbers and each car's current strength
function AirFlowFxController.stats()
	local out = {}
	for car, r in recs do
		out[car.Name] = { k = r.k, gain = r.gain, vents = #r.vents }
	end
	return { cars = out, config = AIR }
end

function AirFlowFxController:Init() end

function AirFlowFxController:Start()
	local ok, cv = pcall(require, script.Parent:WaitForChild("CarVisualController"))
	CarVisual = if ok then cv else nil
	local ok2, dc = pcall(require, script.Parent:WaitForChild("DriveController"))
	Drive = if ok2 then dc else nil
	RunService.Heartbeat:Connect(function(dt)
		local okS, err = pcall(step, dt)
		if not okS then
			warn("[AirFlowFxController]", err)
		end
	end)
end

return AirFlowFxController
