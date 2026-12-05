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
--   ACTIVITIES 2 2026-11-23 (contract G2b; the user: "for the windd turbine that needs to push you up fast", "the rings
--   shouldnt give you movey just boost you in the air like a speed boost"). Two additions, both by attributes that only
--   the activities' own zones carry; a zone without them runs exactly as before (tools/g2_check.luau replays a recorded
--   path through this file and the one before it: the same force, frame for frame):
--   COLUMN (a RaceFloat zone with the attribute MaxRise: the updrafts' UpdraftColumn): not the FLOAT air but a throw. From
--         the frame the chassis is inside, the car's climb is driven to a speed that depends on the height left to the
--         zone's rest height (its top face less Top): MaxRise until Ease studs under it, then easing to 0 there (it comes to
--         rest; above it, it sinks back), by up to Kick studs/s^2 for the first COLUMN.KickTime s (so the first frame
--         already moves), then Lift, braking by up to Brake; its weight is held meanwhile and every other lift is left out.
--         The car is drawn to the zone's middle line (Pull, damped: COLUMN.Grip) until FadeAt .. FadeEnd studs under the
--         rest height, where that lets go (the way out at the top is the driver's and the top ring's push). A car that
--         leaves the box sideways while still climbing is braked to COLUMN.ExitRise (it never sails on up through the
--         gentle air round it). The force is at the car's centre of mass, straight up and level: it turns nothing (AChassis
--         /Arcade's air tilt keeps the car level, as on any jump). Entering sounds the boost (no new sound). Face (a
--         world Vector3, level): while the car climbs, the heading AChassis/Arcade's air tilt holds (its own `tilt.yaw`,
--         read through DriveController.sim()) is turned toward it at COLUMN.Turn rad/s, so the car leaves the top nose
--         first along the glide whichever way it drove in (nothing happens where that state is not there).
--   HOOP attributes (a RaceHoop zone; none = the config's numbers, as every race hoop): Add (studs/s), Time (s), Cap (the
--         push stops at this speed along it, if lower than the car's own cap), Dir (a world Vector3: the push's way,
--         whatever the car's travel: the updrafts' top ring pushes out along the glide; such a push also takes out the
--         car's level speed ACROSS it by the time it ends, so the car leaves along it and nowhere else), Flat (true: along
--         the car's LEVEL travel: a gliding car is not pushed down its own sink).
--   V5 2026-11-28 (design reports/V5_design.md B15; job D): THE BOUNCER. Two more zone attributes, carried only by the
--   bouncy castle's zone (81_skydive_launch.lua: Map.MXLand.Skydive2.Bounce.BounceZone); a zone with neither runs exactly as
--   before (tools/g2_check.luau: the same force frame for frame):
--   KICK (Kick = true, KickGap): the crossing is seen AHEAD: in the frame before the car's nose (the chassis's centre + half
--         the car's length along the arrow) would pass the zone's middle plane (nose + v dt >= -KickGap), moving along the
--         arrow within MaxAngle at MinSpeed or more, the chassis inside the box's X / Y half sizes. Then the velocity
--         arrow x LaunchV + up x LaunchU (sideways 0) is set AT ONCE on every assembly of the car (the chassis's and each
--         wheel's: a chassis set alone would yank the suspension); AChassis/Arcade's own state (DriveController.sim().arcade)
--         is told it is the car's own change (lastVel = the same, blockUntil = now + KICK_BLOCK): no impact, no crash sound,
--         no wreck; the pushes under way cleared; the zone's cooldown; Controllers/BouncerController.kicked(zone) squashes the
--         castle on this client at once. Sounds (Shared/SkySfx): whooshUp at the car.
--   SOFT LANDING (SoftLand studs/s, SoftAcc studs/s^2): from a kick (or a launch from a zone carrying it) until the tyres touch
--         (or SOFT_MAX s): while falling, one ray down a frame (length = what the brake needs + 20); when the height left is
--         need = (vy^2 - SoftLand^2) / (2 (a - g)) + |vy| dt + 1 (a = min(SoftAcc, LAUNCH_FRAME_DV / dt)), the car is pushed
--         up by a (its weight held) until it sinks at SoftLand, then held at that to the touch. No frame changes its velocity
--         by more than LAUNCH_FRAME_DV (Arcade's ImpactMin is 22): no impact; it touches at SoftLand (WreckSpeed 60): no wreck.
--         Sounds: airBrake as the brake starts, bounceLand at the touch.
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
-- V5 2026-11-28: the bouncer's sounds (a missing module = no sound, never an error)
local okSfx, SkySfxMod = pcall(function()
	return require(Shared:WaitForChild("SkySfx", 5) :: any)
end)
local SkySfx: any = if okSfx and type(SkySfxMod) == "table" then SkySfxMod else { play = function() end }

local RaceFeatureController = {}

local Y = Vector3.yAxis
local H, B, F = FeatureConfig.Hoop, FeatureConfig.Boost, FeatureConfig.Float
local E = FeatureConfig.Effects

type Kick = { dir: Vector3, accel: number, untilT: number, cap: number, kill: boolean? }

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
-- V5 2026-11-28 (B15): the bouncer's KICK and SOFT LANDING. KICK_BLOCK = s Arcade's wreck rule is held off after a kick (its
-- own BlockGrace); SOFT_MAX = s a soft landing waits at most for the touch; SOFT_MARGIN = studs of the brake's spare height;
-- SOFT_TOUCH = studs over the ground that count as the tyres touching (the car's centre height measured at the kick)
local KICK_BLOCK = 0.6
local SOFT_MAX = 12
local SOFT_MARGIN = 1
local SOFT_TOUCH = 0.6
type Soft = { untilT: number, land: number, acc: number, centreUp: number, braking: boolean, landed: boolean }
local soft: Soft? = nil
local softParamsObj: RaycastParams? = nil -- (made at the first kick: nothing new at load)
local function softParams(model: Model): RaycastParams
	local p = softParamsObj
	if not p then
		p = RaycastParams.new()
		p.FilterType = Enum.RaycastFilterType.Exclude
		p.IgnoreWater = false
		p.RespectCanCollide = true
		softParamsObj = p
	end
	local rp = p :: RaycastParams
	rp.FilterDescendantsInstances = { model }
	return rp
end
local carHalf = 8.1 -- half the car's length (measured at attach)
local bouncerMod: any = nil
local startSoft: (BasePart, Model, BasePart, number) -> ()
local tryKick: (BasePart, Model, BasePart, Vector3, Vector3, number, number) -> boolean
local softStep: (Model, BasePart, Vector3, Vector3, number, number, number) -> Vector3
-- ACTIVITIES 2 2026-11-23 (contract G2b): the COLUMN's own constants (the zone's attributes carry its numbers; tools/
-- g2_kinds.py COLK mirrors these) and its state: the column the car is in, the brake after leaving one sideways
local COLUMN = {
	KickTime = 0.12, -- s after entering in which Kick replaces Lift
	Settle = 8, -- 1/s: the last stretch to the rest height closes at this rate
	Tau = 0.1, -- s: how fast the climb follows its speed
	Grip = 4, -- 1/s: how hard the pull to the middle damps the car's level speed
	HMax = 420, -- studs/s^2: the most of that pull (a car crossing flat out is caught inside the box: 200 studs/s in 48)
	KillMax = 200, -- studs/s^2: the most a Dir push takes out of the speed across it
	Turn = 2, -- rad/s: how fast the heading turns to a column's Face
	FadeAt = 8, -- studs under the rest height where the pull starts to let go ...
	FadeEnd = 4, -- ... and where it has (the top ring hangs here)
	ExitRise = 8, -- studs/s: a car leaving the box sideways is braked to this climb ...
	ExitTime = 1, -- ... for at most this long
	Whoosh = 1.5, -- s between two entry sounds
	Defaults = { Lift = 250, Kick = 420, Brake = 300, Ease = 20, Top = 3, Pull = 2 },
}
local column: { part: BasePart, t0: number, brake: number }? = nil
local columnExit: { untilT: number, brake: number }? = nil
local columnSoundAt = -math.huge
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
	columnHits = 0, -- (G2b) columns entered
	inColumn = false, -- (G2b) a column's throw under way this frame
}

-- (G2b) the climb a column holds `rem` studs under its rest height: MaxRise, eased over the last `ease` studs to 0 at it
-- (a square-root curve = a steady braking, then a straight line at Settle so it arrives without a jolt); above it, down
local function columnSpeed(rem: number, maxRise: number, ease: number): number
	local S = COLUMN.Settle
	if rem < 0 then
		return math.max(rem * S, -0.35 * maxRise)
	end
	local disc = ease * ease - (maxRise / S) ^ 2
	local dec = if disc > 0 then S * S * (ease - math.sqrt(disc)) else maxRise * S
	if rem <= dec / (S * S) then
		return rem * S
	end
	return math.min(maxRise, math.sqrt(2 * dec * rem - dec * dec / (S * S)))
end
RaceFeatureController._columnSpeed = columnSpeed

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
	soft = nil -- V5 2026-11-28
	column, columnExit = nil, nil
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
	-- V5 2026-11-28: half the car's length (the kick's nose); the model's own frame (cars face -Z)
	local okE, ext = pcall(function()
		return model:GetExtentsSize()
	end)
	carHalf = if okE and typeof(ext) == "Vector3" and ext.Z > 2 and ext.Z < 60 then ext.Z / 2 else 8.1
	local ch = model.PrimaryPart
	if ch then
		buildTrail(ch)
	end
	return true
end

local function kick(dir: Vector3, add: number, time: number, cap: number, kill: boolean?)
	if dir.Magnitude < 1e-3 then
		return
	end
	table.insert(kicks, { dir = dir.Unit, accel = add / time, untilT = os.clock() + time, cap = cap, kill = kill })
end

---------------------------------------------------------------------------------------------------------------------
-- V5 2026-11-28 (B15): THE BOUNCER'S KICK AND SOFT LANDING
---------------------------------------------------------------------------------------------------------------------
local function bouncer(): any
	if bouncerMod == nil then
		local m = script.Parent and script.Parent:FindFirstChild("BouncerController")
		local ok, mod = pcall(function(): any
			return if m then require(m :: any) else nil
		end)
		bouncerMod = if ok and type(mod) == "table" then mod else false
	end
	return bouncerMod or nil
end

local function arcadeState(): any
	local dc = driveController
	if dc and dc.sim then
		local ok, v = pcall(dc.sim)
		local a = ok and type(v) == "table" and v.arcade
		if type(a) == "table" then
			return a
		end
	end
	return nil
end

-- the soft landing from a zone carrying SoftLand (the car's centre height over the ground measured now: it is on the deck)
function startSoft(part: BasePart, model: Model, ch: BasePart, now: number)
	local land = part:GetAttribute("SoftLand")
	if type(land) ~= "number" then
		return
	end
	local accA = part:GetAttribute("SoftAcc")
	local hit = workspace:Raycast(ch.Position, Vector3.new(0, -12, 0), softParams(model))
	local centreUp = if hit then math.clamp(ch.Position.Y - hit.Position.Y, 0.5, 6) else 1.4
	soft = { untilT = now + SOFT_MAX, land = math.max(1, land), acc = if type(accA) == "number" then accA else 1260, centreUp = centreUp, braking = false, landed = false }
end

-- THE KICK: true when it fired
function tryKick(part: BasePart, model: Model, ch: BasePart, pos: Vector3, vel: Vector3, dt: number, now: number): boolean
	local cf = part.CFrame
	local V, U = part:GetAttribute("LaunchV"), part:GetAttribute("LaunchU")
	if type(V) ~= "number" or type(U) ~= "number" then
		return false
	end
	local lp = cf:PointToObjectSpace(pos)
	local h = part.Size / 2
	if math.abs(lp.X) > h.X or math.abs(lp.Y) > h.Y then
		return false
	end
	local arrow = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	arrow = if arrow.Magnitude > 1e-3 then arrow.Unit else cf.LookVector
	local along = vel:Dot(arrow)
	local flat = Vector3.new(vel.X, 0, vel.Z).Magnitude
	local maxA, minS, gapA = part:GetAttribute("MaxAngle"), part:GetAttribute("MinSpeed"), part:GetAttribute("KickGap")
	local cosA = math.cos(math.rad(if type(maxA) == "number" then maxA else 55))
	if along < (if type(minS) == "number" then minS else 30) or along < flat * cosA then
		return false
	end
	-- the nose's place past the plane along the arrow (the arrow is local -Z: past = -lp.Z), and where it would be next frame
	local gap = if type(gapA) == "number" then gapA else 0.3
	local nose = -lp.Z + carHalf
	if nose > h.Z + carHalf or nose + along * dt < -gap then
		return false -- (already through, or not yet within a frame of it)
	end
	local target = arrow * V + Y * U
	-- every assembly of the car at once (the chassis's and each wheel's)
	local seen: { [BasePart]: boolean } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and not d.Anchored then
			local root = d.AssemblyRootPart
			if root and not seen[root] then
				seen[root] = true
				pcall(function()
					root.AssemblyLinearVelocity = target
				end)
			end
		end
	end
	pcall(function()
		ch.AssemblyAngularVelocity = Vector3.zero
	end)
	local a = arcadeState()
	if a then
		a.lastVel = target -- (Arcade: the car's own change, not an impact)
		a.blockUntil = now + KICK_BLOCK
	end
	table.clear(kicks)
	launch = nil
	local again = part:GetAttribute("Again")
	launches[part] = now + (if type(again) == "number" then again else LAUNCH_COOLDOWN)
	startSoft(part, model, ch, now)
	RaceFeatureController.debug.launchHits += 1
	RaceFeatureController.debug.kickHits = (RaceFeatureController.debug.kickHits or 0) + 1
	SkySfx.play("whooshUp", ch)
	local b = bouncer()
	if b and b.kicked then
		pcall(b.kicked, part)
	end
	return true
end

-- THE SOFT LANDING's acceleration this frame (its weight held while braking); ends at the touch or after SOFT_MAX s
function softStep(model: Model, ch: BasePart, pos: Vector3, vel: Vector3, dt: number, now: number, g: number): Vector3
	local s = soft :: Soft
	if now >= s.untilT then
		soft = nil
		return Vector3.zero
	end
	local vy = vel.Y
	if vy >= 0 and not s.braking then
		return Vector3.zero -- (still climbing / at the apex)
	end
	local a = math.min(s.acc, LAUNCH_FRAME_DV / math.max(dt, 1e-3))
	local need = (vy * vy - s.land * s.land) / (2 * math.max(1e-3, a - g)) + math.abs(vy) * dt + SOFT_MARGIN
	local hit = workspace:Raycast(pos, Vector3.new(0, -(need + 20 + s.centreUp), 0), softParams(model))
	local left = if hit then (pos.Y - hit.Position.Y) - s.centreUp else math.huge
	if s.braking and vy > -1 then
		-- the tyres are on the ground (it stopped the fall): the soft landing is over
		soft = nil
		if not s.landed then
			SkySfx.play("bounceLand", ch)
		end
		return Vector3.zero
	end
	if s.braking and left <= SOFT_TOUCH and not s.landed then
		-- the touch: its sound now; the weight still held until the ground has the car (no last unbraked frame)
		s.landed = true
		s.untilT = math.min(s.untilT, now + 0.5)
		SkySfx.play("bounceLand", ch)
	end
	if not s.braking then
		if left > need then
			return Vector3.zero
		end
		s.braking = true
		SkySfx.play("airBrake", ch)
	end
	-- the push up that brings the fall to SoftLand this frame, at most a (the car's weight held: + g)
	local up = g
	if vy < -s.land then
		up = math.min(a, g + (-s.land - vy) / math.max(dt, 1e-3))
	end
	return Y * up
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
		soft = nil -- V5 2026-11-28
		column, columnExit = nil, nil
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
					-- (ACTIVITIES 2 2026-11-23, contract G2b: a zone's own Add / Time / Cap / Dir / Flat; none = the config's)
					local dir = if vel.Magnitude > 10 then vel.Unit else through
					local aAdd, aTime, aCap = part:GetAttribute("Add"), part:GetAttribute("Time"), part:GetAttribute("Cap")
					local aDir = part:GetAttribute("Dir")
					local own = false
					if typeof(aDir) == "Vector3" and aDir.Magnitude > 1e-3 then
						dir = aDir.Unit
						own = true
					elseif part:GetAttribute("Flat") == true then
						local hv, ht = Vector3.new(vel.X, 0, vel.Z), Vector3.new(through.X, 0, through.Z)
						dir = if hv.Magnitude > 10 then hv.Unit elseif ht.Magnitude > 1e-3 then ht.Unit else dir
					end
					local cap = FeatureConfig.cap(topSpeed, H.CapBonus)
					if type(aCap) == "number" then
						cap = math.min(cap, aCap)
					end
					kick(dir, if type(aAdd) == "number" then aAdd else H.Add, if type(aTime) == "number" then math.clamp(aTime, 0.05, 3) else H.Time, cap,
						if own then true else nil)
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

	-- V5 2026-11-28 (B15): THE KICK, seen ahead (a zone with Kick = true only)
	if prev and not launch and (pos - prev).Magnitude < 60 then
		for part, cd in launches do
			if now < cd or not part.Parent or part:GetAttribute("Kick") ~= true then
				continue
			end
			if (part.Position - pos).Magnitude > 160 then
				continue
			end
			if tryKick(part, model, ch, pos, vel, dt, now) then
				break
			end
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
			if part:GetAttribute("Kick") == true then
				continue -- V5 2026-11-28 (the KICK's own rule above)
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
						startSoft(part, model, ch, now) -- V5 2026-11-28 (only a zone carrying SoftLand)
						RaceFeatureController.debug.launchHits += 1
						trigger("Boost", part.Parent)
						break
					end
				end
			end
		end
	end

	-- FLOAT zones: inside a box (G2b: one with MaxRise is a COLUMN: its own rule below, not this air)
	local inside, lift = false, 0
	local colPart: BasePart? = nil
	for part in floats do
		if part.Parent then
			local lp = part.CFrame:PointToObjectSpace(pos)
			local h = part.Size / 2
			if math.abs(lp.X) <= h.X and math.abs(lp.Y) <= h.Y and math.abs(lp.Z) <= h.Z then
				if type(part:GetAttribute("MaxRise")) == "number" then
					colPart = part
				else
					inside = true
					local l = part:GetAttribute("Lift")
					lift = math.max(lift, if type(l) == "number" then l else 0)
				end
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
		else
			if vel:Dot(kk.dir) < kk.cap then
				acc += kk.dir * kk.accel
			end
			if kk.kill then
				-- (G2b) a push with its own way (Dir): the level speed across it is gone by the time the push ends
				local flatDir = Vector3.new(kk.dir.X, 0, kk.dir.Z)
				if flatDir.Magnitude > 1e-3 then
					flatDir = flatDir.Unit
					local hv = Vector3.new(vel.X, 0, vel.Z)
					local across = (hv - flatDir * hv:Dot(flatDir)) / math.max(kk.untilT - now, dt, 1 / 240)
					if across.Magnitude > COLUMN.KillMax then
						across = across.Unit * COLUMN.KillMax
					end
					acc -= across
				end
			end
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
	-- V5 2026-11-28 (B15): THE SOFT LANDING (after a kick): the fall braked to SoftLand
	if soft then
		acc += softStep(model, ch, pos, vel, dt, now, g)
	end
	-- the COLUMN (ACTIVITIES 2 2026-11-23, contract G2b): the climb driven to its speed for the height left, the car drawn
	-- to the middle line; everything vertical above is replaced (the car's weight held, no other lift), the level pushes stay
	local d = RaceFeatureController.debug
	if colPart then
		local zone: BasePart = colPart
		local cf = zone.CFrame
		local lp = cf:PointToObjectSpace(pos)
		local function num(name: string): number
			local v = zone:GetAttribute(name)
			return if type(v) == "number" then v else (COLUMN.Defaults :: any)[name]
		end
		local col = column
		if not col or col.part ~= zone then
			col = { part = zone, t0 = now, brake = num("Brake") }
			column = col
			columnExit = nil
			d.columnHits += 1
			if now >= columnSoundAt then
				columnSoundAt = now + COLUMN.Whoosh
				trigger("Boost", zone.Parent)
			end
		end
		local maxRise = zone:GetAttribute("MaxRise") :: number
		local ease = math.max(num("Ease"), 1)
		local rem = (zone.Size.Y / 2 - num("Top")) - lp.Y
		local vT = columnSpeed(rem, maxRise, ease)
		-- (the speed's own change as the car climbs, fed forward, so the climb follows the curve instead of trailing it)
		local ff = (columnSpeed(rem + 0.1, maxRise, ease) - columnSpeed(rem - 0.1, maxRise, ease)) / 0.2 * -vel.Y
		local up = math.clamp(ff + (vT - vel.Y) / COLUMN.Tau, -col.brake, if now - col.t0 < COLUMN.KickTime then num("Kick") else num("Lift"))
		local s = math.clamp((rem - COLUMN.FadeEnd) / (COLUMN.FadeAt - COLUMN.FadeEnd), 0, 1)
		local off = cf:VectorToWorldSpace(Vector3.new(lp.X, 0, lp.Z))
		local level = (Vector3.new(off.X, 0, off.Z) * -num("Pull") - Vector3.new(vel.X, 0, vel.Z)) * (COLUMN.Grip * s)
		if level.Magnitude > COLUMN.HMax then
			level = level.Unit * COLUMN.HMax
		end
		-- the heading Arcade's air tilt holds, turned toward the column's Face while the car climbs
		local face = zone:GetAttribute("Face")
		if typeof(face) == "Vector3" and s > 0 and driveController and driveController.sim then
			local okS, view = pcall(driveController.sim)
			local arc = okS and type(view) == "table" and view.arcade
			local tilt = type(arc) == "table" and arc.tilt
			if type(tilt) == "table" and type(tilt.yaw) == "number" and (math.abs(face.X) + math.abs(face.Z)) > 1e-3 then
				local err = (math.atan2(-face.X, -face.Z) - tilt.yaw + math.pi) % (2 * math.pi) - math.pi
				tilt.yaw += math.clamp(err, -COLUMN.Turn * dt, COLUMN.Turn * dt)
			end
		end
		local want = level + Y * up
		local most = LAUNCH_FRAME_DV / math.max(dt, 1e-3)
		if want.Magnitude > most then
			want = want.Unit * most
		end
		acc = Vector3.new(acc.X + want.X, want.Y + g, acc.Z + want.Z)
	else
		local col = column
		if col then
			column = nil
			if vel.Y > COLUMN.ExitRise then
				columnExit = { untilT = now + COLUMN.ExitTime, brake = col.brake }
			end
		end
		local ex = columnExit
		if ex then
			if now >= ex.untilT or vel.Y <= COLUMN.ExitRise then
				columnExit = nil
			else
				acc = Vector3.new(acc.X, g - ex.brake, acc.Z)
			end
		end
	end
	setForce(acc * M)
	lastPos = pos
	d.kicks, d.float, d.force, d.launching, d.inColumn = #kicks, floatK, acc * M, launch ~= nil, column ~= nil
	d.softLanding = soft ~= nil -- V5 2026-11-28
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
