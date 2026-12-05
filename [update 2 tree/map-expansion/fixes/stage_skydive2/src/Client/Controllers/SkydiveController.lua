--!strict
-- SkydiveController (SKYDIVE 2026-11-22, contract V; REWORKED: SKYDIVE 2 2026-11-23, contract V2: [update 2 tree/map-expansion/
-- contracts/V2_skydive_overhaul.md): CLOUD NINE's skydive on this client. Numbers: Shared/SkydiveConfig; the flight:
-- Shared/Skydive (the same step the server's checks and the sim use); the body's angles: Shared/SkydiveView.
--   * MY ASCENT (SKYDIVE 2): the server's player attributes SkyRide (the launch pad), SkyT0 (the server time it began) and
--     SkyOff. While they are set this client flies its own car up Skydive.ascent's timetable: one VectorForce on the car's
--     weight part (as RaceFeatureController's pushes: client-owned physics, nothing new on the server) holding it to the
--     line's place and speed, Launch.Steer studs either side with the steering, and one AlignOrientation putting the nose
--     along the climb. DriveController holds the pedals off and the jets on meanwhile. The server judges the car against the
--     same timetable and, at the top, takes me out of the seat: the dive starts by itself; the car flies on a moment.
--   * MY DIVE (client-flown, server-judged): the server's Net "Skydive" "start" starts the rig on my character:
--     Humanoid.PlatformStand, one LinearVelocity holding the velocity Skydive.step gives each frame, one AlignOrientation
--     turning the body (Skydive.orient). Controls, the game's own move control (keys, the phone's thumbstick, the left
--     stick; camera-relative as on foot): FREE FALL forward = dive, back = flare, left / right = track; CANOPY left / right
--     = turn, forward = speed up, back = brake (near the ground: the flare). THE SWITCH (SkydiveController.switch: UI/
--     SkydiveHud's button, Space, gamepad A) opens the canopy and, pressed again, cuts it away (Skydive.canOpen / canCut:
--     the cooldown, the cut-away's floor); below Canopy.AutoOpenY it opens by itself. A ring the server counted (Net
--     "Skydive" "ring") = its boost (Skydive.boost), a burst and the game's boost sound: a ring pays nothing. Touching
--     anything ends the rig (Net "Skydive" "land"): the server says what it came down on; under the canopy the body runs
--     out a few steps.
--   * EVERY DIVER NEAR ME (me too): the body's animation (SkydiveView.pose: joint .Transform in PreSimulation, after the
--     animations; mine from the dive itself, others' from their replicated body), the canopy (a few parts over them, built
--     here, swaying with the turns; the car's paint, attribute SkyPaint, in turn with white), and the trails (ribbons from
--     hands and feet in free fall, two from the canopy's tips; wind streaks for my own dive). From the player attribute
--     Skydive ("Fall" | "Canopy"); within Look.DrawWithin of the camera. Nothing of it is replicated.
-- API (UI/SkydiveHud and Controllers/SkydiveCamController read it):
--   SkydiveController.state() -> view      (see `view` below)
--   SkydiveController.camInfo() -> { phase, pos, heading, speed }?     what the skydive camera should frame now (nil = none)
--   SkydiveController.switch()             THE SWITCH
--   SkydiveController.buy()                the launch pad's card: buy the parachute and launch
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContextActionService = game:GetService("ContextActionService")
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local SkydiveConfig = require(Shared:WaitForChild("SkydiveConfig"))
local Skydive = require(Shared:WaitForChild("Skydive"))
local SkydiveView = require(Shared:WaitForChild("SkydiveView"))
local Config = require(Shared:WaitForChild("Config"))

local K = SkydiveConfig
local SkydiveController = {}

local player = Players.LocalPlayer
local V3 = Vector3.new
local SWITCH_ACTION = "RoadsterSkydiveSwitch"

type Rig = {
	char: Model, hum: Humanoid, root: BasePart, att: Attachment, lv: LinearVelocity, ao: AlignOrientation,
	d: any, -- Skydive.Dive
	prev: Vector3, slowFor: number, switchAt: number, over: boolean,
}
type Ascent = {
	car: Model, weight: BasePart, chassis: BasePart, att: Attachment, force: VectorForce, attCh: Attachment, ao: AlignOrientation,
	pad: number, t0: number, off: Vector3?, steer: number, mass: number, g: number, lingerAt: number?, vel: Vector3,
}
local rig: Rig? = nil
local asc: Ascent? = nil
-- what the HUD and the camera read
local view = {
	diving = false, -- a dive is flying on this client
	phase = nil :: string?, -- "ascent" | "fall" | "canopy"
	height = 0, -- game metres over the sea
	rings = 0, total = #Skydive.rings(), quest = false,
	first = false, -- the first dive ever (a word beside each glyph)
	canSwitch = false, low = false, -- THE SWITCH would act now / the canopy is under the cut-away's floor
	rideT = 0, rideTime = K.Launch.Time, rideFirst = false, -- the ascent: s into it
	offer = nil :: any, -- { price, pad } the pad's card (armed without a parachute)
	boostAt = -math.huge, -- os.clock of the last ring's boost
	last = nil :: any, lastAt = -math.huge, -- the last dive's end (the server's "end")
	pos = nil :: Vector3?, heading = V3(0, 0, -1), speed = 0, sink = 0,
	landUntil = -math.huge, -- os.clock until which the landing's camera holds
}
local controls: any = nil
local driveController: any = nil

local function lazy(parent: string, name: string): any
	local f = script.Parent.Parent:FindFirstChild(parent)
	local m = f and f:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m)
	return if ok then mod else nil
end

local function getControls(): any
	if controls then
		return controls
	end
	local ps = player:FindFirstChild("PlayerScripts")
	local pm = ps and ps:FindFirstChild("PlayerModule")
	if pm then
		local ok, mod = pcall(require, pm)
		if ok and mod and mod.GetControls then
			controls = mod:GetControls()
		end
	end
	return controls
end

local function drive(): any
	if driveController == nil then
		driveController = lazy("Controllers", "DriveController") or false
	end
	return driveController or nil
end

local function inQuest(): boolean
	return player:GetAttribute("MissionId") == K.Mission.Id
end

local function folder(): Folder
	local f = workspace:FindFirstChild("LocalSkydive")
	if not f then
		f = Instance.new("Folder")
		f.Name = "LocalSkydive"
		f.Parent = workspace
	end
	return f :: Folder
end

-- the graphics level in use (1 .. 10; 0 = automatic: taken as high)
local function quality(): number
	local ok, q = pcall(function()
		return (UserSettings():GetService("UserGameSettings") :: any).SavedQualityLevel.Value
	end)
	return if ok and type(q) == "number" and q > 0 then q else 10
end

---------------------------------------------------------------------------------------------------------------------
-- A RING'S BOOST: the game's own boost sounds (Shared/Race/FeatureConfig.Effects: no new sound), a burst
---------------------------------------------------------------------------------------------------------------------
local boostSounds: { Sound } = {}
local function boostSound()
	if not RunService:IsRunning() then
		return
	end
	if #boostSounds == 0 then
		local ok, FC = pcall(function()
			return require(Shared:WaitForChild("Race"):WaitForChild("FeatureConfig") :: any)
		end)
		local E = ok and type(FC) == "table" and FC.Effects
		for _, s in (E and E.Sounds) or {} do
			local snd = Instance.new("Sound")
			snd.Name = "SkydiveBoost"
			snd.SoundId = s.id
			snd.Volume = s.volume
			snd.Parent = SoundService
			table.insert(boostSounds, snd)
		end
	end
	local g = SoundService:FindFirstChild("RoadsterSfx")
	for _, snd in boostSounds do
		if g and g:IsA("SoundGroup") and snd.SoundGroup ~= g then
			snd.SoundGroup = g
		end
		snd.PlaybackSpeed = 1.06
		snd.TimePosition = 0
		snd:Play()
	end
end

local function burst(at: Vector3)
	local B = K.Look.Trails.Burst
	if quality() <= K.Look.Trails.LowOff then
		return
	end
	local a = Instance.new("Attachment")
	a.Name = "SkydiveBurst"
	a.Parent = workspace.Terrain -- (an Attachment under a Model emits nothing)
	a.WorldPosition = at
	local e = Instance.new("ParticleEmitter")
	e.Rate = 0
	e.Lifetime = NumberRange.new(B.Life * 0.6, B.Life)
	e.Speed = NumberRange.new(B.Speed * 0.6, B.Speed)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Drag = 3
	e.Color = ColorSequence.new(B.Color)
	e.LightEmission = 0.7
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	e.Parent = a
	e:Emit(B.Count)
	Debris:AddItem(a, B.Life + 0.3)
end

---------------------------------------------------------------------------------------------------------------------
-- MY ASCENT (SKYDIVE 2)
---------------------------------------------------------------------------------------------------------------------
local function endAscent()
	local a = asc
	if not a then
		return
	end
	asc = nil
	pcall(function()
		a.force:Destroy()
		a.ao:Destroy()
		a.att:Destroy()
		a.attCh:Destroy()
	end)
	if view.phase == "ascent" then
		view.phase = nil
	end
end

local function beginAscent(): boolean
	local pad, t0 = player:GetAttribute("SkyRide"), player:GetAttribute("SkyT0")
	local DC = drive()
	local car = DC and DC.getCar and DC.getCar()
	if type(pad) ~= "number" or type(t0) ~= "number" or not K.Launch.Pads[pad] or not car then
		return false
	end
	local weight, ch = car:FindFirstChild("#Weight"), car.PrimaryPart
	if not (weight and weight:IsA("BasePart") and ch) then
		return false
	end
	-- the rig's mass and gravity, as AChassis/Arcade uses them (RaceFeatureController's massOf)
	local mass, g = ch.AssemblyMass, 90
	local sim = DC.sim and DC.sim()
	local a = sim and sim.arcade
	if a and type(a.mass) == "number" and type(a.g) == "number" then
		mass, g = a.mass, a.g
	elseif type(car:GetAttribute("RigMass")) == "number" then
		mass = car:GetAttribute("RigMass") :: number
	end
	local att = Instance.new("Attachment")
	att.Name = "#SkyAttach"
	att.Parent = weight
	local f = Instance.new("VectorForce")
	f.Name = "#SkyForce"
	f.RelativeTo = Enum.ActuatorRelativeTo.World
	f.ApplyAtCenterOfMass = true
	f.Attachment0 = att
	f.Force = Vector3.zero
	f.Parent = weight
	local attCh = Instance.new("Attachment")
	attCh.Name = "#SkyTurn"
	attCh.Parent = ch
	local ao = Instance.new("AlignOrientation")
	ao.Name = "#SkyAlign"
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.Attachment0 = attCh
	ao.RigidityEnabled = false
	ao.Responsiveness = 9
	ao.MaxTorque = math.huge
	ao.CFrame = ch.CFrame.Rotation
	ao.Parent = ch
	local off = player:GetAttribute("SkyOff")
	asc = {
		car = car, weight = weight, chassis = ch, att = att, force = f, attCh = attCh, ao = ao, pad = pad, t0 = t0,
		off = if typeof(off) == "Vector3" then off else nil, steer = 0, mass = mass, g = g, lingerAt = nil, vel = Vector3.zero,
	}
	view.phase = "ascent"
	view.rideT = 0
	return true
