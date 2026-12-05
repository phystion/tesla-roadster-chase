--!strict
-- Controllers/RaceFeatureController (sky agent, races local copy 2026-11-06; boost effects by tracks2 the same day): the
-- race track features' effects on the LOCAL player's own car, for anyone who drives into them (racer or not). Numbers:
-- Race/FeatureConfig.
--   HOOP  (tag RaceHoop, a ring's invisible HoopZone, attribute Radius): the chassis passing through the ring's plane
--         inside Radius + Margin = a push of Hoop.Add studs/s along the car's travel, spread over Hoop.Time.
--   BOOST (tag RaceBoost, the pad's plate): the chassis over the pad = the same kind of push along the pad, the way
--         the car drives over it (2026-11-07, user: "boosts shoud work driving either direction on them"): moving within
--         Boost.MaxAngle degrees of the arrow = pushed along the arrow, within it of the reverse arrow = pushed along the
--         reverse (its own way); crossing it more sideways, or standing still (under 1 stud/s) = nothing (no cooldown
--         either, so it fires once the car heads along it). Every pad, the race's and the map's loop pads
--         (build/map/loopboosts.lua) alike; a plate's attribute MaxAngle (degrees) overrides the config's angle.
--   FLOAT (tag RaceFloat, an invisible FloatZone box, attribute Lift): inside, the car keeps Float.Gravity of its
--         gravity, plus Lift studs/s^2 up (never rising faster than Float.MaxRise), eased in and out.
--   LAUNCH (ACTIVITIES 2026-11-23, contract G2: the jump pads and ROADSTER LABS' rail cannon; tag RaceLaunch, an invisible
--         LaunchZone box over a round plate, its LookVector the arrow; attributes LaunchV, LaunchU, LaunchTime, MaxAngle,
--         MinSpeed): the chassis crossing the box's middle plane along the arrow (within MaxAngle of it, at MinSpeed+ along
--         it) = for LaunchTime s the car's velocity is driven to LaunchV along the arrow and LaunchU up (sideways to 0), at
--         the rate that gets there at the end (its weight held off meanwhile), never past LAUNCH_MAXACC studs/s^2: then it
--         flies (the arcs are proven with this rule: tools/g2_reach.py). The same push, effects and one force as the rest.
-- How: one VectorForce "#RaceForce" on the car's #Weight part, next to AChassis' own ArcadeForce (Arcade rewrites
-- that one every frame, so it can't carry ours), written only when it changes. A push is a steady acceleration over
-- a fraction of a second, never a velocity kick: AChassis/Arcade compares every frame's velocity with the last one
-- and calls anything over Crash.ImpactMin (22 studs/s) an impact (crash sound; over WreckSpeed 60 a wreck). At
-- 60 fps a push adds 2 studs/s a frame. Every push stops at the car's TopSpeed x (1 + CapBonus), inside
-- VehicleService's movement sanity limit (FeatureConfig.sanityLimit). Detection is maths (CanTouch is off on every
-- track part). Client-made constraints act on the car because its owner simulates it (Arcade's #Steady does the
-- same); nothing here replicates or touches the server.
--
-- A BOOST TAKEN (ring or pad, 2026-11-06 tracks2; user: "rings should give a boost, and boost vfx in general needs to
-- be imrpvoed same with sfx"; FeatureConfig.Effects): both boost sounds layered through the SFX group, the view's
-- field of view kicked a few degrees (a render step after CameraController, which writes the FOV every frame, so the
-- kick never piles up), a burst of speed lines and a cyan glow on the screen edges (one ScreenGui made once, under the
-- HUD), a short cyan trail off the car's rear corners for the push (two Trails on attachments of its own on the
-- chassis: the car's own BOOST flames in ExhaustFxController are never touched), and the ring / pad flashing bright.
-- Everything is pooled: nothing is made per frame, the animator does nothing while no effect runs. No Neon.
-- Test hooks: RaceFeatureController.debug, RaceFeatureController.debugBoost(kind) (plays the effects on my car).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FeatureConfig = require(Shared:WaitForChild("Race"):WaitForChild("FeatureConfig"))
local DriveConfig = require(Shared:WaitForChild("DriveConfig"))

local RaceFeatureController = {}

local Y = Vector3.yAxis
local H, B, F = FeatureConfig.Hoop, FeatureConfig.Boost, FeatureConfig.Float
local E = FeatureConfig.Effects

type Kick = { dir: Vector3, accel: number, untilT: number, cap: number }

local driveController: any = nil
local hoops: { [BasePart]: number } = {} -- part -> cooldown end (os.clock)
local boosts: { [BasePart]: number } = {}
local floats: { [BasePart]: boolean } = {}
local kicks: { Kick } = {}
-- ACTIVITIES 2026-11-23 (contract G2): the launch plates' zones (-> cooldown end) and the launch under way. 420 studs/s^2 =
-- 7 studs/s a frame at 60 fps, 14 at 30, 21 at 20; under 20 fps a frame's change is held to LAUNCH_FRAME_DV (AChassis'
-- Crash.ImpactMin is 22) and the push may run on up to LAUNCH_EXTRA s to reach its speed
local LAUNCH_MAXACC = 420
local LAUNCH_FRAME_DV = 21
local LAUNCH_EXTRA = 0.25
local LAUNCH_COOLDOWN = 1.5
local launches: { [BasePart]: number } = {}
local launch: { untilT: number, endT: number, target: Vector3 }? = nil
local floatK = 0
local lastPos: Vector3? = nil
local carModel: Model? = nil
local force: VectorForce? = nil
local lastForce = Vector3.zero

-- (tests) the last frame's state
RaceFeatureController.debug = {
	kicks = 0,
	float = 0,
	force = Vector3.zero,
	hoopHits = 0,
	boostHits = 0,
	effects = 0,
	fovAdded = 0,
	launchHits = 0, -- (G2) launches started
	launching = false, -- (G2) a launch's push under way this frame
}

local function watch(tag: string, set: { [BasePart]: any }, value: any)
	local function add(inst: Instance)
		if inst:IsA("BasePart") then
			set[inst] = value
		end
	end
	for _, inst in CollectionService:GetTagged(tag) do
		add(inst)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(inst: Instance)
		set[inst :: any] = nil
	end)
