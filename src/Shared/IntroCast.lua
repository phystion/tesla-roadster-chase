--!strict
-- IntroCast: the premiere's people (Shared/Cinematic) as dressed R15 avatars, built the Admin Abuse film's way (user, 2026-11-05: "change intro
-- animation so its r16 characters like in the animation for the admin abuse animation"). A HumanoidDescription each: Roblox's "Robloxian 2.0" body,
-- a dynamic head, classic clothes, hair; catalog items only, nothing uploaded. Joints go through Transforms (Shared/AdminAbuse/CineRig: its joints made
-- rigid Motor6Ds), faces through FaceControls.
-- The presenter is the film's chief (the same man: dark suit, white shirt, red tie, short dark hair) with the intro's microphone; the guests wear Roblox's
-- own free heads, hair, shirts and jeans in a seeded mix. Cinematic keeps its choreography and timing: its pose tables (lift, torso pitch / yaw / roll,
-- head, arms as angles or an IK target, legs) become joint angles here, and its part people stay as the fallback.
--   IntroCast.warm()                          start building and downloading: from MenuController as a first visit's profile comes (the intro arm),
--                                             long before PLAY, and Cinematic:prepare's first line (once a premiere); harmless to repeat
--   IntroCast.attach(stage) -> boolean        waits for the cast (Config.Wait from the start), then stands it in for the part people:
--                                             stage.presenter.r15, stage.crowd[i].r15, or .hidden for a place with nobody. False = the part people stay.
--   IntroCast.pose(person, rootCF, pose) -> CFrame   joint angles for this frame; returns where the root goes (stage-local, for Cinematic's BulkMoveTo)
--   IntroCast.face(person, face)              the presenter's face (Cinematic's face table: brow, slant, eyes, mouth)
--   IntroCast.guestFace(person, t, cheer, recoil)   a guest's face (smile on the cheer, mouth and eyes open on the shock, blinks)
--   IntroCast.state() -> {}                   tests: what was built, how long it took
--   IntroCast.progress() -> {}                the premiere's loading screen (UI/IntroLoading): phase "build" | "built" | "attached" | "settle" |
--                                             "final" | "done", built / total people, moment / moments drawn behind the black, queue

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContentProvider = game:GetService("ContentProvider")
local RunService = game:GetService("RunService")

local IntroCast = {}

local C = Color3.fromRGB

IntroCast.Config = {
	-- the body every one of them has (the film's cast too): real arms, hands and boots
	Body = { Torso = 27112025, LeftArm = 27112039, RightArm = 27112056, LeftLeg = 27112052, RightLeg = 27112068 },
	-- the presenter = the Admin Abuse film's chief (Shared/AdminAbuse/Config.CastLooks.chief), so he's the same man in both
	Presenter = {
		head = 85263717490387, -- "Furious George"
		shirt = 18520922678, -- "Black Suit with Red Tie"
		pants = 6276658612, -- "Suit [-]"
		hair = 9243992729, -- "Short and Sleek - Black" (Roblox, free): the film's chief's, so he's the same man (layered: the premiere draws the stage behind
		-- its black first, IntroCast.settle)
		skin = C(232, 186, 146), torso = C(28, 32, 44), legs = C(22, 24, 30),
	},
	-- the guests: Roblox's own free items (catalog: creator Roblox, price 0), so none can be taken down by someone else
	Heads = {
		10725826963, -- Man Face
		10725626210, -- Woman Face
		10723855306, -- Devon Default
		10687288296, -- Dylan
		10638267973, -- Stevie Standard
		11308945948, -- Check It
		15938951781, -- Silly Fun
	},
	Hair = {
		-- (11-06: ordinary hair only. The old list was all layered hair, which the engine fits to each head only once it is drawn, so it came in during
		-- the premiere, and some of it failed to fit at all ("Wrap-deformer fetching meshes resulted in error" in the user's runs). User: "initial
		-- animation -> the assets arent loading in like the crowd before it starts. You see them load in during the animation -> dont do that".
		-- These: Roblox's own, free, no WrapLayer, checked by building each.)
		2956239660, -- Belle Of Belfast Long Red Hair
		63690008, -- Pal Hair
		1103003368, -- Orange Beanie with Black Hair
		376526888, -- Straight Blonde Hair
		376524487, -- Blonde Spiked Hair
		376548738, -- Brown Charmer Hair
		376527350, -- Black Ponytail
		451220849, -- Lavender Updo
		3814474927, -- Cool Side Shave
		3814476174, -- Colorful Braids
		-- (11-07: "Brown Hair" 62234425 out: Roblox no longer serves its texture 81504106, "Request asset was not found" in the user's own test, so
		-- it drew untextured whatever the wait. True Blue Hair: Roblox's, free, no WrapLayer, mesh 188004660 and texture 451217406 load)
		451221329, -- True Blue Hair
	},
	Shirts = {
		398633584, -- Denim Jacket with White Hoodie
		144076358, -- Blue and Black Motorcycle Shirt
		382538059, -- Green Jersey
		398635081, -- Blue Plaid Shirt
		398634295, -- Pastel Starburst Top with Gray Jacket
		4047886060, -- Purple and Teal Top
		4047884046, -- Guitar Tee with Black Jacket
		144076436, -- Grey Striped Shirt with Denim Jacket
		382537702, -- Teal Shirt
		607785314, -- ROBLOX Jacket
		3670737444, -- Roblox Shirt - Simple Pattern
		4047884939, -- My Favorite Pizza Shirt
	},
	Pants = {
		398633812, -- Black Jeans with White Shoes
		398635338, -- Ripped Skater Pants
		398634487, -- Beautiful You Jeans
		144076760, -- Dark Green Jeans
		382538503, -- Black Jeans with Sneakers
		382537569, -- Black Jeans
	},
	-- Cinematic's own skin tones (SKIN_TONES)
	Skin = { C(255, 214, 172), C(236, 190, 150), C(208, 152, 114), C(170, 116, 82), C(128, 86, 60), C(96, 64, 46) },
	-- shirt and trouser colours under the clothes, if a clothing item doesn't load (Cinematic's SHIRTS / PANTS)
	Under = { C(52, 70, 104), C(144, 46, 54), C(60, 98, 78), C(46, 48, 56), C(118, 90, 150), C(70, 122, 152) },
	-- how many of the crowd's 30 places have someone in them (the middle of every row first, round the aisle). Measured in the opening shot, Studio
	-- at Level21: the 31 R15 people about 178,000 triangles and 141 draw calls, the part people they replace about 46,000 and 3 (a head about 2,500
	-- triangles, hair 1,000, body and clothes 2,300, 4 to 5 draws each). So a phone or tablet gets fewer, and the Low graphics setting fewer still
	-- (as its cruisers).
	Guests = { High = 30, Touch = 20, Low = 12 },
	-- s Cinematic:prepare waits at most for the cast, from the moment building started (a person counts once all it draws with has downloaded),
	-- behind the black after PLAY: the premiere doesn't start until everyone is in (user, 11-06: "dont play the initial animation at start with the
	-- r16characters until they are fully loaded"; was 3 s). Only past this does it go on without them (the part people if there's no presenter,
	-- an empty place for a guest), so a download that never comes can't hold the black for good. A first visit starts building on the title
	-- screen, so that time counts toward it.
	Wait = 20,
	-- then at most this long more for the download queue to empty (whatever the people asked for that's still coming)
	QueueWait = 4,
	-- and then, behind the black (IntroCast.settle, from Cinematic:play): the stage drawn at a few moments of the premiere, so the renderer asks for
	-- everything it shows (faces, clothes, their full-size textures) before the picture opens. Each moment stays up SettleHold s and then until the
	-- download queue has been empty SettleQuiet s (at most SettleFrame s in all); after the last, the queue empty EndQuiet s; at most SettleMax s for
	-- the lot (11-07, user: "For the initial intro animation just make sure the crowd assets are fully loaded before playing": each moment used to
	-- get a fixed 0.25 s, whatever was still coming, and the whole 6 s). MenuController's own limit (the intro's length + 12 s from PLAY) is
	-- above SettleMax + the premiere's real length.
	-- 11-07 later (user: "the timer it takes to play the intro takes so long"; the black held 5.1-6.5 s of settle with the queue at most 6-7, so
	-- nearly all of it was the fixed waits): a moment is drawn for SettleFrames rendered frames and SettleHold s, and waits on only while the
	-- queue is busy (until it has been empty SettleQuiet s, at most SettleFrame s); then the one quiet check at the end (EndQuiet), which also
	-- catches anything a moment asked for late. With nothing to fetch: about 6 x 0.15 + 0.4 = 1.3 s (was about 5).
	SettleHold = 0.15,
	SettleFrames = 3,
	SettleQuiet = 0.3,
	SettleFrame = 1.5,
	EndQuiet = 0.4,
	SettleMax = 10,
	-- the presenter's hand targets, written in Cinematic's rig units (its part presenter's torso space: shoulders at x +-1.5, y 0.5; head at y 1.6),
	-- into this body: x by its shoulder width (the right hand `rx` further right: the mic in front of his mouth, not his left cheek), y from its
	-- shoulder, z forward (tools/intro_cast_sim.lua reads where the mic ends up)
	Map = { x = 0.65, rx = 0.25, y = 1.0, z = 1.0 },
	Seed = 41,
	-- a relaxed elbow (rad); the arm holding up a phone bends more
	Elbow = 0.15,
	PhoneElbow = 0.55,
	-- THE MICROPHONE IN HIS FIST (11-06, user: "for intro the guy holding the mic turn his hand so hes holding it right"). It used to stick straight out
	-- of his fingertips, along a forearm aimed at his mouth (tools/mic_fit.lua). A fist holds it across the palm (the hand's thumb axis, -Z) with the
	-- head out of the thumb side, so it stands about square to the forearm and a wrist tilts it only so far: the forearm has to come up from below.
	-- MicTarget: Cinematic's R_MIC (rig units), his hand up at his mouth; for it the fist goes to MicAt from his mouth (UpperTorso space: x right,
	-- y up, z back; x the body's scale), and every right-hand target moves by that same amount (so the lowered ones keep their shape). MicBend: the
	-- elbow down by his side. Each frame the wrist rolls so the thumb side faces his mouth, then tilts toward it by at most MicTilt (rad).
	-- MicGrip: the hole in the fist (hand space, x the body's scale).
	MicTarget = Vector3.new(0.45, 0.75, -0.75),
	MicAt = Vector3.new(0.13, -0.72, -0.55), -- (the mic's head then about 0.4 off his lips, tools/mic_fit.lua)
	MicBend = Vector3.new(1, -1.6, 0.2),
	MicGrip = Vector3.new(-0.05, -0.12, 0),
	MicTilt = math.rad(25),
}
local Config = IntroCast.Config

-- CineRig (the film's) does the joints; without it there's no cast and the part people stay
local Rig: any = nil
do
	local AA = ReplicatedStorage:FindFirstChild("Shared") and (ReplicatedStorage :: any).Shared:FindFirstChild("AdminAbuse")
	local m = AA and AA:FindFirstChild("CineRig")
	if m then
		local ok, r = pcall(require, m)
		Rig = if ok then r else nil
	end
end

local building: any = nil -- { started, presenter, guests = {}, pending, done }
local last: any = {} -- tests: the last build's numbers
local builds = 0 -- tests: how many casts were started (one a premiere)
local live: any = { phase = "idle" } -- what the premiere's black is waiting for now (IntroCast.progress)
local current: any = nil -- the build it waits for (kept past attach, for progress)

local function lowGraphics(): boolean
	local lp = Players.LocalPlayer
	return lp ~= nil and (tonumber(lp:GetAttribute("SettingParticles")) or 1) < 0.5
end

-- a phone or tablet (touch and no keyboard, as SettingsController tells them apart)
local function touchDevice(): boolean
	local UIS = game:GetService("UserInputService")
	return UIS.TouchEnabled and not UIS.KeyboardEnabled
end

-- how many guests this device gets
function IntroCast.guestCount(): number
	local g = Config.Guests
	return if lowGraphics() then g.Low elseif touchDevice() then g.Touch else g.High
end

local function describe(look: any): HumanoidDescription
	local d = Instance.new("HumanoidDescription")
	for part, id in Config.Body do
		(d :: any)[part] = id
	end
	d.Head = look.head
	d.Shirt = look.shirt or 0
	d.Pants = look.pants or 0
	d.HairAccessory = if look.hair then tostring(look.hair) else ""
	d.HeadColor = look.skin
	d.LeftArmColor = look.skin
	d.RightArmColor = look.skin
	d.TorsoColor = look.torso
	d.LeftLegColor = look.legs
	d.RightLegColor = look.legs
	if look.height then
		d.HeightScale = look.height
		d.WidthScale = look.width
		d.DepthScale = look.width
	end
	return d
end

-- The guests' looks, the same every time: no two neighbours share a head, hair or shirt.
local function guestLooks(n: number): { any }
	local r = Random.new(Config.Seed)
	local out = {}
	local function pick(list: { any }, avoid: any): any
		local v = list[r:NextInteger(1, #list)]
		if v == avoid and #list > 1 then
			v = list[(table.find(list, v) :: number) % #list + 1]
		end
		return v
	end
	local prev: any = {}
	for i = 1, n do
		local under = Config.Under[r:NextInteger(1, #Config.Under)]
		local look = {
			head = pick(Config.Heads, prev.head),
			hair = pick(Config.Hair, prev.hair),
			shirt = pick(Config.Shirts, prev.shirt),
			pants = pick(Config.Pants, prev.pants),
			skin = Config.Skin[r:NextInteger(1, #Config.Skin)],
			torso = under,
			legs = C(32, 36, 48),
			height = 0.95 + 0.1 * r:NextNumber(),
			width = 0.9 + 0.1 * r:NextNumber(),
		}
		out[i] = look
		prev = look
	end
	return out
end

-- One person, ready to show: built, and everything it draws with downloaded (a first visit has none of it yet: shown before that, the
-- clothes, faces and hair were still blank through the premiere). PreloadAsync on the model itself gathers what it can (body, head, clothes,
-- hair: 59 items for one guest); naming the hair's PBR maps and the layered hair's cages by hand only added fetches a game script can't make
-- (they fail, slowly), and the renderer gets those by itself.
local function build(look: any): any
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(describe(look), Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then
		return nil
	end
	pcall(function()
		ContentProvider:PreloadAsync({ model })
	end)
	local okRig, rig = pcall(Rig.new, model, nil)
	if not okRig then
		model:Destroy()
		return nil
	end
	return rig
end

function IntroCast.warm()
	if building or not Rig then
		return
	end
	local n = IntroCast.guestCount()
	local b = { started = os.clock(), guests = {}, pending = n + 1, built = 0, failed = 0, total = n + 1 }
	building = b
	current = b
	live = { phase = "build" }
	builds += 1
	local function finished(rig: any)
		b.pending -= 1
		if rig then
			b.built += 1
		else
			b.failed += 1
		end
		if b.pending <= 0 then
			b.done = os.clock()
			if current == b and live.phase == "build" then
				live.phase = "built"
			end
		end
	end
	task.spawn(function()
		local rig = build(Config.Presenter)
		b.presenter = rig
		finished(rig)
	end)
	for i, look in guestLooks(n) do
		task.spawn(function()
			local rig = build(look)
			b.guests[i] = rig
			finished(rig)
		end)
	end
end

---------------------------------------------------------------------------------------------
-- Measuring a body (after scaling): where it stands, and its arms for the presenter's IK
---------------------------------------------------------------------------------------------
local function joint(rig: any, name: string): Motor6D?
	return rig.joints[name]
end

-- The root's height over the soles, down the right leg's joints (exact before anything is solved).
local function standHeight(rig: any): number
	local chain = { "Root", "RightHip", "RightKnee", "RightAnkle" }
	local cf = CFrame.identity
	for _, name in chain do
		local j = joint(rig, name)
		if not j then
			return 3.2
		end
		cf = cf * j.C0 * j.C1:Inverse()
	end
	local foot = rig.model:FindFirstChild("RightFoot") :: BasePart?
	local half = if foot then foot.Size.Y / 2 else 0.25
	return -(cf.Position.Y - half)
end

-- One arm's pivots for the IK: S (shoulder pivot, UpperTorso space), e (shoulder pivot -> elbow pivot, upper arm space), f (elbow pivot -> the
-- grip, the hand's centre, forearm space, wrist straight).
local function armOf(rig: any, side: string): any
	local sh, el, wr = joint(rig, side .. "Shoulder"), joint(rig, side .. "Elbow"), joint(rig, side .. "Wrist")
	if not (sh and el and wr) then
		return nil
	end
	return {
		S = sh.C0.Position,
		e = el.C0.Position - sh.C1.Position,
		f = (wr.C0.Position - el.C1.Position) - wr.C1.Position,
	}
end

local function prime(person: any, k: number)
	local rig = person.rig
	if math.abs(k - 1) > 1e-3 then
		pcall(function()
			rig.model:ScaleTo(k)
		end)
	end
	person.k = k
	person.stand = standHeight(rig)
	person.armL, person.armR = armOf(rig, "Left"), armOf(rig, "Right")
	local up = joint(rig, "RightShoulder")
	person.shoulderY = if up then up.C0.Position.Y else 0.69 * k
	person.root = rig.root
end

-- A part welded to one of the body's parts (CineCast.deco's way), in the body's scale.
local function deco(person: any, onName: string, name: string, size: Vector3, c0: CFrame, color: Color3, material: Enum.Material?): BasePart?
	local rig = person.rig
	local on = rig.model:FindFirstChild(onName)
	if not on or not on:IsA("BasePart") then
		return nil
	end
	local k = person.k
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size * k
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	local lc = CFrame.new(c0.Position * k) * c0.Rotation
	p.CFrame = on.CFrame * lc
	local w = Instance.new("Weld")
	w.Part0 = on
	w.Part1 = p
	w.C0 = lc
	w.Parent = p
	p.Parent = rig.model
	rig:adopt(p)
	return p
end

-- The guests' places in the order they fill on a smaller crowd: the middle of every row first (the aisle), the edges last.
local function placeOrder(count: number): { number }
	local list = {}
	for i = 1, count do
		table.insert(list, i)
	end
	table.sort(list, function(a, b)
		local ca, cb = (a - 1) % 10 + 1, (b - 1) % 10 + 1
		local da, db = math.abs(ca - 5.5), math.abs(cb - 5.5)
		if da ~= db then
			return da < db
		end
		return a < b
	end)
	return list
end

function IntroCast.attach(stage: any): boolean
	local b = building
	if not b or not stage then
		live = { phase = "attached" }
		return false
	end
	building = nil -- (a later premiere builds its own)
	local deadline = b.started + Config.Wait
	while b.pending > 0 and os.clock() < deadline do
		task.wait(0.05)
	end
	-- what's left of their downloads: the queue empty for 0.3 s (at most QueueWait more)
	live.phase = "built"
	local queueEnd = os.clock() + (Config.QueueWait or 0)
	local quiet = 0
	while quiet < 0.3 and os.clock() < queueEnd do
		quiet = if ContentProvider.RequestQueueSize == 0 then quiet + 0.05 else 0
		task.wait(0.05)
	end
	last = { waited = os.clock() - b.started, built = b.built, failed = b.failed, pending = b.pending, presenter = b.presenter ~= nil }
	live = { phase = "attached" }
	if not b.presenter then
		-- no presenter: the part people stay, everyone
		for _, g in b.guests do
			g:destroy()
		end
		return false
	end
	local folder = Instance.new("Folder")
	folder.Name = "IntroCast"
	folder.Parent = stage.model
	-- the presenter, the microphone in his right hand
	local pr = stage.presenter
	local person: any = { rig = b.presenter, presenter = true }
	prime(person, pr.k or 1.25)
	-- the mic through his fist across the palm (the hand's thumb axis), its head out of the thumb side (Config.MicTarget's note); the handle's end
	-- just shows on the little finger's side
	local mg = Config.MicGrip
	local across = CFrame.Angles(math.rad(90), 0, 0) -- a part's long Y along the hand's Z
	deco(person, "RightHand", "MicHandle", Vector3.new(0.16, 0.85, 0.16), CFrame.new(mg.X, mg.Y, -0.02) * across, C(16, 16, 18), Enum.Material.Metal)
	deco(person, "RightHand", "MicBand", Vector3.new(0.2, 0.07, 0.2), CFrame.new(mg.X, mg.Y, -0.43) * across, C(224, 49, 59), Enum.Material.Neon)
	deco(person, "RightHand", "MicHead", Vector3.new(0.32, 0.32, 0.32), CFrame.new(mg.X, mg.Y, -0.6), C(70, 74, 80), Enum.Material.Metal)
	person.mic = true
	person.grip = mg * person.k
	local headPart = person.rig.model:FindFirstChild("Head")
	local hs = if headPart and headPart:IsA("BasePart") then headPart.Size else Vector3.new(1.2, 1.2, 1.2) * person.k
	person.mouth = Vector3.new(0, -0.25 * hs.Y, -0.5 * hs.Z) -- (Head space: the front of the face, its lower quarter)
	local nk = person.rig.joints.Neck
	if nk then
		-- how far every right-hand target moves: R_MIC's fist at MicAt from his mouth (UpperTorso space, the head straight)
		person.micShift = (nk.C0 * nk.C1:Inverse()) * person.mouth + Config.MicAt * person.k - IntroCast.mapTarget(person, Config.MicTarget, 1)
	end
	local head = person.rig.model:FindFirstChild("MicHead")
	if head then
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = Enum.MeshType.Sphere
		sm.Parent = head
	end
	person.rig.model.Name = "Presenter"
	person.rig.model.Parent = folder
	pr.r15 = person
	pr.model.Parent = nil
	-- the guests, in their places
	local crowd = stage.crowd or {}
	local filled = {}
	for rank, i in placeOrder(#crowd) do
		filled[i] = rank
	end
	local used = 0
	for i, m in crowd do
		local rig = b.guests[filled[i] or 0]
		m.rig.model.Parent = nil
		if rig then
			local g: any = { rig = rig }
			prime(g, m.rig.k or 1.15)
			if m.phone then
				local grip = CFrame.new(0, -0.32, -0.12) * CFrame.Angles(-2.75, 0, 0)
				deco(g, "RightHand", "Phone", Vector3.new(0.45, 0.82, 0.09), grip, C(18, 18, 22))
				deco(g, "RightHand", "Screen", Vector3.new(0.38, 0.7, 0.02), grip * CFrame.new(0, 0, 0.05), C(196, 222, 255), Enum.Material.Neon)
				g.phone = true
			end
			rig.model.Name = "Guest"
			rig.model.Parent = folder
			m.r15 = g
			used += 1
		else
			m.hidden = true
		end
	end
	-- (built for a place there turned out to be none for)
	for rank, rig in b.guests do
		if rank > #crowd then
			rig:destroy()
		end
	end
	last.guests = used
	last.places = #crowd
	return true
end

---------------------------------------------------------------------------------------------
-- Posing: Cinematic's pose table -> joint Transforms
---------------------------------------------------------------------------------------------
local ANG = CFrame.Angles
local IDENTITY = CFrame.identity

-- Two-bone IK on this body's real pivots: the hand's centre at T (UpperTorso space), the elbow toward `bend`. Writes Shoulder and Elbow.
local function solveArm(arm: any, T: Vector3, bend: Vector3, shoulder: Motor6D, elbow: Motor6D)
	local e, f = arm.e, arm.f
	local toT = T - arm.S
	local D = toT.Magnitude
	-- the bend angle that puts the grip at distance D: |e + Rx(a) f|^2 = K + 2 (A cos a + B sin a)
	local K = e:Dot(e) + f:Dot(f) + 2 * e.X * f.X
	local A = e.Y * f.Y + e.Z * f.Z
	local B = e.Z * f.Y - e.Y * f.Z
	local R = math.sqrt(A * A + B * B)
	local c = if R > 1e-6 then math.clamp((D * D - K) / (2 * R), -0.999, 0.999) else 1
	local phi = math.atan2(B, A)
	local a = phi + math.acos(c)
	if a > math.pi then
		a -= 2 * math.pi
	end
	a = math.clamp(a, 0, 2.6)
	local fa = Vector3.new(f.X, f.Y * math.cos(a) - f.Z * math.sin(a), f.Y * math.sin(a) + f.Z * math.cos(a))
	local v = e + fa
	-- the shoulder: v along the line to T, the elbow toward the hint
	local a1 = v.Unit
	local ep = e - a1 * e:Dot(a1)
	local a2 = if ep.Magnitude > 1e-4 then ep.Unit else Vector3.new(0, 0, 1)
	local a3 = a1:Cross(a2)
	local b1 = if D > 1e-4 then toT / D else Vector3.new(0, -1, 0)
	local hp = bend - b1 * bend:Dot(b1)
	local b2 = if hp.Magnitude > 1e-4 then hp.Unit else Vector3.new(0, 0, 1)
	local b3 = b1:Cross(b2)
	local Ma = CFrame.fromMatrix(Vector3.zero, a1, a2, a3)
	local Mb = CFrame.fromMatrix(Vector3.zero, b1, b2, b3)
	shoulder.Transform = Mb * Ma:Inverse()
	elbow.Transform = ANG(a, 0, 0)
end

-- Cinematic's rig units (its part presenter's torso space) -> this body's UpperTorso space.
local function mapTarget(person: any, v: Vector3, sx: number): Vector3
	local M, k = Config.Map, person.k
	local x = v.X * M.x + (if sx > 0 then M.rx else 0)
	return Vector3.new(x * k, person.shoulderY + (v.Y - 0.5) * M.y * k, v.Z * M.z * k)
end
IntroCast.mapTarget = mapTarget

local SIDES = { { "Left", -1, "armL", "legL" }, { "Right", 1, "armR", "legR" } }

-- The presenter's right wrist (Config.MicTarget's note): roll about the forearm so the hand's thumb side (-Z, where the mic's head comes out)
-- faces his mouth, then tilt it toward the mouth by at most MicTilt. All in UpperTorso space, as the joints chain from it; twice, because turning
-- the hand about the wrist moves the fist a little.
local function aimMic(person: any)
	local j = person.rig.joints
	local sh, el, wr, nk = j.RightShoulder, j.RightElbow, j.RightWrist, j.Neck
	if not (sh and el and wr and nk and person.mouth) then
		return
	end
	local lower = sh.C0 * sh.Transform * sh.C1:Inverse() * el.C0 * el.Transform * el.C1:Inverse()
	local mouth = (nk.C0 * nk.Transform * nk.C1:Inverse()) * person.mouth
	local w = IDENTITY
	for _ = 1, 2 do
		local hand = lower * wr.C0 * w * wr.C1:Inverse()
		local straight = lower * wr.C0 * wr.C1:Inverse()
		local want = straight:VectorToObjectSpace(mouth - hand * person.grip)
		if want.Magnitude < 1e-3 then
			break
		end
		want = want.Unit
		local roll = math.atan2(-want.X, -want.Z)
		local tilt = math.clamp(math.asin(math.clamp(want.Y, -1, 1)), -Config.MicTilt, Config.MicTilt)
		w = ANG(0, roll, 0) * ANG(tilt, 0, 0)
	end
	wr.Transform = w
end
IntroCast.aimMic = aimMic

function IntroCast.pose(person: any, root: CFrame, pose: any): CFrame
	local j = person.rig.joints
	local w = j.Waist
	if w then
		w.Transform = ANG(pose.pitch or 0, pose.yaw or 0, pose.roll or 0)
	end
	local n = j.Neck
	if n then
		n.Transform = ANG(pose.headPitch or 0, pose.headYaw or 0, pose.headRoll or 0)
	end
	for _, s in SIDES do
		local side, sx = s[1], s[2]
		local a = pose[s[3]]
		local sh, el = j[side .. "Shoulder"], j[side .. "Elbow"]
		if sh and el then
			local arm = if sx < 0 then person.armL else person.armR
			if type(a) == "table" and a.hand and arm then
				local T, bend = mapTarget(person, a.hand, sx), a.bend or Vector3.new(sx * 0.3, 0, 1)
				if sx > 0 and person.micShift then
					-- the hand holding the mic: lower and further forward, the elbow down (Config.MicTarget's note)
					T += person.micShift
					bend = Config.MicBend
				end
				solveArm(arm, T, bend, sh, el)
			elseif type(a) == "table" then
				sh.Transform = ANG(a[1] or 0, (a[3] or 0) * sx, sx * (a[2] or 0.06))
				local bend = Config.Elbow + (a[4] or 0)
				if person.phone and sx > 0 then
					bend += Config.PhoneElbow
				end
				el.Transform = ANG(bend, 0, 0)
			else
				sh.Transform = ANG(0, 0, sx * 0.06)
				el.Transform = ANG(Config.Elbow, 0, 0)
			end
		end
		local hip = j[side .. "Hip"]
		if hip then
			hip.Transform = ANG(pose[s[4]] or 0, 0, 0)
		end
	end
	if person.mic then
		aimMic(person)
	end
	return root * CFrame.new(0, person.stand + (pose.lift or 0), 0)
end

-- (face values on a grid, so a FaceControls write only happens when it shows)
local function q(x: number, step: number): number
	return math.floor(math.clamp(x, 0, 1) / step + 0.5) * step
end

local function both(rig: any, name: string, v: number)
	rig:setFace("Left" .. name, v)
	rig:setFace("Right" .. name, v)
end

-- The presenter: Cinematic's face { brow (raised, 0.15 at rest, 1 aghast), slant (worry, 0.15 .. 0.95), eyes (1 open, 1.5 wide, 0.12 shut), mouth (0..1) }.
-- He smiles while he presents; it goes once he's confused.
function IntroCast.face(person: any, face: any)
	local rig = person.rig
	local brow, slant = face.brow or 0.15, face.slant or 0.15
	local eyes, mouth = face.eyes or 1, face.mouth or 0
	local happy = math.clamp(1 - (slant - 0.15) / 0.3, 0, 1)
	rig:setFace("JawDrop", q(mouth * 0.85, 0.02))
	both(rig, "LipCornerPuller", q(0.55 * happy, 0.05))
	both(rig, "CheekRaiser", q(0.3 * happy, 0.05))
	both(rig, "InnerBrowRaiser", q(0.25 * happy + math.clamp(brow, 0, 1) * 0.8, 0.05))
	both(rig, "BrowLowerer", q(math.clamp(-brow, 0, 1), 0.05))
	both(rig, "EyeUpperLidRaiser", q((eyes - 1) * 2, 0.05))
	both(rig, "EyeClosed", q((0.5 - eyes) / 0.38, 0.1))
end

-- A guest: a smile while they cheer, mouth and eyes wide at the empty platform, a blink now and then.
function IntroCast.guestFace(person: any, t: number, cheer: number, recoil: number)
	local rig = person.rig
	rig:setFace("JawDrop", q(0.3 * cheer + 0.6 * recoil, 0.05))
	both(rig, "LipCornerPuller", q(0.7 * cheer * (1 - recoil), 0.05))
	both(rig, "EyeUpperLidRaiser", q(0.7 * recoil, 0.05))
	rig:blink(t)
end

-- Before the picture opens (Cinematic:play, behind its black): the stage drawn at each of `times` for a moment (frameAt poses everything there and
-- puts the camera on it), so the renderer fetches and fits what it shows before anyone sees it; then the download queue quiet; then back to the first.
-- Only the black is longer, at most Config.SettleMax s (user 11-06: "initial animation -> the assets arent loading in like the crowd before it starts.
-- You see them load in during the animation -> dont do that").
function IntroCast.settle(frameAt: (number) -> (), times: { number })
	local from = os.clock()
	local most = Config.SettleMax or 10
	local peak, drawn = 0, 0
	live = { phase = "settle", moment = 0, moments = #times }
	-- until the download queue has been empty `seconds` in a row, or `by`
	local function quietFor(seconds: number, by: number): boolean
		local quiet = 0
		while quiet < seconds do
			if os.clock() >= by then
				return false
			end
			local q = ContentProvider.RequestQueueSize
			peak = math.max(peak, q)
			quiet = if q == 0 then quiet + 0.05 else 0
			task.wait(0.05)
		end
		return true
	end
	-- the next rendered frame (the renderer asks for what a frame shows as it draws it); a plain wait where there's none (tests)
	local function nextFrame()
		local okF = pcall(function()
			(RunService :: any).RenderStepped:Wait()
		end)
		if not okF then
			task.wait()
		end
	end
	local cut = 0 -- moments that ran out of their SettleFrame with the queue still busy (what they asked for still has the end's wait)
	local busy = 0 -- moments that waited for downloads
	for _, t in times do
		if os.clock() - from > most then
			break
		end
		pcall(frameAt, t)
		drawn += 1
		live.moment = drawn
		local shown = os.clock()
		for _ = 1, Config.SettleFrames or 3 do
			nextFrame()
		end
		local hold = shown + (Config.SettleHold or 0.15)
		while os.clock() < hold do
			task.wait()
		end
		-- only while something is downloading: on until the queue has been empty SettleQuiet s (no fixed padding when it's empty)
		local q = ContentProvider.RequestQueueSize
		peak = math.max(peak, q)
		if q > 0 then
			busy += 1
			if not quietFor(Config.SettleQuiet or 0.3, math.min(shown + (Config.SettleFrame or 1.5), from + most)) then
				cut += 1
			end
		end
	end
	live.phase = "final"
	local allIn = quietFor(Config.EndQuiet or 0.4, from + most)
	live = { phase = "done" }
	pcall(frameAt, times[1] or 0)
	last.settled = os.clock() - from
	last.busy = busy
	last.queuePeak = peak
	last.allIn = allIn
	-- one line in the log: how long the black held for the people, and whether everything they asked for had come in
	print(string.format(
		"[IntroCast] the premiere opens: %d people built (%d failed) in %.1f s; then %.1f s drawing it behind the black at %d moments (queue at most %d, %d waited for downloads%s, %s)",
		last.built or 0, last.failed or 0, last.waited or 0, last.settled, drawn, peak, busy, if cut > 0 then ", " .. cut .. " moments cut short" else "",
		if allIn then "all in" else "still downloading at the limit"
	))
end

function IntroCast.progress(): any
	local p = table.clone(live)
	local b = current
	if b then
		p.total = b.total
		p.built = b.built + b.failed
	end
	p.queue = ContentProvider.RequestQueueSize
	return p
end

function IntroCast.state(): any
	local s = table.clone(last)
	s.builds = builds
	s.building = building ~= nil
	return s
end

return IntroCast