end

local function stepAscent(dt: number)
	local riding = player:GetAttribute("SkyRide") ~= nil
	local a = asc
	if not a then
		if riding then
			beginAscent()
		end
		return
	end
	local ch = a.chassis
	if not a.car.Parent or not ch.Parent or not a.weight.Parent then
		endAscent()
		return
	end
	local L = K.Launch
	local pos, vel = ch.Position, ch.AssemblyLinearVelocity
	local acc: Vector3
	if riding then
		local t = math.max(0, workspace:GetServerTimeNow() - a.t0)
		local pT, vT = Skydive.ascent(a.pad, t, a.off)
		-- the light steer: Launch.Steer studs either side of the line (none in the first seconds and the last two)
		local DC = drive()
		local st = DC and DC.state and DC.state()
		local steerIn = if st and type(st.steer) == "number" then st.steer else 0
		a.steer += (steerIn - a.steer) * (1 - math.exp(-dt / L.SteerTau))
		local dir = Skydive.launchDir(a.pad)
		local right = V3(-dir.Z, 0, dir.X)
		local room = SkydiveView.smooth(t / 2.5) * (1 - SkydiveView.smooth((t - (L.Time - 2.5)) / 2))
		acc = (pT + right * (a.steer * L.Steer * room) - pos) * L.Kp + (vT - vel) * L.Kd
		a.vel = vT
		-- the nose along the climb, the roof turned away from the way it goes over the ground; a little roll with the steer
		local look = if vT.Magnitude > 8 then vT.Unit else Vector3.yAxis
		local up = right:Cross(look)
		if up.Magnitude > 0.2 then
			a.ao.CFrame = CFrame.fromMatrix(Vector3.zero, right, up.Unit, -look) * CFrame.Angles(0, 0, -a.steer * 0.3 * room)
		end
		view.phase = "ascent"
		view.rideT = t
		view.height = Skydive.heightMetres(pos.Y)
		view.pos, view.heading, view.speed, view.sink = pos, dir, vel.Magnitude, -vel.Y
	else
		-- thrown out at the top (or the ride was called off): the car flies on for Launch.Linger s, then it is let go
		a.lingerAt = a.lingerAt or os.clock()
		if os.clock() - (a.lingerAt :: number) > L.Linger + 0.5 or player:GetAttribute("Skydive") == "Back" or player:GetAttribute("Skydive") == nil then
			endAscent()
			return
		end
		local dir = Skydive.launchDir(a.pad)
		acc = (dir * (L.EndSpeed * 2.5) + V3(0, 70, 0) - vel) * (L.Kd * 0.5)
	end
	if acc.Magnitude > L.MaxAcc then
		acc = acc.Unit * L.MaxAcc
	end
	a.force.Force = (acc + V3(0, a.g, 0)) * a.mass