end

---------------------------------------------------------------------------------------------------------
-- Boost effects (pooled)
---------------------------------------------------------------------------------------------------------
local fx = {
	sounds = {} :: { Sound },
	start = -math.huge, -- os.clock of the last boost
	fovWritten = nil :: number?, -- the FOV this controller last wrote (CameraController rewrites it every frame)
	gui = nil :: ScreenGui?,
	streaks = {} :: { { frame: Frame, ang: number, r0: number, len: number, delay: number } },
	edges = {} :: { Frame },
	trailUntil = -math.huge,
	trails = {} :: { Trail },
	trailAtt = {} :: { Attachment },
	flashes = {} :: { { parts: { BasePart }, colors: { Color3 }, t0: number } },
	running = false,
	rng = Random.new(),
}

local function sfxGroup(): SoundGroup?
	local g = SoundService:FindFirstChild("RoadsterSfx", true)
	return if g and g:IsA("SoundGroup") then g else nil
end

local function playSounds(kind: string)
	if not RunService:IsRunning() then
		return -- (edit-mode code checks: never leave Sounds in the place)
	end
	if #fx.sounds == 0 then
		for _, s in E.Sounds do
			local snd = Instance.new("Sound")
			snd.Name = "RaceBoost"
			snd.SoundId = s.id
			snd.Volume = s.volume
			snd.Parent = SoundService
			table.insert(fx.sounds, snd)
		end
	end
	local g = sfxGroup()
	local pitch = E.Pitch[kind] or 1
	for _, snd in fx.sounds do
		if g and snd.SoundGroup ~= g then
			snd.SoundGroup = g
		end
		snd.PlaybackSpeed = pitch
		snd.TimePosition = 0
		snd:Play()
	end
end

