--!strict
--[[
	BankClerkController: the bank lobby's sleeping clerk on this client (2026-11-21, user: "in the bank lobby have a person
	at the desk sleeping"; later that day, after playing: "also the sleeping guy in the bank add a little breathing
	animation, a bubble coming out of his mouth and z z z 's over his head too", and "dont make the sound too far but make
	the sfx "15933851743" loop when the guy is sleeping"). Who, how and where are all Shared/BankClerk's (its header says
	why the clerk sleeps slumped back in the chair and not with the head on the desk; BankClerk.Sleep holds every number of
	the breathing, the bubble, the Zs and the snore, and the pure functions that place them).

	  * Built here, for this client only (nothing replicated, nothing in the place): once the camera is within
	    BankClerk.Near studs of the frame of a place that has a clerk (v8a, 2026-11-21: a BankHeist.Places row with
	    `clerk = true`; the nearest one, BankHeist.nearest; today the Downtown bank alone, Bank.Heist.Origin: a Persistent
	    part, so every client has it), checked every BankClerk.Every s; removed again beyond BankClerk.Far of THAT place
	    (his `home`), or when its frame part is gone. ONE clerk at a time: while he is built or being built no other place
	    is looked at. One build at a time, in its own thread (an avatar build yields); a build that finishes after the
	    camera has gone beyond Far is thrown away; one that fails is tried again after BankClerk.Retry s.
	  * The person: a dressed R15 built the game's one way (Shared/AdminAbuse/CineRig: Rig.fromLook with IntroCast's
	    Robloxian 2.0 body and Roblox's own free items, Rig.new: scripts, sounds, the Animator and Animate gone, physics
	    joints made Motor6Ds), every body part the skin colour where no clothing covers it (PedController's rule of
	    2026-11-21: torso, arms and legs = the skin colour), scaled x BankClerk.Scale, posed by forward kinematics from
	    BankClerk.Pose (BankClerk.place), then FROZEN: every part anchored where the pose puts it and every joint removed
	    (the Motor6Ds, the hair's weld, Roblox's NoCollisionConstraints), CanCollide / CanTouch / CanQuery off, Massless,
	    no shadows, all in MissionService's collision group HeistNpcBody (collides with nothing: a Humanoid keeps its torso
	    parts CanCollide whatever is set). The Humanoid stays only for the classic clothes: no name, no health bar, no state
	    machine, no automatic scaling. The face (FaceControls) is set once: BankClerk.Face.
	    WHO (v8c, 2026-11-21): the look is the place's own, BankClerk.lookOf(place) (its row's `clerkLook`, a key of
	    BankClerk.Looks; none = BankClerk.Look, Downtown's clerk as before). Only the look differs from bank to bank.
	  * The chair: BankClerk.Chair, built with it, anchored, colliding / touching / queried by nothing.
	  * ASLEEP (BankClerk.Sleep), only from close: once the camera is within Sleep.Near studs of his head (the same
	    BankClerk.Every s check; off again beyond Sleep.Far) a RenderStep "RoadsterBankClerk" is bound at Last - 2 (after
	    every camera writer: the last of them bind at Camera + 25, FreeCam and QuestReveal; the same slot as the game's
	    other per-client world drawers, PedController, TrafficController, TrainController), and the snore plays. Each
	    frame is a function of the clock (BankClerkController.animate):
	      - THE CLOCK: breaths = (os.clock() - t0) / one breath + the sound's offset (BankClerk.breaths); t0 is set when
	        the sound starts, and while the Sound is loaded and playing the gap between the drawn breath and the sound's
	        TimePosition is closed with a time constant (Sound.Follow), never faster than 1.5 x or slower than 0.5 x the
	        breath's own pace, so the chest keeps time with the three snores of each play (one breath = 1.889 s) without
	        ever jumping; not loaded / not playing / no Sound = the clock alone.
	      - BREATHING: at build a second pose is solved once (BankClerk.breathPose: the chest lifted and pitched off the
	        backrest at the Waist, the Neck carrying the head, the shoulders / elbows / wrists solved so the hands stay on
	        the lap); the 9 parts it moves (chest, head, hair, both arms) are lerped between their frozen and breathed-in
	        CFrames by BankClerk.breath. The pelvis, legs and chair are never written.
	      - THE BUBBLE at his left mouth corner: a sphere in the maths (centre = the corner + the skin's normal x radius,
	        BankClerk.bubbleRadius), DRAWN on one camera-facing board at the sphere's near point (centre + toward the camera
	        x radius): a round see-through disc with a ring and a glint, unlit, hidden by walls; the radius is a UIScale on
	        the disc (the board never changes Size).
	      - THE ZS: three "Z"s trailing up, north and a little west over his head (BankClerk.zLife / zPath), each a
	        SurfaceGui on its own unseen part, turned to face the camera here every frame (the game's rule: BillboardGuis
	        jitter), unlit, hidden by walls.
	      - THE SNORE: one Sound in his Head (3D, Linear roll-off: full within Sound.Min, silent from Sound.Max, in the
	        SFX SoundGroup), looped, played from the start when this begins and stopped when it ends; Sleep.Near is past
	        its reach, so starting and stopping is never heard.
	    Everything that moves goes in ONE workspace:BulkMoveTo a frame; the disc's UIScale and the Zs' transparency and
	    UIScale are written only when they change by a step (Bubble.Step, Z.Fade, Z.Scale).
	    Beyond Sleep.Far: the RenderStep is unbound (nothing per frame), the snore stopped, his parts put back to the frozen
	    pose in one BulkMoveTo, the bubble and the Zs hidden. Sleep.Enabled = false: none of it is built, the clerk as he
	    was; Sound.Enabled = false: no Sound (and the breath keeps Breath.Period).
	  * Cost once built: one distance check every BankClerk.Every s, and nothing else while the camera is beyond
	    Sleep.Near of his head. Within it, every rendered frame: one frame function (0.011 .. 0.013 ms of Lua on this PC,
	    measured in edit mode over 300 and 3 x 1,000 frames: backups/2026-11-20-garage-bank/tools/clerk_check.lua and its
	    report), ONE BulkMoveTo of 11 parts on average (13 at most: the 9 breathing parts, skipped while he lies still,
	    the bubble's board, the Zs alive) and about 5 property writes on average (the disc's UIScale while the bubble
	    changes size; each Z's transparency, its outline's, its UIScale, only when they move by a step; Enabled at a Z's
	    birth and death), and the looped Sound. 26 parts (15 body parts, the invisible root box, the hair, 5 of the chair,
	    4 of the sleep effects: the bubble's board, three Z boards), 212 instances, in Workspace.LocalBankClerk; the build
	    takes ~0.3 s once the avatar's items are cached.
	Not a quest giver: no prompt, no name or health bar over the head, on no map, never in anyone's way.
	API: BankClerkController.debug() -> { built, parts, state, animating, frames, effects, place }  (state "idle" |
	     "building" | "built" | "failed"; frames = frames drawn for the built clerk; effects = its sleep effects' part count;
	     place = the id of the place he is built or being built at, nil = none)
	     BankClerkController.make(origin, deps?, look?) -> (Model?, string?, Sleep?)  builds the frozen clerk + chair +
	     the sleep effects and the Sound UNPARENTED (yields); look = a row of BankClerk.Looks (none = BankClerk.Look);
	     deps = { BankClerk, Rig, Body } replaces the modules
	     (backups/2026-11-20-garage-bank/tools/clerk_check.lua builds it with the disk files, so the check and the game
	     run the same code); the third result is what animate() draws (nil with Sleep off).
	     BankClerkController.animate(sleep, now, cameraCFrame)  one frame at clock `now` (tests: no RenderStep, and with
	     no Sound playing the clock alone drives it: t0 = 0 until the effects start).
	     BankClerkController.tick(deps)  one distance check (tests; deps as above + BankHeist: its `nearest` and `origin`).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
-- (BulkMoveTo only; the camera and the folder's parent are read from `workspace`, so a check can give this file a fake)
local World = game:GetService("Workspace")

local BankClerkController = {}

local BODY_GROUP = "HeistNpcBody" -- MissionService's collision group that collides with nothing (NpcController's people)
local FOLDER = "LocalBankClerk"
local STEP = "RoadsterBankClerk"
local PRIORITY = Enum.RenderPriority.Last.Value - 2 -- (see the header)
local FLIP = CFrame.Angles(0, math.pi, 0) -- a board's front toward the camera, upright on the screen

type Mover = { key: string, part: BasePart, rest: CFrame, breathIn: CFrame }
type Zed = { part: BasePart, gui: SurfaceGui, label: TextLabel, line: UIStroke, scale: UIScale, on: boolean, see: number, size: number, life: number }
export type Sleep = {
	BC: any,
	movers: { Mover },
	head: Mover?, -- (the head's mover; nil if a pose moved everything but the head)
	headAt: CFrame, -- the head's CFrame now
	headRest: Vector3, -- its frozen centre (the distance check)
	attach: Vector3, -- the mouth corner in the head's frame (studs)
	out: Vector3, -- the skin's outward normal there (head frame)
	centre: Vector3, -- the bubble's sphere's centre now (tests)
	bubble: BasePart, -- the board it is drawn on
	bubbleGui: SurfaceGui,
	bubbleScale: UIScale,
	zs: { Zed },
	zFrom: Vector3, -- where the Zs start (world)
	up: Vector3, -- the bank's up, north (+d) and west (world)
	north: Vector3,
	west: Vector3,
	effects: { BasePart },
	sound: Sound?,
	period: number, -- s a breath
	shift: number, -- the breath's phase at the clock's zero
	t0: number, -- the clock's zero (os.clock time the sound started; 0 until then)
	lastNow: number?, -- the clock at the last frame (the sync's time step)
	follow: number, -- s, the time constant of keeping with the sound (0 = never)
	cycles: number, -- breaths in one play of the sound
	breath: number?, -- the breath last drawn (nil: none yet)
	radius: number?, -- the bubble's radius last written
	bubbleAt: CFrame?,
	shown: boolean,
	frames: number,
	bulkParts: { BasePart },
	bulkCFrames: { CFrame },
}

local state = "idle"
local home: any = nil -- the place (a BankHeist.Places row) he is built or being built at; nil = none
local folder: Folder? = nil
local partCount = 0
local retryAt = 0
local warned = false
local sleep: Sleep? = nil -- the built clerk's
local animating = false
local broken = false -- (a frame errored: not started again until the next build)

-- the modules, looked up only when needed (so the check can load this file on its own and pass the disk ones)
local function modules(): any
	local Shared = ReplicatedStorage:WaitForChild("Shared")
	return {
		BankClerk = require(Shared:WaitForChild("BankClerk")) :: any,
		BankHeist = require(Shared:WaitForChild("BankHeist")) :: any,
		Rig = require(Shared:WaitForChild("AdminAbuse"):WaitForChild("CineRig")) :: any,
		Body = (require(Shared:WaitForChild("IntroCast")) :: any).Config.Body,
	}
end

-- every part where the pose puts it, anchored; nothing jointed, nothing colliding, touched, queried or casting a shadow
local function freeze(model: Model, m: any, cf: { [string]: CFrame })
	for _, d in model:GetDescendants() do
		if d:IsA("JointInstance") or d:IsA("NoCollisionConstraint") or d:IsA("AnimationConstraint") or d:IsA("BallSocketConstraint") or d:IsA("WeldConstraint") then
			d:Destroy()
		end
	end
	for key, part in (m.parts :: { [string]: BasePart }) do
		local at = cf[key]
		if not at then
			part:Destroy() -- (a piece the pose doesn't reach, e.g. an accessory that never got its weld: not left floating)
			continue
		end
		part.Anchored = true
		part.CFrame = at
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = false
		part.Massless = true
		part.CollisionGroup = BODY_GROUP
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		hum.NameDisplayDistance = 0
		hum.HealthDisplayDistance = 0
		hum.PlatformStand = true
		hum.AutoRotate = false
		pcall(function()
			hum.EvaluateStateMachine = false
		end)
		pcall(function()
			hum.RequiresNeck = false
		end)
		pcall(function()
			hum.AutomaticScalingEnabled = false
		end)
	end
end

local function setFace(model: Model, face: { [string]: number })
	local head = model:FindFirstChild("Head")
	local fc = head and head:FindFirstChildOfClass("FaceControls")
	if not fc then
		return
	end
	for name, v in face do
		pcall(function()
			(fc :: any)[name] = v
		end)
	end
end

local function makeChair(parent: Instance, seat: CFrame, list: { any })
	for _, c in list do
		local p = Instance.new("Part")
		p.Name = c.name
		if c.shape then
			p.Shape = c.shape
		end
		p.Size = c.size
		p.CFrame = seat * c.at
		p.Color = c.color
		p.Material = c.material
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Parent = parent
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Asleep: the effects (built with him, hidden until the camera comes near)
---------------------------------------------------------------------------------------------------------------------

-- an unseen, untouchable part: anchored, colliding / touching / queried by nothing, no shadow, no studs
local function effectPart(name: string, parent: Instance, size: Vector3, at: CFrame): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = at
	p.Transparency = 1
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.Massless = true, false, false, false, false, true
	p.Parent = parent
	return p
end

-- a camera-facing board's SurfaceGui: unlit, hidden by walls, off until shown
local function boardGui(name: string, part: BasePart, pixelsPerStud: number, far: number): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Name = name
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pixelsPerStud
	gui.LightInfluence = 0 -- (unlit: it reads in a dim lobby)
	gui.Brightness = 1
	gui.AlwaysOnTop = false -- (walls hide it)
	gui.ClipsDescendants = false
	gui.MaxDistance = far
	gui.Adornee = part
	gui.Enabled = false
	return gui
end

local function round(frame: GuiObject)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = frame
end

-- the SFX SoundGroup the settings' volume drives, once SettingsController has made it
local function sfxGroup(name: string): SoundGroup?
	local g = SoundService:FindFirstChild(name, true)
	return if g and g:IsA("SoundGroup") then g else nil
end

-- the bubble's board, the three Z boards and the snore; the parts that breathe and both poses
local function makeSleep(whole: Model, BC: any, m: any, rest: { [string]: CFrame }, breathIn: { [string]: CFrame }, origin: CFrame): Sleep
	local S = BC.Sleep
	local Bu, Z, Sd = S.Bubble, S.Z, S.Sound
	-- the parts the breath moves: those whose two CFrames differ (the same numbers elsewhere, so the rest stay put)
	local movers: { Mover } = {}
	for key, part in (m.parts :: { [string]: BasePart }) do
		local a, b = rest[key], breathIn[key]
		if a and b and a ~= b and part.Parent then
			table.insert(movers, { key = key, part = part, rest = a, breathIn = b })
		end
	end
	table.sort(movers, function(x, y)
		return x.key < y.key
	end)
	local head: Mover? = nil
	for _, mv in movers do
		if mv.key == "Head" then
			head = mv
		end
	end
	local headPart = m.parts.Head :: BasePart
	local headRest = rest.Head
	local attach = Bu.Attach * headPart.Size
	local out = (Bu.Out :: Vector3).Unit
	local from = Z.From :: Vector3
	local zFrom = headRest.Position + origin:VectorToWorldSpace(Vector3.new(from.X, from.Y, -from.Z))

	local model = Instance.new("Model")
	model.Name = "Sleep"
	-- the bubble: a board at the sphere's near point, a round see-through disc on it (104 px across at Max)
	local centre = headRest * attach + headRest:VectorToWorldSpace(out) * Bu.Min
	local pps = Bu.Disc / (2 * Bu.Max)
	local side = Bu.Canvas / pps
	local board = effectPart("Bubble", model, Vector3.new(side, side, 0.05), CFrame.new(centre))
	local bubbleGui = boardGui("Bubble", board, pps, S.Far * 2)
	local disc = Instance.new("Frame")
	disc.Name = "Disc"
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	disc.Position = UDim2.fromScale(0.5, 0.5)
	disc.Size = UDim2.fromOffset(Bu.Disc, Bu.Disc)
	disc.BackgroundColor3 = Bu.Fill
	disc.BackgroundTransparency = Bu.FillTransparency
	disc.BorderSizePixel = 0
	round(disc)
	local ring = Instance.new("UIStroke")
	ring.Name = "Ring"
	ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ring.Color = Bu.Line
	ring.Thickness = Bu.LineThickness
	pcall(function()
		ring.BorderStrokePosition = Enum.BorderStrokePosition.Center -- (over the fill's edge: no seam between them)
	end)
	ring.Parent = disc
	local bubbleScale = Instance.new("UIScale")
	bubbleScale.Name = "Size"
	bubbleScale.Scale = Bu.Min / Bu.Max
	bubbleScale.Parent = disc
	local glint = Instance.new("Frame")
	glint.Name = "Glint"
	glint.AnchorPoint = Vector2.new(0.5, 0.5)
	glint.Position = UDim2.fromScale(Bu.Glint.At.X, Bu.Glint.At.Y)
	glint.Size = UDim2.fromOffset(Bu.Glint.Size.X, Bu.Glint.Size.Y)
	glint.Rotation = Bu.Glint.Turn
	glint.BackgroundColor3 = Bu.Glint.Color
	glint.BackgroundTransparency = Bu.Glint.Transparency
	glint.BorderSizePixel = 0
	round(glint)
	glint.Parent = disc
	disc.Parent = bubbleGui
	bubbleGui.Parent = board
	local effects: { BasePart } = { board }
	-- the Zs
	local zs: { Zed } = {}
	for k = 1, Z.Count do
		local part = effectPart("Z" .. k, model, Vector3.new(Z.Size, Z.Size, 0.05), CFrame.new(zFrom))
		local gui = boardGui("Z", part, Z.Pixels / Z.Size, S.Far * 2)
		local label = Instance.new("TextLabel")
		label.Name = "Z"
		label.BackgroundTransparency = 1
		label.BorderSizePixel = 0
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, 0.5)
		label.Size = UDim2.fromScale(1, 1)
		label.Text = "Z"
		label.Font = Z.Font
		label.TextSize = Z.TextSize
		label.TextScaled = false
		label.TextColor3 = Z.Fill
		label.TextTransparency = 1
		label.TextStrokeTransparency = 1 -- (the outline is the UIStroke)
		local line = Instance.new("UIStroke")
		line.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		line.Color = Z.Line
		line.Thickness = Z.Stroke
		line.LineJoinMode = Enum.LineJoinMode.Round
		line.Transparency = 1
		line.Parent = label
		local scale = Instance.new("UIScale")
		scale.Scale = Z.Grow[1]
		scale.Parent = label
		label.Parent = gui
		gui.Parent = part
		table.insert(effects, part)
		table.insert(zs, { part = part, gui = gui, label = label, line = line, scale = scale, on = false, see = 1, size = Z.Grow[1], life = 0 })
	end
	model.Parent = whole
	-- the snore: one looped 3D Sound in his Head (it goes when he does), not playing until the effects start
	local snd: Sound? = nil
	if Sd and Sd.Enabled then
		local s = Instance.new("Sound")
		s.Name = "Snore"
		s.SoundId = "rbxassetid://" .. tostring(Sd.Id)
		s.Looped = true
		s.Volume = Sd.Volume
		s.RollOffMode = Enum.RollOffMode.Linear
		s.RollOffMinDistance = Sd.Min
		s.RollOffMaxDistance = Sd.Max
		s.SoundGroup = sfxGroup(Sd.Group)
		s.Parent = headPart
		snd = s
	end
	return {
		BC = BC,
		movers = movers,
		head = head,
		headAt = headRest,
		headRest = headRest.Position,
		attach = attach,
		out = out,
		centre = centre,
		bubble = board,
		bubbleGui = bubbleGui,
		bubbleScale = bubbleScale,
		zs = zs,
		zFrom = zFrom,
		up = origin.UpVector,
		north = origin:VectorToWorldSpace(Vector3.new(0, 0, -1)),
		west = origin:VectorToWorldSpace(Vector3.new(-1, 0, 0)),
		effects = effects,
		sound = snd,
		period = BC.period(),
		shift = BC.shift(),
		t0 = 0,
		lastNow = nil,
		follow = if snd and S.Breath.Sync then Sd.Follow else 0,
		cycles = if Sd then Sd.Cycles else 1,
		breath = nil,
		radius = nil,
		bubbleAt = nil,
		shown = false,
		frames = 0,
		bulkParts = {},
		bulkCFrames = {},
	}
end

-- The clerk and the chair, frozen, unparented (yields: the avatar build), and his sleep effects. nil + why if it couldn't
-- be built.
function BankClerkController.make(origin: CFrame, deps: any?, who: any?): (Model?, string?, Sleep?)
	local D = deps or modules()
	local BC = D.BankClerk
	local L = who or BC.Look -- (v8c: the place's own look; none given = Downtown's)
	-- every body part the skin colour (classic clothes are see-through where they have no cloth)
	local look = { head = L.head, hair = L.hair, shirt = L.shirt, pants = L.pants, skin = L.skin, suit = L.skin, legs = L.skin }
	local model = D.Rig.fromLook(look, D.Body)
	if not model then
		return nil, "no avatar", nil
	end
	if not model:FindFirstChildOfClass("Shirt") then
		-- (CineRig's fallback when the dressed build failed: a plain body, here all skin: no clerk rather than that)
		model:Destroy()
		return nil, "the dressed avatar didn't build", nil
	end
	local m: any = nil
	local rest: { [string]: CFrame } = {}
	local breathIn: { [string]: CFrame }? = nil
	local ok, err = pcall(function()
		D.Rig.new(model, nil)
		model:ScaleTo(BC.Scale)
		m = BC.measure(model)
		rest = BC.place(m, origin)
		if BC.Sleep and BC.Sleep.Enabled then
			breathIn = BC.place(m, origin, BC.breathPose()) -- (the breathed-in pose: solved once, here)
		end
		freeze(model, m, rest)
		setFace(model, BC.Face)
		model.Name = "Clerk"
	end)
	if not ok then
		model:Destroy()
		return nil, tostring(err), nil
	end
	local whole = Instance.new("Model")
	whole.Name = "BankClerk"
	model.Parent = whole
	local chair = Instance.new("Model")
	chair.Name = "Chair"
	makeChair(chair, BC.seatFrame(origin), BC.Chair)
	chair.Parent = whole
	local s: Sleep? = nil
	local posedIn = breathIn
	if posedIn then
		s = makeSleep(whole, BC, m, rest, posedIn, origin)
	end
	return whole, nil, s
end

---------------------------------------------------------------------------------------------------------------------
-- Asleep: one frame
---------------------------------------------------------------------------------------------------------------------

local function snap(value: number, by: number): number
	return math.floor(value / by + 0.5) * by
end

-- One frame of the breathing, the bubble and the Zs at clock `now` (s), the boards faced to `camCF`.
function BankClerkController.animate(s: Sleep, now: number, camCF: CFrame)
	local BC = s.BC
	local S = BC.Sleep
	local Bu, Z = S.Bubble, S.Z
	local parts, cfs = s.bulkParts, s.bulkCFrames
	local n = 0
	-- the clock, kept with the snore while it is loaded and playing: the gap closed with a time constant, never faster
	-- than 1.5 x or slower than 0.5 x the breath's own pace (so it never jumps), the same at any frame rate
	local snd = s.sound
	local last = s.lastNow
	s.lastNow = now
	if snd and s.follow > 0 and last and snd.IsLoaded and snd.IsPlaying and snd.TimeLength > 0 then
		local dt = math.clamp(now - last, 0, 0.1)
		local heard = snd.TimePosition / snd.TimeLength * s.cycles + s.shift
		local drawn = (now - s.t0) / s.period + s.shift
		local gap = (heard - drawn + 0.5) % 1 - 0.5 -- (breaths the sound is ahead, -0.5 .. 0.5)
		local want = gap * s.period * (1 - math.exp(-dt / s.follow))
		s.t0 -= math.clamp(want, -0.5 * dt, 0.5 * dt)
	end
	local breaths = (now - s.t0) / s.period + s.shift
	local ph = breaths % 1
	-- breathing: only when the breath has moved since the last frame (still while he lies breathed out)
	local b = BC.breath(ph)
	if b ~= s.breath then
		s.breath = b
		for _, mv in s.movers do
			local cf = if b <= 0 then mv.rest elseif b >= 1 then mv.breathIn else mv.rest:Lerp(mv.breathIn, b)
			n += 1
			parts[n] = mv.part
			cfs[n] = cf
			if mv == s.head then
				s.headAt = cf
			end
		end
	end
	local facing = camCF.Rotation * FLIP
	-- the bubble: the sphere touching the mouth corner, drawn on a board at its near point
	local head = s.headAt
	local r = snap(BC.bubbleRadius(ph), Bu.Step)
	local centre = head * s.attach + head:VectorToWorldSpace(s.out) * r
	s.centre = centre
	local toCam = camCF.Position - centre
	local near = centre + (if toCam.Magnitude > 1e-3 then toCam.Unit else -camCF.LookVector) * r
	local at = CFrame.new(near) * facing
	if at ~= s.bubbleAt then
		s.bubbleAt = at
		n += 1
		parts[n] = s.bubble
		cfs[n] = at
	end
	if r ~= s.radius then
		s.radius = r
		s.bubbleScale.Scale = r / Bu.Max
	end
	-- the Zs: trailing up, north and a little west from over his head, faced to the camera
	for k, z in s.zs do
		local u, life = BC.zLife(k, breaths)
		if u then
			local up, north, west, size, see, tilt = BC.zPath(k, u)
			n += 1
			parts[n] = z.part
			cfs[n] = CFrame.new(s.zFrom + s.up * up + s.north * north + s.west * west) * facing * CFrame.Angles(0, 0, tilt)
			see = snap(see, Z.Fade)
			size = snap(size, Z.Scale)
			if see ~= z.see then
				z.see = see
				z.label.TextTransparency = see
				z.line.Transparency = see
			end
			if size ~= z.size then
				z.size = size
				z.scale.Scale = size
			end
			z.life = life
			if not z.on then
				z.on = true
				z.gui.Enabled = true
			end
		elseif z.on then
			z.on = false
			z.gui.Enabled = false
		end
	end
	if n > 0 then
		for i = #parts, n + 1, -1 do
			parts[i] = nil
			cfs[i] = nil
		end
		World:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	s.frames += 1
end

-- the frozen pose again (one BulkMoveTo), the bubble and the Zs hidden, the snore stopped
local function restSleep(s: Sleep)
	local parts, cfs = s.bulkParts, s.bulkCFrames
	table.clear(parts)
	table.clear(cfs)
	for i, mv in s.movers do
		parts[i] = mv.part
		cfs[i] = mv.rest
	end
	if #parts > 0 then
		World:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	s.breath = 0
	if s.head then
		s.headAt = s.head.rest
	end
	s.bubbleGui.Enabled = false
	for _, z in s.zs do
		z.on = false
		z.gui.Enabled = false
	end
	s.shown = false
end

local function silence(s: Sleep?)
	local snd = s and s.sound
	if snd then
		snd:Stop()
	end
end

local function frame()
	local s = sleep
	local cam = workspace.CurrentCamera
	if not animating or not s or not cam then
		return
	end
	local ok, err = pcall(BankClerkController.animate, s, os.clock(), cam.CFrame)
	if not ok then
		broken = true
		warn("[BankClerkController] the sleep frame failed, stopped:", err)
		animating = false
		RunService:UnbindFromRenderStep(STEP)
		silence(s)
		pcall(restSleep, s)
	end
end

-- unbound and the snore stopped; `back` = and the body back at rest, the effects hidden (not needed when he is about
-- to be removed)
local function stopSleep(back: boolean)
	if animating then
		animating = false
		RunService:UnbindFromRenderStep(STEP)
	end
	local s = sleep
	silence(s)
	if back and s and s.shown then
		restSleep(s)
	end
end

local function startSleep(s: Sleep)
	if animating or broken then
		return
	end
	-- the clock's zero = the sound's start, so the breath begins breathed out (the frozen pose: no jump) and in time
	s.t0 = os.clock()
	s.lastNow = nil
	local snd = s.sound
	if snd then
		if not snd.SoundGroup then
			snd.SoundGroup = sfxGroup(s.BC.Sleep.Sound.Group)
		end
		snd:Play()
	end
	s.bubbleGui.Enabled = true
	s.shown = true
	animating = true
	RunService:BindToRenderStep(STEP, PRIORITY, frame)
end

---------------------------------------------------------------------------------------------------------------------
-- Building / removing by distance
---------------------------------------------------------------------------------------------------------------------

local function count(m: Instance): number
	local n = 0
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

local function remove()
	stopSleep(false)
	sleep = nil
	broken = false
	if folder then
		folder:Destroy()
		folder = nil
	end
	partCount = 0
	if state == "built" then
		state = "idle"
		home = nil
	end
end

-- (BankHeist.nearest's filter) a place whose lobby has the clerk
local function hasClerk(place: any): boolean
	return place.clerk == true
end

local function checkDistance(D: any)
	local BC, BH = D.BankClerk, D.BankHeist
	local cam = workspace.CurrentCamera
	if not cam then
		remove()
		return
	end
	local camPos = cam.CFrame.Position
	if state == "building" then
		return -- (one at a time: the build looks at the camera itself when it is done)
	end
	if state == "built" then
		local at = if home then BH.origin(home) :: CFrame? else nil
		if not at or (camPos - at.Position).Magnitude > BC.Far then
			remove() -- (his bank gone, or the camera beyond Far of it: nothing left behind)
			return
		end
		-- asleep: drawn every frame (and the snore playing) only while the camera is near his head
		local s = sleep
		if s then
			local d = (camPos - s.headRest).Magnitude
			if not animating and d < BC.Sleep.Near and BC.Sleep.Enabled then
				startSleep(s)
			elseif animating and (d > BC.Sleep.Far or not BC.Sleep.Enabled) then
				stopSleep(true)
			end
		end
		return
	end
	-- no clerk yet: the nearest place that has one, once the camera is within Near of its frame
	local place, origin = BH.nearest(camPos, BC.Near, hasClerk)
	if not place or not origin then
		return
	end
	if state == "failed" and os.clock() < retryAt then
		return
	end
	state = "building"
	home = place
	task.spawn(function()
		-- (v8c) who sits here: the place's own look (BankClerk.lookOf: its row's `clerkLook`; Downtown's = BankClerk.Look)
		local who = if type(BC.lookOf) == "function" then BC.lookOf(place) else nil
		local okM, model, why, built = pcall(BankClerkController.make, origin, D, who)
		if not okM or not model then
			state = "failed"
			home = nil
			retryAt = os.clock() + BC.Retry
			if not warned then
				warned = true
				warn("[BankClerkController] couldn't build the clerk:", if okM then why else model)
			end
			return
		end
		-- the camera may have left while it was being built
		local cam2 = workspace.CurrentCamera
		local o2 = BH.origin(place) :: CFrame?
		if not cam2 or not o2 or (cam2.CFrame.Position - o2.Position).Magnitude > BC.Far then
			model:Destroy()
			state = "idle"
			home = nil
			return
		end
		local f = Instance.new("Folder")
		f.Name = FOLDER
		model.Parent = f
		f.Parent = workspace
		folder = f
		partCount = count(model)
		sleep = built
		state = "built"
	end)
end

function BankClerkController.debug(): any
	local s = sleep
	return {
		built = state == "built",
		parts = partCount,
		state = state,
		animating = animating,
		frames = if s then s.frames else 0,
		effects = if s then #s.effects else 0,
		place = if home then home.id else nil,
	}
end

-- (tests) one distance check with these modules
BankClerkController.tick = checkDistance

function BankClerkController:Init() end

function BankClerkController:Start()
	local D = modules()
	if not D.BankClerk.Enabled then
		return
	end
	task.spawn(function()
		while true do
			local ok, err = pcall(checkDistance, D)
			if not ok then
				warn("[BankClerkController]", err)
			end
			task.wait(D.BankClerk.Every)
		end
	end)
end

return BankClerkController