end

---------------------------------------------------------------------------------------------------------------------
-- MY RIG
---------------------------------------------------------------------------------------------------------------------
local runOut: { untilT: number, dir: Vector3 }? = nil

local function bindSwitch(on: boolean)
	if on then
		ContextActionService:BindActionAtPriority(SWITCH_ACTION, function(_, state)
			if state == Enum.UserInputState.Begin then
				SkydiveController.switch()
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value + 40, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)
	else
		ContextActionService:UnbindAction(SWITCH_ACTION)
	end
end

local function teardown(sendLand: boolean)
	local r = rig
	if not r then
		return
	end
	rig = nil
	r.over = true
	bindSwitch(false)
	pcall(function()
		r.lv:Destroy()
		r.ao:Destroy()
		r.att:Destroy()
	end)
	if r.hum.Parent then
		r.hum.PlatformStand = false
		-- SKYDIVE review: never GettingUp while seated (another system put me in a car): it would stand me out of the seat
		if r.hum.SeatPart == nil then
			pcall(function()
				r.hum:ChangeState(Enum.HumanoidStateType.GettingUp)
			end)
		end
	end
	view.diving = false
	view.phase = nil
	view.canSwitch, view.low = false, false
	if sendLand then
		Net.send("Skydive", "land")
		-- the landing: the camera's low sweep; under the canopy the body runs out a few steps the way it flew
		view.landUntil = os.clock() + K.Camera.Land.Time
		if r.d.phase == "canopy" and r.root.Parent then
			runOut = { untilT = os.clock() + 0.7, dir = r.d.heading }
			pcall(function()
				r.root.AssemblyLinearVelocity = r.d.heading * math.min(V3(r.d.v.X, 0, r.d.v.Z).Magnitude, 16)
			end)
		end
	end