-- the overlay: speed lines + an edge glow, made once (under the HUD: RoadsterUI is DisplayOrder 50)
local function buildGui(): ScreenGui?
	if fx.gui and fx.gui.Parent then
		return fx.gui
	end
	local pg = Players.LocalPlayer and Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return nil
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "RaceBoostFx"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.DisplayOrder = 40
	gui.Enabled = false
	table.clear(fx.streaks)
	table.clear(fx.edges)
	for _ = 1, E.Streaks do
		local f = Instance.new("Frame")
		f.Name = "Streak"
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.BorderSizePixel = 0
		f.BackgroundColor3 = E.Hot
		f.BackgroundTransparency = 1
		local g = Instance.new("UIGradient")
		g.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.55, 0.05),
			NumberSequenceKeypoint.new(0.8, 0.25),
			NumberSequenceKeypoint.new(1, 1),
		})
		g.Color = ColorSequence.new(E.Color, E.Hot)
		g.Parent = f
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(1, 0)
		c.Parent = f
		f.Parent = gui
		table.insert(fx.streaks, { frame = f, ang = 0, r0 = 0, len = 0, delay = 0 })
	end
	-- the glow: four edge bands, each fading toward the middle of the screen
	local function edge(name: string, pos: UDim2, size: UDim2, anchor: Vector2, rot: number)
		local f = Instance.new("Frame")
		f.Name = name
		f.Position = pos
		f.Size = size
		f.AnchorPoint = anchor
		f.BorderSizePixel = 0
		f.BackgroundColor3 = E.Color
		f.BackgroundTransparency = 1
		local g = Instance.new("UIGradient")
		g.Rotation = rot
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
		g.Parent = f
		f.Parent = gui
		table.insert(fx.edges, f)
	end
	edge("Top", UDim2.fromScale(0.5, 0), UDim2.fromScale(1, 0.16), Vector2.new(0.5, 0), 90)
	edge("Bottom", UDim2.fromScale(0.5, 1), UDim2.fromScale(1, 0.16), Vector2.new(0.5, 1), -90)
	edge("Left", UDim2.fromScale(0, 0.5), UDim2.fromScale(0.12, 1), Vector2.new(0, 0.5), 0)
	edge("Right", UDim2.fromScale(1, 0.5), UDim2.fromScale(0.12, 1), Vector2.new(1, 0.5), 180)
	gui.Parent = pg
	fx.gui = gui
	return gui
end

-- the trail off the car's rear corners (attachments of our own on the chassis; made with the force, see attach)
local function buildTrail(ch: BasePart)
	for _, t in fx.trails do
		t:Destroy()
	end
	for _, a in fx.trailAtt do
		a:Destroy()
	end
	table.clear(fx.trails)
	table.clear(fx.trailAtt)
	local half = ch.Size / 2
	for _, sx in { -1, 1 } do
		-- local +Z = the car's rear (AChassis: the front wheels sit at -Z); low on the rear corners
		local a0 = Instance.new("Attachment")
		a0.Name = "#RaceTrail0"
		a0.Position = Vector3.new(sx * (half.X - 0.7), -half.Y + 0.15, half.Z - 0.3)
		a0.Parent = ch
		local a1 = Instance.new("Attachment")
		a1.Name = "#RaceTrail1"
		a1.Position = a0.Position + Vector3.new(0, 1.0, 0)
		a1.Parent = ch
		local t = Instance.new("Trail")
		t.Name = "#RaceBoostTrail"
		t.Attachment0 = a0
		t.Attachment1 = a1
		t.FaceCamera = true
		t.Lifetime = 0.32
		t.MinLength = 0.2
		t.LightEmission = 1
		t.LightInfluence = 0
		t.Color = ColorSequence.new(E.Hot, E.Color)
		t.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
		t.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.25) })
		t.Enabled = false
		t.Parent = ch
		table.insert(fx.trails, t)
		table.insert(fx.trailAtt, a0)
		table.insert(fx.trailAtt, a1)
	end
end

-- the ring / pad that gave the boost flashes bright (local colour change only)
local function flash(model: Instance?)
	if not model then
		return
	end
	local parts, colors = {}, {}
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") and (p.Name == "Ring" or p.Name == "Chevron" or p.Name == "BoostPad") then
			table.insert(parts, p)
			table.insert(colors, p.Color)
		end
	end
	if #parts > 0 then
		-- a ring hit again while it still flashes: start over from its own colours
		for i = #fx.flashes, 1, -1 do
			if fx.flashes[i].parts[1] == parts[1] then
				local old = fx.flashes[i]
				for k, p in old.parts do
					p.Color = old.colors[k]
				end
				colors = table.clone(old.colors)
				table.remove(fx.flashes, i)
			end
		end
		table.insert(fx.flashes, { parts = parts, colors = colors, t0 = os.clock() })
	end