end

local function begin(data: any)
	if type(data) ~= "table" or typeof(data.vel) ~= "Vector3" then
		return
	end
	teardown(false)
	-- the server has just taken me out of the seat: wait (a moment at most) until this client has too
	local t0 = os.clock()
	local char, hum, root
	while os.clock() - t0 < 1.5 do
		char = player.Character
		hum = char and char:FindFirstChildOfClass("Humanoid")
		root = char and char:FindFirstChild("HumanoidRootPart")
		-- (SKYDIVE review: the attribute is waited for too: it may land a moment after the remote)
		if hum and root and root:IsA("BasePart") and hum.SeatPart == nil and hum.Health > 0 and player:GetAttribute("Skydive") ~= nil then
			break
		end
		RunService.Heartbeat:Wait()
	end
	if not (char and hum and root and root:IsA("BasePart")) or hum.SeatPart ~= nil or player:GetAttribute("Skydive") == nil then
		return
	end
	local rootPart = root :: BasePart
	local humanoid = hum :: Humanoid
	humanoid.PlatformStand = true
	local att = Instance.new("Attachment")
	att.Name = "SkydiveAtt"
	att.Parent = rootPart
	local lv = Instance.new("LinearVelocity")
	lv.Name = "SkydiveVelocity"
	lv.Attachment0 = att
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.MaxForce = math.huge
	lv.VectorVelocity = data.vel
	lv.Parent = rootPart
	local ao = Instance.new("AlignOrientation")
	ao.Name = "SkydiveTurn"
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.Attachment0 = att
	ao.RigidityEnabled = false
	ao.Responsiveness = 18
	ao.MaxTorque = math.huge
	ao.Parent = rootPart
	pcall(function()
		rootPart.AssemblyLinearVelocity = data.vel
	end)
	local d = Skydive.newDive(rootPart.Position, data.vel, if typeof(data.look) == "Vector3" then data.look else nil, data.auto == true)
	ao.CFrame = Skydive.orient(d, rootPart.Position).Rotation
	rig = { char = char :: Model, hum = humanoid, root = rootPart, att = att, lv = lv, ao = ao, d = d, prev = rootPart.Position, slowFor = 0, switchAt = -math.huge, over = false }
	view.diving = true
	view.phase = "fall"
	view.rings = 0
	view.total = tonumber(data.total) or #Skydive.rings()
	view.quest = inQuest()
	view.first = data.hint == true
	view.last = nil
	runOut = nil
	bindSwitch(true)
end

-- THE SWITCH: open the canopy / cut it away (the rules say whether it may; the server checks the same)
function SkydiveController.switch()
	local r = rig
	if not r then
		return
	end
	local d = r.d
	if d.phase == "fall" then
		if Skydive.canOpen(d) then
			Skydive.open(d)
			r.switchAt = os.clock()
			view.phase = "canopy"
			Net.send("Skydive", "open")
		end
	elseif Skydive.canCut(d) then
		Skydive.cut(d)
		r.switchAt = os.clock()
		view.phase = "fall"
		Net.send("Skydive", "cut")
	end
end

function SkydiveController.buy()
	if view.offer then
		Net.send("Skydive", "buy")
	end
end

-- the move control as this step's input: free fall = the stick turned into the world by the camera (flat) and the
-- camera's flat way; canopy = its left / right share and forward (+) / back (-)
local function readInput(): any
	local c = getControls()
	local mv = Vector3.zero
	if c and c.GetMoveVector then
		local ok, v = pcall(c.GetMoveVector, c)
		if ok and typeof(v) == "Vector3" then
			mv = v
		end
	end
	local cam = workspace.CurrentCamera
	local look = (cam and Skydive.flat(cam.CFrame.LookVector)) or (cam and Skydive.flat(cam.CFrame.UpVector)) or V3(0, 0, -1)
	local right = V3(-look.Z, 0, look.X)
	local world = right * mv.X + look * (-mv.Z)
	if world.Magnitude > 1 then
		world = world.Unit
	end
	return { move = world, look = look, turn = mv.X, drive = -mv.Z }
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.IgnoreWater = false
-- SKYDIVE review: only what a body can stand on ends the dive, as the server's judge reads it (RespectCanCollide there too)
groundParams.RespectCanCollide = true

local function stepRig(dt: number)
	local r = rig
	if not r then
		return
	end
	if not r.root.Parent or r.hum.Health <= 0 or player.Character ~= r.char then
		teardown(false)
		return
	end
	-- SKYDIVE review: seated again (another system put me in a car): the rig goes at once, or its LinearVelocity drags the car
	if r.hum.SeatPart ~= nil then
		teardown(false)
		return
	end
	local d = r.d
	local pos = r.root.Position
	d.p = pos
	local wasFall = d.phase == "fall"
	Skydive.step(d, readInput(), dt)
	if wasFall and d.phase == "canopy" then
		r.switchAt = os.clock()
		Net.send("Skydive", "open") -- (opened by itself at the floor)
	end
	r.lv.VectorVelocity = d.v
	r.ao.CFrame = Skydive.orient(d, pos).Rotation
	r.prev = pos
	view.phase = d.phase
	view.height = Skydive.heightMetres(pos.Y)
	view.quest = inQuest()
	view.pos, view.heading, view.speed, view.sink = pos, d.heading, d.v.Magnitude, -d.v.Y
	view.canSwitch = if d.phase == "fall" then Skydive.canOpen(d) else Skydive.canCut(d)
	view.low = d.phase == "canopy" and pos.Y < K.Canopy.CutMinY
	-- touched something under the feet (ground, sand, water)?
	local list: { Instance } = { r.char, folder() }
	for _, name in { "Cars", "LocalTraffic", "LocalEffects", "MissionLocal" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	groundParams.FilterDescendantsInstances = list
	local reach = r.hum.HipHeight + r.root.Size.Y / 2 + 0.6 + math.max(0, -r.root.AssemblyLinearVelocity.Y) * dt * 2
	local hit = workspace:Raycast(pos, V3(0, -reach, 0), groundParams)
	-- or held up by something (a cliff face, a wall): much slower than the flight wants for a while
	local actual = r.root.AssemblyLinearVelocity.Magnitude
	if d.t > 1.5 and actual < d.v.Magnitude * 0.35 then
		r.slowFor += dt
	else
		r.slowFor = 0
	end
	if hit or r.slowFor > 0.6 then
		teardown(true)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- EVERY DIVER: animation, canopy, trails
---------------------------------------------------------------------------------------------------------------------
type Look = {
	canopy: Model?, cells: { BasePart }, openT: number, openAt: number, joints: { [string]: any }, char: Model?, phase: string?,
	pose: any, trails: { Trail }, ribbons: { Trail }, extra: { Instance }, seed: number, sway: number,
}
local looks: { [Player]: Look } = {}
local paintCache: { [string]: Color3 } = {}
local streaks: { part: BasePart, emitter: ParticleEmitter }? = nil

local function paintColor(id: any): Color3
	if type(id) ~= "string" then
		return K.Look.Red
	end
	local c = paintCache[id]
	if c then
		return c
	end
	c = K.Look.Red
	for _, row in (Config.Cosmetics and Config.Cosmetics.Paint) or {} do
		if row.id == id and type(row.color) == "table" and not row.galaxy then
			c = Color3.fromRGB(row.color[1] or 214, row.color[2] or 52, row.color[3] or 48)
			break
		end
	end
	paintCache[id] = c
	return c
end

local function jointsOf(char: Model): { [string]: any }
	local out = {}
	for _, name in SkydiveView.Joints do
		local j = char:FindFirstChild(name, true)
		if j and (j:IsA("Motor6D") or j:IsA("AnimationConstraint")) then
			out[name] = j
		end
	end
	return out
end

local function ribbon(a0: Attachment, a1: Attachment, life: number, alpha: number, parent: Instance): Trail
	local T = K.Look.Trails
	local t = Instance.new("Trail")
	t.Name = "SkydiveTrail"
	t.Attachment0, t.Attachment1 = a0, a1
	t.Lifetime = life
	t.MinLength = 0.2
	t.FaceCamera = true
	t.LightEmission = 0.5
	t.Color = ColorSequence.new(T.Color)
	t.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, alpha), NumberSequenceKeypoint.new(1, 1) })
	t.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.2) })
	t.Enabled = false
	t.Parent = parent
	return t
end