end

local function trigger(kind: string, source: Instance?)
	fx.start = os.clock()
	fx.trailUntil = fx.start + E.TrailTime
	for _, t in fx.trails do
		t.Enabled = true
	end
	playSounds(kind)
	flash(source)
	local gui = buildGui()
	if gui then
		local rng = fx.rng
		for _, s in fx.streaks do
			s.ang = rng:NextNumber(0, 2 * math.pi)
			s.r0 = rng:NextNumber(0.42, 0.62)
			s.len = rng:NextNumber(0.14, 0.24)
			s.delay = rng:NextNumber(0, 0.12)
		end
		gui.Enabled = true
	end
	fx.running = true
	RaceFeatureController.debug.effects += 1
end

-- every frame while an effect runs: lines, glow, flashes, the trail switch
local function animate()
	if not fx.running then
		return
	end
	local now = os.clock()
	local t = now - fx.start
	local busy = false
	local gui = fx.gui
	if gui and gui.Enabled then
		local cam = workspace.CurrentCamera
		local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
		local half = math.sqrt(vp.X * vp.X + vp.Y * vp.Y) / 2
		local thick = math.max(3, math.floor(vp.Y * 0.0075 + 0.5)) -- (thick enough to read on a phone)
		local any = false
		for _, s in fx.streaks do
			local u = (t - s.delay) / E.StreakTime
			local f = s.frame
			if u <= 0 or u >= 1 then
				f.BackgroundTransparency = 1
				if u <= 0 then
					any = true
				end
			else
				any = true
				local r = (s.r0 + 0.35 * u) * half
				local dx, dy = math.cos(s.ang), math.sin(s.ang)
				f.Position = UDim2.fromOffset(vp.X / 2 + dx * r, vp.Y / 2 + dy * r)
				f.Size = UDim2.fromOffset(s.len * vp.Y * (1 - 0.35 * u), thick)
				f.Rotation = math.deg(s.ang)
				-- in fast, out slow
				local a = if u < 0.15 then u / 0.15 else 1 - (u - 0.15) / 0.85
				f.BackgroundTransparency = 1 - 0.92 * a
			end
		end
		local g = math.clamp(1 - t / E.FlashTime, 0, 1)
		for _, e in fx.edges do
			e.BackgroundTransparency = 1 - 0.62 * g * g
		end
		if any or g > 0 then
			busy = true
		else
			gui.Enabled = false
		end
	end
	for i = #fx.flashes, 1, -1 do
		local fl = fx.flashes[i]
		local u = (now - fl.t0) / E.RingFlash
		if u >= 1 then
			for k, p in fl.parts do
				p.Color = fl.colors[k]
			end
			table.remove(fx.flashes, i)
		else
			busy = true
			local k = (1 - u) * (1 - u)
			for j, p in fl.parts do
				if p.Parent then
					p.Color = fl.colors[j]:Lerp(E.Hot, k)
				end
			end
		end
	end
	if now >= fx.trailUntil then
		for _, tr in fx.trails do
			if tr.Enabled then
				tr.Enabled = false
			end
		end
	else
		busy = true
	end
	if t < E.FovIn + E.FovOut then
		busy = true
	end
	fx.running = busy
end

-- a render step after CameraController's (Camera + 1): the kick is added on top of the FOV it just wrote
local function fovKick()
	local t = os.clock() - fx.start
	if t >= E.FovIn + E.FovOut then
		fx.fovWritten = nil
		return
	end
	local k
	if t < E.FovIn then
		k = t / E.FovIn
	else
		local u = (t - E.FovIn) / E.FovOut
		k = 1 - u * u * (3 - 2 * u)
	end
	local cam = workspace.CurrentCamera
	local lp = Players.LocalPlayer
	if not cam or not lp or lp:GetAttribute("ClientMode") ~= "Driving" or cam.CameraType ~= Enum.CameraType.Scriptable then
		return
	end
	-- nobody rewrote the FOV since our last kick (the drive camera skipped a frame): never stack a second kick
	if fx.fovWritten and math.abs(cam.FieldOfView - fx.fovWritten) < 1e-3 then
		return
	end
	local base = cam.FieldOfView
	local want = math.min(base + E.Fov * k, math.max(base, E.FovMax))
	cam.FieldOfView = want
	fx.fovWritten = want
	RaceFeatureController.debug.fovAdded = want - base
end

---------------------------------------------------------------------------------------------------------
-- The car, the force
---------------------------------------------------------------------------------------------------------
local function getCar(): Model?
	local dc = driveController
	if not dc then
		return nil
	end
	local ok, m = pcall(dc.getCar)
	if ok and typeof(m) == "Instance" and m:IsA("Model") then
		return m
	end
	return nil
end

-- the rig's mass and gravity, as AChassis/Arcade uses them
local function massOf(model: Model, ch: BasePart): (number, number)
	local dc = driveController
	if dc and dc.sim then
		local ok, v = pcall(dc.sim)
		local a = ok and v and v.arcade
		if a and type(a.mass) == "number" and type(a.g) == "number" then
			return a.mass, a.g
		end
	end
	local m = model:GetAttribute("RigMass")
	return if type(m) == "number" then m else ch.AssemblyMass, FeatureConfig.Gravity
end

local function setForce(v: Vector3)
	local f = force
	if not f then
		return
	end
	if (v - lastForce).Magnitude > 1e-3 * math.max(v.Magnitude, lastForce.Magnitude, 1) then
		f.Force = v
		lastForce = v
	end
end

local function release()
	if force then
		force:Destroy()
		force = nil
	end
	for _, t in fx.trails do
		t:Destroy()
	end
	for _, a in fx.trailAtt do
		a:Destroy()
	end
	table.clear(fx.trails)
	table.clear(fx.trailAtt)
	carModel = nil
	lastForce = Vector3.zero
	table.clear(kicks)
	launch = nil
	floatK = 0
	lastPos = nil
end

local function attach(model: Model): boolean
	local weight = model:FindFirstChild("#Weight")
	if not (weight and weight:IsA("BasePart")) then
		return false
	end
	local att = weight:FindFirstChild("ArcadeAttach")
	if not (att and att:IsA("Attachment")) then
		local a = Instance.new("Attachment")
		a.Name = "#RaceAttach"
		a.Parent = weight
		att = a
	end
	local f = Instance.new("VectorForce")
	f.Name = "#RaceForce"
	f.RelativeTo = Enum.ActuatorRelativeTo.World
	f.ApplyAtCenterOfMass = true
	f.Attachment0 = att :: Attachment
	f.Force = Vector3.zero
	f.Parent = weight
	force = f
	carModel = model
	lastForce = Vector3.zero
	local ch = model.PrimaryPart
	if ch then
		buildTrail(ch)
	end
	return true
end

local function kick(dir: Vector3, add: number, time: number, cap: number)
	if dir.Magnitude < 1e-3 then
		return
	end
	table.insert(kicks, { dir = dir.Unit, accel = add / time, untilT = os.clock() + time, cap = cap })
end