-- ribbons from the hands and feet (free fall): two attachments a ribbon's width apart on each
local function buildTrails(look: Look, char: Model)
	local T = K.Look.Trails
	for _, name in { "LeftHand", "RightHand", "LeftFoot", "RightFoot" } do
		local p = char:FindFirstChild(name)
		if p and p:IsA("BasePart") then
			local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
			a0.Name, a1.Name = "SkydiveTrailA", "SkydiveTrailB"
			a0.Position, a1.Position = V3(-T.Width / 2, 0, 0), V3(T.Width / 2, 0, 0)
			a0.Parent, a1.Parent = p, p
			table.insert(look.trails, ribbon(a0, a1, T.Life, 0.35, p))
			table.insert(look.extra, a0)
			table.insert(look.extra, a1)
		end
	end
end

local function buildCanopy(p: Player, look: Look, root: BasePart)
	local L = K.Look.Canopy
	local m = Instance.new("Model")
	m.Name = "Canopy_" .. p.UserId
	local main = paintColor(p:GetAttribute("SkyPaint"))
	local cells = {}
	for k = 1, L.Cells do
		local c = Instance.new("Part")
		c.Name = "Cell"
		c.Size = V3(L.Chord, L.Thick, L.Depth)
		c.Anchored = true
		c.CanCollide, c.CanQuery, c.CanTouch = false, false, false
		c.CastShadow = false
		c.Material = Enum.Material.Fabric
		c.Color = if k % 2 == 1 then main else K.Look.White
		c.TopSurface, c.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		c.CFrame = root.CFrame
		c.Parent = m
		table.insert(cells, c)
	end
	-- lines from the outer cells and the middle to the shoulders (beams: no parts); a soft ribbon from each tip
	local R = K.Look.Trails.Ribbon
	for _, row in { { 1, -1 }, { #cells, 1 }, { math.ceil(#cells / 2), -0.4 }, { math.ceil(#cells / 2), 0.4 } } do
		local cell = cells[row[1]]
		local a0 = Instance.new("Attachment")
		a0.Name = "SkydiveLine"
		a0.Position = V3(row[2] * 0.9, 1.2, 0)
		a0.Parent = root
		local a1 = Instance.new("Attachment")
		a1.Position = V3(0, -L.Thick / 2, 0)
		a1.Parent = cell
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1 = a0, a1
		b.Width0, b.Width1 = 0.08, 0.08
		b.Color = ColorSequence.new(K.Look.Line)
		b.FaceCamera = true
		b.Segments = 1
		b.Parent = cell
	end
	for _, k in { 1, #cells } do
		local cell = cells[k]
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Position, a1.Position = V3(0, 0, L.Depth / 2 - R.Width), V3(0, 0, L.Depth / 2)
		a0.Parent, a1.Parent = cell, cell
		local t = ribbon(a0, a1, R.Life, R.Transparency, cell)
		t.Enabled = true
		table.insert(look.ribbons, t)
	end
	m.Parent = folder()
	look.canopy = m
	look.cells = cells
	look.openT = 0
	look.openAt = os.clock()
end

local function dropCanopy(look: Look)
	if look.canopy then
		look.canopy:Destroy()
		look.canopy = nil
	end
	table.clear(look.cells)
	table.clear(look.ribbons)
	local char = look.char
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root then
		for _, a in root:GetChildren() do
			if a.Name == "SkydiveLine" then
				a:Destroy()
			end
		end
	end
end

local function dropLook(p: Player)
	local look = looks[p]
	if not look then
		return
	end
	looks[p] = nil
	dropCanopy(look)
	for _, t in look.trails do
		t:Destroy()
	end
	for _, a in look.extra do
		a:Destroy()
	end
	for _, j in look.joints do
		pcall(function()
			j.Transform = CFrame.identity
		end)
	end
end

-- wind streaks for my own free fall: an unseen plate ahead of the body along its way, throwing short streaks back past it
local function stepStreaks(on: boolean, pos: Vector3?, vel: Vector3?)
	local S = K.Look.Trails.Streaks
	if not on or not pos or not vel or vel.Magnitude < K.Look.Trails.MinSpeed or quality() <= K.Look.Trails.LowOff then
		if streaks then
			streaks.emitter.Enabled = false
		end
		return
	end
	local s = streaks
	if not s or not s.part.Parent then
		local part = Instance.new("Part")
		part.Name = "SkydiveWind"
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.Transparency = 1
		part.CastShadow = false
		part.Size = V3(2 * S.Spread, 0.2, 2 * S.Spread)
		local e = Instance.new("ParticleEmitter")
		e.Name = "Streaks"
		e.EmissionDirection = Enum.NormalId.Top
		e.Lifetime = NumberRange.new(S.Life * 0.7, S.Life)
		e.Speed = NumberRange.new(S.Speed)
		e.Orientation = Enum.ParticleOrientation.VelocityParallel
		e.Squash = NumberSequence.new(-2.6) -- (negative = long thin streaks along their way; positive would be discs)
		e.Size = NumberSequence.new(S.Size)
		e.Color = ColorSequence.new(K.Look.Trails.Color)
		e.LightEmission = 0.4
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.45), NumberSequenceKeypoint.new(1, 1) })
		local okT, Vfx = pcall(function()
			return require(Shared:WaitForChild("VfxTextures") :: any)
		end)
		if okT and Vfx and Vfx.get then
			local tex = Vfx.get("Spark", "")
			if tex ~= "" then
				e.Texture = tex
			end
		end
		e.Parent = part
		part.Parent = folder()
		s = { part = part, emitter = e }
		streaks = s
	end
	local st = s :: { part: BasePart, emitter: ParticleEmitter }
	local dir = vel.Unit
	-- the plate 22 studs on along the way, its top facing back at the body
	local at = pos + dir * 22
	local up = if math.abs(dir.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis
	st.part.CFrame = CFrame.lookAt(at, at + dir, up) * CFrame.Angles(math.rad(90), 0, 0)
	st.emitter.Rate = S.Rate * math.clamp(vel.Magnitude / (K.Fall.Down * K.Fall.DiveMul), 0.3, 1.2)
	st.emitter.Enabled = true
end

local function poseAll(dt: number)
	local cam = workspace.CurrentCamera
	local camPos = cam and cam.CFrame.Position or Vector3.zero
	local parts, cfs = {}, {}
	local now = os.clock()
	for _, p in Players:GetPlayers() do
		local phase = p:GetAttribute("Skydive")
		-- SKYDIVE review: nobody diving and nothing drawn for them = one attribute read a player a frame, nothing more
		if phase ~= "Fall" and phase ~= "Canopy" and not looks[p] then
			continue
		end
		local char = p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local diving = (phase == "Fall" or phase == "Canopy") and root ~= nil and root:IsA("BasePart")
			and (p == player or ((root :: BasePart).Position - camPos).Magnitude <= K.Look.DrawWithin)
		if not diving then
			if looks[p] then
				dropLook(p)
			end
			continue
		end
		local rootPart = root :: BasePart
		local look = looks[p]
		if not look or look.char ~= char then
			if look then
				dropLook(p)
			end
			look = {
				canopy = nil, cells = {}, openT = 0, openAt = now, joints = jointsOf(char :: Model), char = char, phase = nil, pose = {},
				trails = {}, ribbons = {}, extra = {}, seed = (p.UserId % 97) / 9, sway = 0,
			}
			looks[p] = look
			buildTrails(look, char :: Model)
		end
		local lk = look :: Look
		-- mine: the dive itself (the phase too: the attribute follows a moment later); another's: read off its body
		local r = if p == player then rig else nil
		local key = if r then (if r.d.phase == "canopy" then "canopy" else "fall") else (if phase == "Canopy" then "canopy" else "fall")
		local vel = rootPart.AssemblyLinearVelocity
		local s: any
		if r then
			local d = r.d
			s = {
				t = now, sink = -d.v.Y, lean = d.lean, bank = d.bank, turn = d.turn / K.Canopy.Turn, flare = d.flare, seed = lk.seed,
				open = if d.openAt then d.t - d.openAt else nil,
				tumble = if d.tumble and d.t < K.Launch.Tumble then d.t / K.Launch.Tumble else nil,
			}
		else
			s = SkydiveView.guess(key, vel, rootPart.CFrame, now, if key == "canopy" then now - lk.openAt else nil, lk.seed)
			if key == "canopy" then
				-- (the turn: how fast the body's facing turns)
				s.turn = math.clamp(-math.deg(rootPart.AssemblyAngularVelocity.Y) / K.Canopy.Turn, -1, 1)
			end
		end
		SkydiveView.pose(key, s, lk.pose)
		for name, j in lk.joints do
			local a = lk.pose[name]
			if a and j.Parent then
				j.Transform = CFrame.Angles(math.rad(a[1]), math.rad(a[2]), math.rad(a[3]))
			end
		end
		local fast = key == "fall" and vel.Magnitude >= K.Look.Trails.MinSpeed
		for _, t in lk.trails do
			if t.Enabled ~= fast then
				t.Enabled = fast
			end
		end
		if key == "canopy" then
			if not lk.canopy then
				buildCanopy(p, lk, rootPart)
			end
			local L = K.Look.Canopy
			lk.openT = math.min(L.Open, lk.openT + dt)
			local grow = 0.25 + 0.75 * (lk.openT / L.Open)
			-- over the body on a level frame along its facing, rolled a little into the turn (it lags the body: a sway)
			local turn = math.clamp(s.turn or 0, -1, 1)
			lk.sway += (turn - lk.sway) * (1 - math.exp(-dt / 0.35))
			local f = Skydive.flat(rootPart.CFrame.LookVector) or V3(0, 0, -1)
			local base = CFrame.lookAt(rootPart.Position, rootPart.Position + f) * CFrame.Angles(0, 0, -math.rad(L.Sway) * lk.sway)
			local span = math.rad(L.Span) * grow
			for k, c in lk.cells do
				local a = -span / 2 + span * (k - 0.5) / #lk.cells
				local local_ = CFrame.new(L.ArcR * math.sin(a), L.Up - L.ArcR + L.ArcR * math.cos(a), 0) * CFrame.Angles(0, 0, -a)
				table.insert(parts, c)
				table.insert(cfs, base * local_)
			end
		elseif lk.canopy then
			dropCanopy(lk)
		end
		lk.phase = key
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	local r = rig
	stepStreaks(r ~= nil and r.d.phase == "fall", r and r.root.Position, r and r.d.v)
end

---------------------------------------------------------------------------------------------------------------------
-- The server's words
---------------------------------------------------------------------------------------------------------------------
local function onSkydive(kind: string, data: any)
	if kind == "start" then
		view.offer = nil
		task.spawn(begin, data)
	elseif kind == "launch" then
		view.offer = nil
		view.rideFirst = type(data) == "table" and data.hint == true
		view.rideTime = (type(data) == "table" and tonumber(data.time)) or K.Launch.Time
	elseif kind == "offer" then
		view.offer = if type(data) == "table" then { price = tonumber(data.price) or K.Shop.Price, pad = data.pad } else nil
	elseif kind == "ring" then
		-- a ring the server counted: its boost (a ring pays nothing), the burst, the game's boost sound
		local r = rig
		if r then
			Skydive.boost(r.d)
			view.boostAt = os.clock()
			burst(r.root.Position)
			boostSound()
		end
		if type(data) == "table" and type(data.got) == "number" then
			view.rings = data.got
		end
	elseif kind == "end" then
		teardown(false)
		view.last = data
		view.lastAt = os.clock()
	end
end

function SkydiveController.state(): any
	return view
end

-- what the skydive camera should frame now: the car on the ascent, the body in the dive, the body for a moment after a
-- touch-down; nil = nothing (the game's own camera)
function SkydiveController.camInfo(): any
	local a = asc
	if a and view.phase == "ascent" and a.chassis.Parent then
		return { phase = "ascent", pos = a.chassis.Position, heading = Skydive.flat(a.vel) or Skydive.launchDir(a.pad), speed = a.chassis.AssemblyLinearVelocity.Magnitude }
	end
	local r = rig
	if r and r.root.Parent then
		return { phase = r.d.phase, pos = r.root.Position, heading = r.d.heading, speed = r.d.v.Magnitude }
	end
	if os.clock() < view.landUntil and player:GetAttribute("Skydive") ~= "Back" then
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and hum and hum.Health > 0 and hum.SeatPart == nil then
			return { phase = "land", pos = root.Position, heading = view.heading, speed = 0 }
		end
	end
	return nil
end

function SkydiveController:Init() end

function SkydiveController:Start()
	Net.listen("Skydive", onSkydive)
	-- the put-back (attribute "Back") or anything else ending the dive on the server: the rig goes; the server's phase
	-- adopted when it opened the canopy and this client hasn't (its own floor)
	player:GetAttributeChangedSignal("Skydive"):Connect(function()
		local v = player:GetAttribute("Skydive")
		local r = rig
		if r and v ~= "Fall" and v ~= "Canopy" then
			teardown(false)
		elseif r and v == "Canopy" and r.d.phase == "fall" and os.clock() - r.switchAt > 0.7 then
			Skydive.open(r.d)
		end
	end)
	-- off the pad (or launched): the card goes
	player:GetAttributeChangedSignal("SkyArm"):Connect(function()
		if player:GetAttribute("SkyArm") == nil then
			view.offer = nil
		end
	end)
	player.CharacterRemoving:Connect(function()
		teardown(false)
		endAscent()
	end)
	Players.PlayerRemoving:Connect(function(p)
		dropLook(p)
	end)
	RunService.PreSimulation:Connect(function(dt: number)
		local ok0, err0 = pcall(stepAscent, dt)
		if not ok0 then
			warn("[SkydiveController] ascent", err0)
			endAscent()
		end
		local ok, err = pcall(stepRig, dt)
		if not ok then
			warn("[SkydiveController]", err)
		end
		local ok2, err2 = pcall(poseAll, dt)
		if not ok2 then
			warn("[SkydiveController] pose", err2)
		end
	end)
	-- the run-out after a canopy landing: a few steps the way it flew (after the move control's own word each frame)
	RunService:BindToRenderStep("RoadsterSkydiveRunOut", Enum.RenderPriority.Character.Value + 1, function()
		local ro = runOut
		if not ro then
			return
		end
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if os.clock() > ro.untilT or not hum or hum.SeatPart ~= nil or player:GetAttribute("Skydive") == "Back" then
			runOut = nil
			return
		end
		hum:Move(ro.dir, false)
	end)
end

return SkydiveController