local function step(dt: number)
	local model = getCar()
	if model ~= carModel then
		release()
		if model and not attach(model) then
			model = nil
		end
	end
	if not model or not force or not force.Parent then
		if force and not force.Parent then
			release()
		end
		return
	end
	local ch = model.PrimaryPart
	if not ch or ch.Anchored or model:GetAttribute("Frozen") == true then
		setForce(Vector3.zero)
		table.clear(kicks)
		launch = nil
		lastPos = nil
		return
	end
	local now = os.clock()
	local pos = ch.Position
	local vel = ch.AssemblyLinearVelocity
	local top = model:GetAttribute("TopSpeed")
	local topSpeed = if type(top) == "number" then top else DriveConfig.TopSpeed

	-- HOOPS: the chassis crossed a ring's plane this frame, inside its radius (not across a teleport)
	local prev = lastPos
	if prev and (pos - prev).Magnitude < 60 then
		for part, cd in hoops do
			if now < cd or not part.Parent then
				continue
			end
			local cf = part.CFrame
			if (cf.Position - pos).Magnitude > 120 then
				continue
			end
			local a, b = cf:PointToObjectSpace(prev), cf:PointToObjectSpace(pos)
			if (a.Z > 0) ~= (b.Z > 0) then
				local k = a.Z / (a.Z - b.Z)
				local p = a:Lerp(b, k)
				local r = part:GetAttribute("Radius")
				local rr = (if type(r) == "number" then r else H.Radius) + H.Margin
				if p.X * p.X + p.Y * p.Y <= rr * rr then
					hoops[part] = now + H.Cooldown
					local through = if b.Z < a.Z then cf.LookVector else -cf.LookVector
					kick(if vel.Magnitude > 10 then vel.Unit else through, H.Add, H.Time, FeatureConfig.cap(topSpeed, H.CapBonus))
					RaceFeatureController.debug.hoopHits += 1
					trigger("Hoop", part.Parent)
				end
			end
		end
	end

	-- BOOST pads: the chassis over a pad
	for part, cd in boosts do
		if now < cd or not part.Parent then
			continue
		end
		local lp = part.CFrame:PointToObjectSpace(pos)
		local s = part.Size
		if math.abs(lp.X) <= s.X / 2 and math.abs(lp.Z) <= s.Z / 2 and lp.Y >= -3 and lp.Y <= B.Height then
			-- which way along the pad the car is going (none: crossing it or standing still = no push, no cooldown)
			local maxA = part:GetAttribute("MaxAngle")
			local cosA = math.cos(math.rad(if type(maxA) == "number" then maxA else (B.MaxAngle or 60)))
			local arrow = part.CFrame.LookVector
			local sp = vel.Magnitude
			local d = vel:Dot(arrow)
			local dir: Vector3? = nil
			if sp >= 1 then
				if d >= sp * cosA then
					dir = arrow
				elseif d <= -sp * cosA then
					dir = -arrow
				end
			end
			if not dir then
				continue
			end
			boosts[part] = now + B.Cooldown
			kick(dir, B.Add, B.Time, FeatureConfig.cap(topSpeed, B.CapBonus))
			RaceFeatureController.debug.boostHits += 1
			trigger("Boost", part.Parent)
		end
	end

	-- LAUNCH plates (G2): the chassis crossed a zone's middle plane along its arrow this frame (not across a teleport)
	if prev and not launch and (pos - prev).Magnitude < 60 then
		for part, cd in launches do
			if now < cd or not part.Parent then
				continue
			end
			local cf = part.CFrame
			if (cf.Position - pos).Magnitude > 160 then
				continue
			end
			-- the arrow is the LookVector = the box's local -Z: along it, local Z goes from + to -
			local a, b = cf:PointToObjectSpace(prev), cf:PointToObjectSpace(pos)
			if a.Z > 0 and b.Z <= 0 then
				local p = a:Lerp(b, a.Z / (a.Z - b.Z))
				local h = part.Size / 2
				local V, U, T = part:GetAttribute("LaunchV"), part:GetAttribute("LaunchU"), part:GetAttribute("LaunchTime")
				if math.abs(p.X) <= h.X and math.abs(p.Y) <= h.Y and type(V) == "number" and type(U) == "number" then
					local arrow = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
					arrow = if arrow.Magnitude > 1e-3 then arrow.Unit else cf.LookVector
					local maxA, minS = part:GetAttribute("MaxAngle"), part:GetAttribute("MinSpeed")
					local along = vel:Dot(arrow)
					local flat = Vector3.new(vel.X, 0, vel.Z).Magnitude
					local cosA = math.cos(math.rad(if type(maxA) == "number" then maxA else 50))
					if along >= (if type(minS) == "number" then minS else 30) and along >= flat * cosA then
						local t = if type(T) == "number" then math.clamp(T, 0.05, 1.5) else 0.2
						launches[part] = now + LAUNCH_COOLDOWN
						launch = { untilT = now + t, endT = now + t + LAUNCH_EXTRA, target = arrow * V + Y * U }
						table.clear(kicks) -- (a boost push under way would bend the arc)
						RaceFeatureController.debug.launchHits += 1
						trigger("Boost", part.Parent)
						break
					end
				end
			end
		end
	end

	-- FLOAT zones: inside a box
	local inside, lift = false, 0
	for part in floats do
		if part.Parent then
			local lp = part.CFrame:PointToObjectSpace(pos)
			local h = part.Size / 2
			if math.abs(lp.X) <= h.X and math.abs(lp.Y) <= h.Y and math.abs(lp.Z) <= h.Z then
				inside = true
				local l = part:GetAttribute("Lift")
				lift = math.max(lift, if type(l) == "number" then l else 0)
			end
		end
	end
	local rate = dt / math.max(F.Ease, 1e-3)
	floatK = if inside then math.min(floatK + rate, 1) else math.max(floatK - rate, 0)

	-- the force: pushes (each only while the car is under its cap along the push) + the anti-gravity
	local M, g = massOf(model, ch)
	local acc = Vector3.zero
	for i = #kicks, 1, -1 do
		local kk = kicks[i]
		if now >= kk.untilT then
			table.remove(kicks, i)
		elseif vel:Dot(kk.dir) < kk.cap then
			acc += kk.dir * kk.accel
		end
	end
	if floatK > 0 then
		local up = g * (1 - F.Gravity) + lift
		if vel.Y > F.MaxRise then
			up = math.min(up, g * (1 - F.Gravity)) -- rising too fast: no lift, the rest of gravity slows it
		end
		acc += Y * (up * floatK)
	end
	-- the launch (G2): velocity driven to its target at the rate that gets there at untilT, the car's weight held off,
	-- the whole of it never past LAUNCH_MAXACC (nor LAUNCH_FRAME_DV in one frame); after untilT only while still short
	local lz = launch
	if lz then
		if now >= lz.endT or (now >= lz.untilT and (lz.target - vel).Magnitude <= 4) then
			launch = nil
		else
			local left = math.max(lz.untilT - now, dt, 1 / 240)
			local want = (lz.target - vel) / left + Y * g
			local cap = math.min(LAUNCH_MAXACC, LAUNCH_FRAME_DV / math.max(dt, 1e-3))
			if want.Magnitude > cap then
				want = want.Unit * cap
			end
			acc += want
		end
	end
	setForce(acc * M)
	lastPos = pos
	local d = RaceFeatureController.debug
	d.kicks, d.float, d.force, d.launching = #kicks, floatK, acc * M, launch ~= nil
end

-- (code checks, tools/sky_feature_sim.lua) drive one frame by hand with a stand-in DriveController
RaceFeatureController._test = {
	step = step,
	setDrive = function(dc: any)
		driveController = dc
	end,
	watch = function()
		watch("RaceHoop", hoops, 0)
		watch("RaceBoost", boosts, 0)
		watch("RaceFloat", floats, true)
		watch("RaceLaunch", launches, 0) -- (G2)
	end,
	reset = release,
	animate = animate,
	fovKick = fovKick,
	fx = fx,
}

-- (Studio) play a boost's effects on my car without a ring: kind "Hoop" | "Boost"
function RaceFeatureController.debugBoost(kind: string?)
	trigger(kind or "Hoop", nil)
end

function RaceFeatureController:Init() end

function RaceFeatureController:Start()
	local controllers = script.Parent
	local dc = controllers and controllers:FindFirstChild("DriveController")
	if dc and dc:IsA("ModuleScript") then
		local ok, m = pcall(require, dc)
		if ok then
			driveController = m
		else
			warn("[RaceFeatureController] DriveController: " .. tostring(m))
		end
	end
	watch("RaceHoop", hoops, 0)
	watch("RaceBoost", boosts, 0)
	watch("RaceFloat", floats, true)
	watch("RaceLaunch", launches, 0) -- (ACTIVITIES 2026-11-23, contract G2: jump pads, the rail cannon)
	RunService.PreSimulation:Connect(step)
	RunService.RenderStepped:Connect(animate)
	RunService:BindToRenderStep("RaceBoostFov", Enum.RenderPriority.Camera.Value + 5, fovKick)
	-- preload the two boost sounds (a first boost must not be silent while they download)
	task.defer(function()
		local cp = game:GetService("ContentProvider")
		local list = {}
		for _, s in E.Sounds do
			local snd = Instance.new("Sound")
			snd.SoundId = s.id
			table.insert(list, snd)
		end
		pcall(function()
			cp:PreloadAsync(list)
		end)
		for _, snd in list do
			snd:Destroy()
		end
	end)
end

return RaceFeatureController
