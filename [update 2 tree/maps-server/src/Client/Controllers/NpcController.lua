--!strict
-- NpcController (heist copy, TALK agent): the people of EMBER BAY you talk to, built on THIS client (user: "For quest
-- people make them r16 [R15], have smooth aniamtions, any billboard guis used make sure ... they look smooth when moving").
--   * Each person (Missions.Config.People, at Missions.Places.Spots[...]) is a dressed R15 from Missions.Cast: built
--     with Players:CreateHumanoidModelFromDescription (descriptions cached, a few builds in flight at once), its
--     physics joints made rigid Motor6Ds, root anchored, every part CanCollide / CanQuery / CanTouch off (MISSION's
--     invisible anchor part blocks characters), no default overhead name. Feet on the spot's floor, facing its look:
--     the standing height comes from the rig's joints at rest (forward kinematics), never from the parts as built (they
--     sit ~1 stud off the joints, so every person stood 1.35 - 1.85 studs in the floor), and each frame an animation
--     that would take a sole under the floor lifts the body just that much (`plant`: the Root joint over the Animator's).
--   * Smooth animation: Roblox's own R15 animations on an Animator (fade-ins, weights): an idle loop started at a random
--     point per person, now and then its variant, their own extras when nobody is near, a wave when you walk up, the
--     conversation's emotes (TalkController). On top, written after the Animator each frame: the head (and a little of
--     the upper body) turns to look at you with eased angles inside limits, the eyes follow the rest of the way, blinks,
--     the mouth moving while their line types out, a smile while they talk, and in a talk the whole body turns to you.
--     The head is aimed in the neck's own frame (the idle's torso sway and the waist turn worked out by forward
--     kinematics from the joints), then blended over the idle's own neck motion (Cast.Npc.LookTalk: in a talk it looks
--     right at your head, on foot or in the car, the whole talk; LookEmote while an emote plays, so a nod still shows),
--     and the eyes take exactly what the head didn't (measured from the head's final pose).
--   * LOD (Cast.Npc): built within BuildIn studs of the camera, removed past BuildOut; animated only within AnimIn and on
--     screen (ViewCull); faces only within FaceRange; phones nearer. Shadows only from the big body parts, none on phones.
--   * Above each person (studs-sized world boards, tag WorldBillboard -> BillboardController draws them smooth): the
--     name (Michroma) over a stripe in their colour, and a bobbing marker: MAP's head icon "bang" (just the "!") in
--     their colour while they have a quest you can start now (MissionController.offers: since the arcs, 2026-11-07, the
--     next quest of an arc, or THE BOSS's whenever it can start; not while that quest runs; the same set colours them on
--     the maps), "bubble" (just a speech bubble) in cyan while they are your talk mission's target. MAP's talkOffer /
--     talk are a person bust with a mark, for the map. Until MapIcons has bang / bubble, TalkPanel draws its own.
--     The "!" is seen from far (2026-11-07, the arcs: "visible from a distance"): the marker lives beside the people, not
--     in their model, over the head while they're built, else over their spot at their head's height (an invisible
--     anchor part), out to Cast.Npc.MarkFar studs (phones PhoneMarkFar), one world size (Cast.Npc.MarkStuds) on every
--     device at every distance (2026-11-07, user: "make the ! mark icons over npc heads not scale up and down for its
--     billboard gui in world": it no longer grows to keep a share of the screen). The bubble stays a near sign
--     (MarkerRange, its own 1.45 studs).
--   * The talk prompt: MISSION's custom ProximityPrompts (attribute HeistTalk, keys T / gamepad LB, set by the server)
--     drawn here 1:1 with Roblox's own prompt (PROMPT: 72 GUI px tall on every device at every distance, centred on the
--     talk anchor's centre, the person's chest; 2026-11-07, user: "see the native rohblox interact for each device and
--     make it 1:1 sizing with that but in our current style"), over the world (AlwaysOnTop: parts never cover it), as a
--     smooth camera-facing board (BillboardController's ScreenFixed): the key (keycap, or the pad's own glyph) on a round
--     tile + a speech bubble. On touch the board is a button: tapping it starts the talk like T (user: "on mobile / tablet
--     too make it so tapping on the comment makes it so you can talk to npcs and the talk button too"; BillboardController
--     puts a Tappable board's SurfaceGui in PlayerGui, the only place a world surface takes taps, so the tap is the GUI's and
--     never steers, drives or turns the camera); the TALK button in the HUD's ENTER column stays. It shows while you move or
--     drive (2026-11-07, user: "the prompt to talk to a npc should show up when moving/driving"; the car eases to a stop as
--     the talk opens: DriveController). Prompts hide (Enabled off on this client) in a chase, in the tutorial, while cuffed
--     / pulled over, as a passenger, while a talk is open, while a panel / the gamepad cursor / the radio popup / the police
--     picker is up (panels take LB; the picker / popup own the pad; TELEPORT TO ROAD has its own keys since 2026-11-07, G /
--     gamepad Y, so it no longer hides the prompt and a T or LB with a prompt up only ever talks). A "!" over
--     a person whose prompt shows stands just over the prompt's board (neither covers the other).
--   * Nobody can stand on, climb or wall-ride a person (2026-11-07, user: "i can climb npc's i should not be able to climb
--     npcs"): a Humanoid keeps its torso parts CanCollide on whatever is set, so every part of a person is in BODY_GROUP
--     (MissionService: collides with nothing), with CanCollide / CanQuery / CanTouch off as before.
--   * Nobody shows on the title screen or in the intro (coordinator, 2026-11-06: Margo stands by the premiere stage,
--     Rosa is within build range of the title-screen car): while ClientMode is "Menu" or "Intro" (the lobby showcase
--     runs in the menu) the people folder is out of the world, builds in flight are dropped and nothing new is built;
--     the folder is back the moment the world opens (ClientMode changed) and the LOD pass builds / animates as before.
-- API (TalkController): talkRequested (event: npc id), promptShown (event: npc id), built (event: npc id),
--   get(id), facePos(id), setTalking(id, on, lookAt?, faceTo?), setLook(id, pos?), mouth(id, open 0..1), emote(id, name),
--   shownNpc(), cost() (tests: per-frame ms, counts), headAim(id, target) (tests: the head's aim error, degrees).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local UserInputService = game:GetService("UserInputService")
local ContentProvider = game:GetService("ContentProvider")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ViewCull = require(Shared:WaitForChild("ViewCull"))

local NpcController = {}

local player = Players.LocalPlayer
local talkEvent = Instance.new("BindableEvent")
NpcController.talkRequested = talkEvent.Event
local shownEvent = Instance.new("BindableEvent")
NpcController.promptShown = shownEvent.Event
local builtEvent = Instance.new("BindableEvent")
NpcController.built = builtEvent.Event
NpcController.billboards = nil :: any -- BillboardController (set in Start)
NpcController.lastBuildMs = 0 -- tests: the last build's time (download included)

local PHONE = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local TAG = "WorldBillboard"
-- the marker over a head: its two states and what each draws (MAP's head icons; TalkPanel's drawings until MAP's are in)
local OFFER_MARK, TARGET_MARK = "offer", "target"
local HEAD_ICON = { [OFFER_MARK] = "bang", [TARGET_MARK] = "bubble" }
local PROMPT_ICON = "bubble" -- the talk prompt board and the touch TALK button
-- The talk prompt, 1:1 with Roblox's own ProximityPrompt (2026-11-07, user: "see the native rohblox interact for each
-- device and make it 1:1 sizing with that but in our current style"; read from the client's own CoreScripts
-- ProximityPrompt.lua): its BillboardGui is offset-sized, 72 GUI px tall on every device and at every distance (a fixed
-- screen size: same on PC, console, phone, tablet), centred on the prompt's part (UIOffset 0: SizeOffset 0, no studs
-- offset), AlwaysOnTop; a 72 x 72 input square with a 48 round tile in it (the key image 28 x 30 with its letter at 14,
-- the gamepad's glyph 24 x 24, on touch the tap icon 25 x 31 and the whole prompt a button), then the text (ActionText 19
-- / ObjectText 14) and 24 of right padding. Ours, in our style: the pill (charcoal, round ends, its darker edge), our 48
-- tile, our keycap at 30 (letter 15) / the pad's own glyph at 24, our speech bubble in the text's place (36, the text's
-- height), the same 24 padding; on touch the bubble on the tile (the whole 72 x 72 a button: no text, as ours had none).
local PROMPT = { H = 72, Input = 72, Tile = 48, Key = 30, Glyph = 24, TapIcon = 31, Icon = 36, PadRight = 24 }
local MARK_GAP = 0.25 -- studs between the talk prompt's top and a "!" lifted over it
local BODY_GROUP = "HeistNpcBody" -- MissionService's collision group that collides with nothing (the people's bodies)
local AWAY_MODES = { Menu = true, Intro = true } -- ClientModes that show nobody (the title screen, the intro)
local CYAN = Color3.fromRGB(95, 227, 255)

type Joint = { j: Motor6D, base: CFrame, wrote: CFrame? }
-- the joints from the root down to a foot (Root, Hip, Knee, Ankle), their C0 / C1^-1 kept, and the foot's half size
type Leg = { joints: { Motor6D }, c0: { CFrame }, c1i: { CFrame }, half: Vector3 }
type Person = {
	id: string,
	spot: CFrame?,
	state: string, -- "none" | "building" | "built"
	token: number,
	retryAt: number,
	camDist: number,
	model: Model?,
	root: BasePart?,
	head: BasePart?,
	fc: FaceControls?,
	parts: { BasePart },
	joints: { [string]: Joint },
	animator: Animator?,
	tracks: { [number]: AnimationTrack },
	idle: AnimationTrack?,
	idleAlt: AnimationTrack?,
	altUntil: number,
	emote: AnimationTrack?,
	emoteUntil: number,
	emoteLen: boolean, -- emoteUntil still waits for the clip's length
	stand: number,
	legs: { Leg },
	baseYaw: number,
	yaw: number,
	talkYaw: number?,
	lookAt: Vector3?,
	talking: boolean,
	lookYaw: number, -- the head's aim in the neck's frame (eased, inside the neck's limits)
	lookPitch: number,
	waistYaw: number, -- the waist's share of the turn (eased)
	lookW: number, -- how much of the head's pose is the aim (over the idle's own neck motion; eased)
	eyeYaw: number,
	eyePitch: number,
	animating: boolean,
	speed: number,
	nextAlt: number,
	nextExtra: number,
	lastWave: number,
	wasNear: boolean,
	blinkAt: number,
	blinkStart: number,
	jaw: number,
	jawTarget: number,
	jawAt: number,
	jawScale: number,
	faceWant: { [string]: number },
	faceNow: { [string]: number },
	faceSet: { [string]: number },
	nameGui: BillboardGui?,
	markGui: BillboardGui?, -- (in the people folder, not the model: it outlives a build)
	markAnchor: BasePart?, -- (where the marker stands while they aren't built: their spot, at their head's height)
	markIcon: string?,
	markPhase: number,
}

local Cast: any, Config: any, Places: any = nil, nil, nil
local N: any = nil
local missions: Instance? = nil
local people: { [string]: Person } = {}
local folder: Folder? = nil
local building = 0
local animObjs: { [number]: Animation } = {}
local descs: { [string]: HumanoidDescription } = {}
local shown: ProximityPrompt? = nil -- the talk prompt the engine shows now
local promptGui: BillboardGui? = nil
local promptKey = ""
local touch: any = nil -- { hud, button }
local away = false -- the title screen / intro: nobody shown, nothing built
local awayParent: Instance? = nil -- (where the people folder was: back there once the world opens)
local frameCost, frameCount = 0, 0 -- tests

---------------------------------------------------------------------------------------------------------------------
-- Lazy modules
---------------------------------------------------------------------------------------------------------------------
local uiFolder: Instance? = nil
local function uiChild(name: string): any
	uiFolder = uiFolder or (script.Parent.Parent :: Instance):FindFirstChild("UI")
	local m = uiFolder and uiFolder:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m :: ModuleScript)
	return if ok then mod else nil
end
local UIKit: any, TalkPanel: any, UIC: any, MapMarkers: any = nil, nil, nil, nil
local function kit(): any
	UIKit = UIKit or uiChild("UIKit")
	return UIKit
end
local function panelMod(): any
	TalkPanel = TalkPanel or uiChild("TalkPanel")
	return TalkPanel
end
local function ui(): any
	UIC = UIC or uiChild("UIController")
	return UIC
end
local MissionCtl: any = nil
local function missionMod(): any
	if not MissionCtl then
		local m = script.Parent:FindFirstChild("MissionController")
		if m and m:IsA("ModuleScript") then
			local ok, mod = pcall(require, m)
			if ok and type(mod) == "table" then
				MissionCtl = mod
			end
		end
	end
	return MissionCtl
end

local function loadPlaces()
	if Places or not missions then
		return
	end
	local m = (missions :: Instance):FindFirstChild("Places")
	if m and m:IsA("ModuleScript") then
		local ok, mod = pcall(require, m)
		if ok and type(mod) == "table" then
			Places = mod
		end
	end
end

local function spotOf(id: string): CFrame?
	local person = Config and Config.People[id]
	local spots = Places and Places.Spots
	local s = person and spots and spots[person.spot]
	local cf = s and s.cf
	return if typeof(cf) == "CFrame" then cf else nil
end

-- People who show up late in the story (Config.People[id].appears; THE BOSS only from his meeting on, user,
-- 2026-11-06: "the boss should only spawn at the very end of task"): MissionController.personShown; until it can
-- tell, they aren't here
local function shownFor(id: string): boolean
	local person = Config and Config.People[id]
	if not person or not person.appears then
		return true
	end
	local MC = missionMod()
	if MC and MC.personShown then
		local ok, on = pcall(MC.personShown, id)
		return ok and on == true
	end
	return false
end
NpcController.shownFor = shownFor -- (tests)

local function rand(r: { number }): number
	return r[1] + math.random() * (r[2] - r[1])
end

local function angleDiff(a: number, b: number): number
	return (a - b + math.pi) % (2 * math.pi) - math.pi
end

---------------------------------------------------------------------------------------------------------------------
-- Building
---------------------------------------------------------------------------------------------------------------------
local function newPerson(id: string): Person
	local look = Cast.People[id] or {}
	local p: Person = {
		id = id, spot = nil, state = "none", token = 0, retryAt = 0, camDist = math.huge,
		model = nil, root = nil, head = nil, fc = nil, parts = {}, joints = {}, animator = nil, tracks = {},
		idle = nil, idleAlt = nil, altUntil = 0, emote = nil, emoteUntil = 0, emoteLen = false,
		stand = 3, legs = {}, baseYaw = 0, yaw = 0, talkYaw = nil, lookAt = nil, talking = false,
		lookYaw = 0, lookPitch = 0, waistYaw = 0, lookW = 0, eyeYaw = 0, eyePitch = 0, animating = false, speed = 0.94 + math.random() * 0.12,
		nextAlt = 0, nextExtra = 0, lastWave = -math.huge, wasNear = false, blinkAt = 0, blinkStart = -1,
		jaw = 0, jawTarget = 0, jawAt = 0, jawScale = look.jaw or 1,
		faceWant = {}, faceNow = {}, faceSet = {}, nameGui = nil, markGui = nil, markAnchor = nil, markIcon = nil, markPhase = math.random() * 6,
	}
	people[id] = p
	return p
end

local function animation(id: number): Animation
	local a = animObjs[id]
	if not a then
		a = Instance.new("Animation")
		a.AnimationId = "rbxassetid://" .. id
		animObjs[id] = a
	end
	return a
end

local function track(p: Person, id: number?, priority: Enum.AnimationPriority, looped: boolean?): AnimationTrack?
	if not id or not p.animator then
		return nil
	end
	local t = p.tracks[id]
	if t then
		return t
	end
	local ok, tr = pcall(function()
		return (p.animator :: Animator):LoadAnimation(animation(id))
	end)
	if not ok or not tr then
		return nil
	end
	tr.Priority = priority
	if looped ~= nil then
		tr.Looped = looped
	end
	p.tracks[id] = tr
	return tr
end

local function setFaceValue(p: Person, name: string, v: number)
	local fc = p.fc
	if not fc then
		return
	end
	v = math.floor(math.clamp(v, 0, 1) * 50 + 0.5) / 50 -- (2 % steps: no writes for nothing)
	if p.faceSet[name] == v then
		return
	end
	p.faceSet[name] = v;
	(fc :: any)[name] = v
end

-- a Cast.Faces preset as FaceControls names (a name without Left / Right means both)
local SIDED = {
	LipCornerPuller = true, CheekRaiser = true, InnerBrowRaiser = true, OuterBrowRaiser = true, BrowLowerer = true,
	EyeUpperLidRaiser = true, LipCornerDown = true, UpperLipRaiser = true, LowerLipDepressor = true, LipStretcher = true,
	Dimpler = true, NoseWrinkler = true,
}
local function expand(preset: any): { [string]: number }
	local out = {}
	for name, v in preset or {} do
		if SIDED[name] then
			out["Left" .. name] = v
			out["Right" .. name] = v
		else
			out[name] = v
		end
	end
	return out
end

local function baseFace(p: Person): { [string]: number }
	return if p.talking then expand(Cast.Faces.talk) else {}
end

-- Standing on the floor. The soles' depth under the root by forward kinematics (Part1 = Part0 * C0 * Transform * C1^-1,
-- from the root down each leg), in the root's own frame (it only ever turns about Y): the rig's rest pose (every joint
-- at rest) for the standing height, or the joints as the Animator left them this frame for `plant`.
local function legChains(model: Model): { Leg }
	local byPart1: { [BasePart]: Motor6D } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") and d.Part0 and d.Part1 then
			byPart1[d.Part1 :: BasePart] = d
		end
	end
	local legs = {}
	for _, n in { "LeftFoot", "RightFoot" } do
		local foot = model:FindFirstChild(n)
		if foot and foot:IsA("BasePart") then
			local chain = {}
			local cur: BasePart? = foot
			while cur and byPart1[cur] and #chain < 8 do
				local j = byPart1[cur]
				table.insert(chain, 1, j)
				cur = j.Part0
			end
			if cur and cur.Name == "HumanoidRootPart" then
				local c0, c1i = {}, {}
				for i, j in chain do
					c0[i] = j.C0
					c1i[i] = j.C1:Inverse()
				end
				table.insert(legs, { joints = chain, c0 = c0, c1i = c1i, half = foot.Size * 0.5 })
			end
		end
	end
	return legs
end

-- how far the lowest corner of either foot's box is under the root (studs; + = below it). rest = every joint at rest;
-- else the joints' Transforms now, the Root joint's (the first of each chain) replaced by `rootT` when given
local function soleDepth(legs: { Leg }, rest: boolean, rootT: CFrame?): number
	local depth = -math.huge
	for _, leg in legs do
		local cf = CFrame.identity
		for i, j in leg.joints do
			local t = if rest then CFrame.identity elseif i == 1 and rootT then rootT else j.Transform
			cf = cf * leg.c0[i] * t * leg.c1i[i]
		end
		local h = leg.half
		local low = cf.Y - (h.X * math.abs(cf.RightVector.Y) + h.Y * math.abs(cf.UpVector.Y) + h.Z * math.abs(cf.LookVector.Y))
		depth = math.max(depth, -low)
	end
	return depth
end

-- every frame, after the Animator, before the look-at: if the pose it left would put a sole under the floor (the rest
-- pose stands exactly on it: p.stand), the body goes up just that much (a lift on the Root joint, over the Animator's
-- own value, never over our last write); never down (a hop in an emote still leaves the floor). User, 2026-11-06:
-- "make sure no npcs are in the ground" (the idles and emotes take the soles up to ~0.4 under the rest pose at x1.3:
-- the Animator scales their hip drop more than the knee bend that should keep the feet down)
local function plant(p: Person)
	local rj = p.joints.Root
	if not rj or #p.legs == 0 then
		return
	end
	local j = rj.j
	local cur = j.Transform
	local base = if rj.wrote and cur == rj.wrote then rj.base else cur
	rj.base = base
	local lift = soleDepth(p.legs, false, base) - p.stand
	local want = if lift > 0.002 then CFrame.new(0, lift, 0) * base else base
	if want ~= cur then
		j.Transform = want
	end
	rj.wrote = j.Transform -- (read back: single precision, as in layer)
end

local function unbuild(p: Person)
	p.token += 1
	if p.model then
		p.model:Destroy()
	end
	p.model, p.root, p.head, p.fc, p.animator = nil, nil, nil, nil, nil
	p.parts, p.joints, p.tracks, p.legs = {}, {}, {}, {}
	p.idle, p.idleAlt, p.emote = nil, nil, nil
	p.nameGui = nil -- (the marker isn't in the model: it stays, over their spot from the next pass)
	p.animating = false
	p.faceSet, p.faceNow = {}, {}
	p.state = "none"
end

local function place(p: Person)
	local cf = p.spot
	local root = p.root
	if not cf or not root then
		return
	end
	local look = cf.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	p.baseYaw = if flat.Magnitude > 1e-3 then math.atan2(-flat.X, -flat.Z) else 0
	if not p.talking then
		p.yaw = p.baseYaw
	end
	root.CFrame = CFrame.new(cf.Position + Vector3.new(0, p.stand, 0)) * CFrame.Angles(0, p.yaw, 0)
end

local function makeBoards(p: Person)
	local K = kit()
	local person = Config.People[p.id]
	local head = p.head
	if not K or not person or not head or not p.model then
		return
	end
	local C, F = K.C, K.F
	-- the name: one line of Michroma over a short stripe in their colour
	local g = Instance.new("BillboardGui")
	g.Name = "HeistName"
	g.Size = UDim2.fromOffset(280, 70)
	g:SetAttribute("StudsWidth", 2.9)
	g.Adornee = head
	g.StudsOffsetWorldSpace = Vector3.new(0, 1.5, 0)
	g.MaxDistance = N.NameRange
	g.LightInfluence = 0
	g.Brightness = 1
	g.ClipsDescendants = false
	local name = K.label(g, string.upper(tostring(person.name)), 34, F.display, C.silver, {
		Name = "Name", TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 46), Position = UDim2.fromOffset(0, 2),
	})
	name.TextSize = 34
	local ns = Instance.new("UIStroke")
	ns.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	ns.Color = C.charcoal
	ns.Thickness = 3
	ns.Transparency = 0.15
	ns.Parent = name
	local color = person.color or C.silver
	local stripe = K.frame(g, {
		Name = "Stripe", BackgroundTransparency = 0, BackgroundColor3 = color, Size = UDim2.fromOffset(64, 7),
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 54),
	})
	K.corner(stripe, "full")
	local ss = Instance.new("UIStroke")
	ss.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ss.Color = Color3.new(color.R * 0.5, color.G * 0.5, color.B * 0.5)
	ss.Thickness = 1.5
	pcall(function()
		(ss :: any).BorderStrokePosition = Enum.BorderStrokePosition.Center
	end)
	ss.Parent = stripe
	CollectionService:AddTag(g, TAG)
	g.Parent = p.model
	p.nameGui = g
	-- (the marker: ensureMark, beside the people, not in the model: it is seen from far, built or not)
end

-- The marker over a person (filled in by updateMarker): its anchor while they aren't built = an invisible part over their
-- spot at their head's height (NpcController.facePos's estimate); built, it stands over their head.
local MARK_LIFT = 2.025 -- studs from the head's centre to the marker's bottom edge (it was centred 2.75 over it: 1.45 tall)
local function markAnchor(p: Person): BasePart?
	local cf = p.spot
	local f = folder
	if not cf or not f then
		return nil
	end
	local look = Cast.People[p.id] or {}
	local pos = cf.Position + Vector3.new(0, 3.2 * (N.Scale or 1) * (look.height or 1), 0)
	local a = p.markAnchor
	if a and a.Parent then
		if (a.Position - pos).Magnitude > 0.01 then
			a.Position = pos
		end
		return a
	end
	local part = Instance.new("Part")
	part.Name = "Mark_" .. p.id
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(0.2, 0.2, 0.2)
	part.Position = pos
	part.Parent = f
	p.markAnchor = part
	return part
end

local function ensureMark(p: Person): BillboardGui?
	local have = p.markGui
	if have and have.Parent then
		return have
	end
	local f = folder
	if not f then
		return nil
	end
	local m = Instance.new("BillboardGui")
	m.Name = "HeistMark_" .. p.id
	m.Size = UDim2.fromOffset(100, 100)
	m:SetAttribute("StudsWidth", 1.45)
	m.SizeOffset = Vector2.new(0, 0.5) -- (its bottom edge at the anchor: grown far off, it grows upward, off the person)
	m.StudsOffsetWorldSpace = Vector3.new(0, MARK_LIFT, 0)
	m.MaxDistance = N.MarkerRange
	m.LightInfluence = 0
	m.Brightness = 1
	m.Enabled = false
	m.Adornee = markAnchor(p)
	CollectionService:AddTag(m, TAG)
	m.Parent = f
	p.markGui = m
	p.markIcon = nil
	return m
end

-- a part of a person's body: nothing stands on, climbs, wall-rides or touches it (a Humanoid forces its torso parts'
-- CanCollide on whatever is set: BODY_GROUP collides with nothing, so the torsos don't either; CanQuery off = no ray finds
-- it: not the car's Stick / wall ride / landing rays, not the camera's)
local function bodyPart(d: BasePart)
	d.CanCollide = false
	d.CanQuery = false
	d.CanTouch = false
	if d.CollisionGroup ~= BODY_GROUP then
		d.CollisionGroup = BODY_GROUP
	end
end
NpcController.bodyPart = bodyPart -- (tests)
NpcController.BODY_GROUP = BODY_GROUP

local function rigUp(p: Person, model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("BallSocketConstraint") or d:IsA("ForceField") or d:IsA("Tool") then
			d:Destroy()
		end
	end
	-- physics joints (AnimationConstraint) -> rigid Motor6Ds from their two attachments: the body follows its anchored
	-- root exactly and nothing is simulated; the Animator drives Motor6Ds as on any classic rig
	for _, d in model:GetDescendants() do
		if d:IsA("AnimationConstraint") then
			local a0, a1 = d.Attachment0, d.Attachment1
			if a0 and a1 and a0.Parent and a1.Parent and a0.Parent:IsA("BasePart") and a1.Parent:IsA("BasePart") then
				local m = Instance.new("Motor6D")
				m.Name = d.Name
				m.Part0 = a0.Parent :: BasePart
				m.Part1 = a1.Parent :: BasePart
				m.C0 = a0.CFrame
				m.C1 = a1.CFrame
				m.Parent = a1.Parent
			end
			d:Destroy()
		end
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or not root then
		error("no humanoid / root")
	end
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.NameDisplayDistance = 0
	hum.BreakJointsOnDeath = false
	hum.PlatformStand = true
	hum.AutoRotate = false
	pcall(function()
		hum.EvaluateStateMachine = false
	end)
	pcall(function()
		hum.RequiresNeck = false
	end)
	-- a player's height (Cast.Npc.Scale): joints, attachments, accessories and layered clothes scale with it
	if N.Scale and N.Scale ~= 1 then
		pcall(function()
			model:ScaleTo(N.Scale)
		end)
	end
	-- standing height: the root's centre over the soles in the rig's rest pose, from its joints (CreateHumanoidModel-
	-- FromDescription leaves these parts ~1 stud off the joints' rest pose: the root's rig attachment sits at the root's
	-- bottom, the lower torso's at the root's middle; the Motor6Ds snap the body to the joints the moment it's in the
	-- world, so the parts as built put every person 1.35 - 1.85 studs in the floor. User, 2026-11-06: "kenji is
	-- clipped into the ground make sure no npcs are in the ground")
	p.legs = legChains(model)
	if #p.legs > 0 then
		p.stand = soleDepth(p.legs, true)
	else
		local lowest = math.huge
		for _, n in { "LeftFoot", "RightFoot" } do
			local f = model:FindFirstChild(n)
			if f and f:IsA("BasePart") then
				lowest = math.min(lowest, f.Position.Y - f.Size.Y / 2)
			end
		end
		p.stand = if lowest < math.huge then root.Position.Y - lowest else 3
	end
	local parts = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = d == root
			bodyPart(d)
			d.Massless = true
			d.CastShadow = (not PHONE) and Cast.Shadow[d.Name] == true
			table.insert(parts, d)
		end
	end
	-- (a part that comes later, an accessory's handle loading late: the same)
	model.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") then
			bodyPart(d)
			d.Massless = true
		end
	end)
	p.parts = parts
	p.joints = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") and (d.Name == "Neck" or d.Name == "Waist" or d.Name == "Root") then
			p.joints[d.Name] = { j = d, base = CFrame.identity, wrote = nil }
		end
	end
	p.model = model
	p.root = root
	local head = model:FindFirstChild("Head") :: BasePart?
	p.head = head
	p.fc = if head then head:FindFirstChildOfClass("FaceControls") else nil
	p.faceSet = {}
	model.Name = "Npc_" .. p.id
	place(p)
	model.Parent = folder -- (an Animator must be in the workspace before LoadAnimation)
	local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = hum
	p.animator = animator
	local look = Cast.People[p.id] or {}
	local idle = Cast.Idles[look.idle or "default"] or Cast.Idles.default
	p.idle = track(p, idle.main, Enum.AnimationPriority.Idle, true)
	p.idleAlt = track(p, idle.alt, Enum.AnimationPriority.Movement, true)
	p.nextAlt = os.clock() + rand(N.AltEvery)
	p.nextExtra = os.clock() + rand(N.ExtraEvery)
	p.blinkAt = os.clock() + rand(N.BlinkEvery)
	makeBoards(p)
	-- textures / meshes download in the background (it shows long before anyone is close)
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync({ model })
		end)
	end)
end

local function build(p: Person, token: number)
	local desc = descs[p.id]
	if not desc then
		desc = Cast.describe(p.id)
		if desc then
			descs[p.id] = desc
		end
	end
	local t0 = os.clock()
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc :: HumanoidDescription, Enum.HumanoidRigType.R15)
	end)
	building -= 1
	if p.token ~= token or p.state ~= "building" or away then
		if away and p.token == token then
			p.state = "none" -- (the title screen / intro: built again once the world opens)
		end
		if ok and model then
			model:Destroy()
		end
		return
	end
	if not ok or not model then
		p.state = "none"
		p.retryAt = os.clock() + 20
		warn("[NpcController] couldn't build " .. p.id .. ": " .. tostring(model))
		return
	end
	pcall(Cast.dress, p.id, model) -- shade the layered pieces their row tints (THE BOSS's coat)
	local okR, err = pcall(rigUp, p, model)
	if not okR then
		model:Destroy()
		p.state = "none"
		p.retryAt = os.clock() + 20
		warn("[NpcController] couldn't rig " .. p.id .. ": " .. tostring(err))
		return
	end
	p.state = "built"
	NpcController.lastBuildMs = (os.clock() - t0) * 1000
	builtEvent:Fire(p.id)
end

local function startBuild(p: Person)
	building += 1
	p.state = "building"
	p.token += 1
	task.spawn(build, p, p.token)
end

---------------------------------------------------------------------------------------------------------------------
-- Animation
---------------------------------------------------------------------------------------------------------------------
local function playFrom(tr: AnimationTrack, fade: number, speed: number, randomStart: boolean)
	tr:Play(fade, 1, speed)
	if randomStart then
		if tr.Length > 0 then
			tr.TimePosition = math.random() * tr.Length
		else
			task.spawn(function()
				local t0 = os.clock()
				while tr.Length <= 0 and os.clock() - t0 < 6 do
					task.wait(0.1)
				end
				if tr.IsPlaying and tr.Length > 0 then
					tr.TimePosition = math.random() * tr.Length
				end
			end)
		end
	end
end

local function setAnimating(p: Person, on: boolean)
	if p.animating == on then
		return
	end
	p.animating = on
	if on then
		if p.idle then
			playFrom(p.idle, 0.35, p.speed, true)
		end
		p.nextAlt = os.clock() + rand(N.AltEvery)
	else
		for _, tr in p.tracks do
			if tr.IsPlaying then
				tr:Stop(0.3)
			end
		end
		p.emote = nil
		p.altUntil = 0
		p.lookYaw, p.lookPitch, p.eyeYaw, p.eyePitch, p.waistYaw, p.lookW = 0, 0, 0, 0, 0, 0
		for _, jt in p.joints do
			jt.wrote = nil
		end
	end
end

local function stopEmote(p: Person, fade: number?)
	if p.emote then
		p.emote:Stop(fade or 0.35)
		p.emote = nil
	end
	p.faceWant = baseFace(p)
end

local function playEmote(p: Person, name: string): boolean
	if p.state ~= "built" or not p.animator then
		return false
	end
	local def = Cast.emote(name)
	if not def then
		return false
	end
	local tr = track(p, def.id, Enum.AnimationPriority.Action, def.hold ~= nil)
	if not tr then
		return false
	end
	if p.emote and p.emote ~= tr then
		p.emote:Stop(0.25)
	end
	if not p.animating then
		setAnimating(p, true)
	end
	tr:Play(def.fadeIn or 0.22, 1, def.speed or 1)
	p.emote = tr
	local now = os.clock()
	if def.hold then
		p.emoteUntil = now + def.hold
		p.emoteLen = false
	elseif tr.Length > 0 then
		p.emoteUntil = now + math.max(0.3, tr.Length / (def.speed or 1) - 0.3)
		p.emoteLen = false
	else
		p.emoteUntil = math.huge -- (set once the clip's length is known)
		p.emoteLen = true
	end
	local want = expand(Cast.Faces[def.face or ""] or {})
	if p.talking then
		for k, v in expand(Cast.Faces.talk) do
			want[k] = math.max(want[k] or 0, v)
		end
	end
	p.faceWant = want
	return true
end

-- one joint, layered on what the Animator wrote this frame (never on our own last write: no build-up)
local function layer(jt: Joint?, rot: CFrame)
	if not jt then
		return
	end
	local j = jt.j
	local cur = j.Transform
	local base = if jt.wrote and cur == jt.wrote then jt.base else cur
	jt.base = base
	j.Transform = base * rot
	jt.wrote = j.Transform -- (read back: Transform is stored in single precision, so the value written never compares
	-- equal to it; without this the next frame layered on its own write and the turn piled up)
end

-- the neck: the aim blended over what the Animator wrote this frame (never over our own last write)
local function blend(jt: Joint, aim: CFrame, w: number): CFrame
	local j = jt.j
	local cur = j.Transform
	local base = if jt.wrote and cur == jt.wrote then jt.base else cur
	jt.base = base
	j.Transform = if w <= 0.001 then base else base:Lerp(aim, w)
	jt.wrote = j.Transform -- (read back, as in layer)
	return jt.wrote :: CFrame
end

-- the neck joint's world frame (before its own Transform) and the head's centre at rest, from the root through the
-- Root and Waist joints as they are this frame (forward kinematics: Part1 = Part0 * C0 * Transform * C1^-1)
local function neckFrame(rootCF: CFrame, rootJ: Joint, waist: Joint, neck: Joint): (CFrame, Vector3)
	local r, w, n = rootJ.j, waist.j, neck.j
	local lower = rootCF * r.C0 * r.Transform * r.C1:Inverse()
	local upper = lower * w.C0 * w.Transform * w.C1:Inverse()
	local nj = upper * n.C0
	return nj, (nj * n.C1:Inverse()).Position
end

-- yaw / pitch of a direction in a frame (yaw + = to its left, pitch + = up)
local function anglesOf(frame: CFrame, dir: Vector3): (number, number)
	local d = frame:VectorToObjectSpace(dir)
	return math.atan2(-d.X, -d.Z), math.atan2(d.Y, math.max(1e-4, math.sqrt(d.X * d.X + d.Z * d.Z)))
end

local function playerTargets(): (Vector3?, Vector3?)
	local char = player.Character
	local head = char and char:FindFirstChild("Head")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local h = if head and head:IsA("BasePart") then head.Position else nil
	local r = if root and root:IsA("BasePart") then root.Position else nil
	return h, r
end

local function face(p: Person, dt: number, now: number)
	if not p.fc then
		return
	end
	-- blink
	if now >= p.blinkAt then
		p.blinkStart = now
		p.blinkAt = now + rand(N.BlinkEvery)
	end
	local bt = now - p.blinkStart
	local blink = if bt >= 0 and bt < N.BlinkTime then math.sin(bt / N.BlinkTime * math.pi) else 0
	-- the mouth: each typed letter opens it a little, it closes between them
	if now - p.jawAt > 0.09 then
		p.jawTarget = 0
	end
	local rate = if p.jawTarget > p.jaw then 30 else 14
	p.jaw += (p.jawTarget - p.jaw) * (1 - math.exp(-dt * rate))
	-- expressions ease toward what's wanted
	local k = 1 - math.exp(-dt * N.FaceRate)
	local now_ = p.faceNow
	for name, v in p.faceWant do
		now_[name] = (now_[name] or 0) + (v - (now_[name] or 0)) * k
	end
	for name, v in now_ do
		if p.faceWant[name] == nil then
			local nv = v * (1 - k)
			now_[name] = if nv < 0.01 then nil else nv
			setFaceValue(p, name, nv)
		elseif name ~= "JawDrop" then
			setFaceValue(p, name, v)
		end
	end
	setFaceValue(p, "LeftEyeClosed", blink)
	setFaceValue(p, "RightEyeClosed", blink)
	setFaceValue(p, "JawDrop", p.jaw * p.jawScale + (now_.JawDrop or 0))
	-- the eyes take the rest of the look the head can't
	local ey = math.clamp(p.eyeYaw / math.rad(28), -1, 1)
	local ep = math.clamp(p.eyePitch / math.rad(22), -1, 1)
	setFaceValue(p, "EyesLookLeft", math.max(ey, 0) * 0.8)
	setFaceValue(p, "EyesLookRight", math.max(-ey, 0) * 0.8)
	setFaceValue(p, "EyesLookUp", math.max(ep, 0) * 0.6)
	setFaceValue(p, "EyesLookDown", math.max(-ep, 0) * 0.6)
end

-- every frame, after the Animator: body turn, look-at, face (only people animating)
local function frameUpdate(dt: number)
	if not N then
		return
	end
	local t0 = os.clock()
	local now = t0
	local headPos, rootPos = playerTargets()
	local talkOn = player:GetAttribute("TalkActive") == true
	for _, p in people do
		local root, head = p.root, p.head
		if p.state ~= "built" or not p.animating or not root or not head or not p.spot then
			continue
		end
		-- body: back to its rest facing, or turned to you in a talk
		local want = p.talkYaw or p.baseYaw
		local dy = angleDiff(want, p.yaw)
		if math.abs(dy) > 0.002 then
			p.yaw += dy * (1 - math.exp(-dt * N.TurnRate))
			root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, p.yaw, 0)
		end
		-- feet: never under the floor (before the look-at, which reads the Root joint)
		plant(p)
		-- look: the talk's target (the player's head, the whole talk), else a player close enough in front of them
		local target = p.lookAt
		if not target and headPos and rootPos and not talkOn then
			if (rootPos - p.spot.Position).Magnitude < N.LookRange then
				target = headPos
			end
		end
		local rootCF = root.CFrame
		local yawRoot = 0
		if target then
			local rel = rootCF:PointToObjectSpace(target)
			yawRoot = math.atan2(-rel.X, -rel.Z)
			if math.abs(yawRoot) > N.LookBehind and not p.talking then
				target, yawRoot = nil, 0 -- (behind them: they look ahead again; in a talk they keep looking)
			end
		end
		local k = 1 - math.exp(-dt * N.LookRate)
		-- the waist: a share of the turn, layered on the idle
		local waistWant = if target then math.clamp(yawRoot * N.WaistShare, -N.WaistYaw, N.WaistYaw) else 0
		p.waistYaw += (waistWant - p.waistYaw) * k
		layer(p.joints.Waist, CFrame.Angles(0, p.waistYaw, 0))
		-- the head: aimed in the neck's own frame, blended over the idle's neck motion
		local wWant = 0
		if target then
			wWant = if p.talking then (if p.emote then N.LookEmote else N.LookTalk) else N.LookCasual
		end
		p.lookW += (wWant - p.lookW) * (1 - math.exp(-dt * N.LookWRate))
		local neckJ, waistJ, rootJ = p.joints.Neck, p.joints.Waist, p.joints.Root
		if neckJ and waistJ and rootJ then
			local nj, headC = neckFrame(rootCF, rootJ, waistJ, neckJ)
			if target then
				local yawN, pitchN = anglesOf(nj, target - headC)
				p.lookYaw += (math.clamp(yawN, -N.NeckYaw, N.NeckYaw) - p.lookYaw) * k
				p.lookPitch += (math.clamp(pitchN, -N.NeckPitchDown, N.NeckPitchUp) - p.lookPitch) * k
			end
			local final = blend(neckJ, CFrame.fromOrientation(p.lookPitch, p.lookYaw, 0), p.lookW)
			if target then
				-- the eyes: exactly what's left between where the head points now and the target
				local ey, ep = anglesOf(nj * final, target - headC)
				p.eyeYaw, p.eyePitch = ey, ep
			else
				p.eyeYaw *= 1 - k
				p.eyePitch *= 1 - k
			end
		end
		-- an emote that ran its course fades out
		local em = p.emote
		if em then
			if p.emoteLen and em.Length > 0 then
				p.emoteLen = false
				p.emoteUntil = now + math.max(0.3, em.Length - em.TimePosition - 0.3)
			end
			if now >= p.emoteUntil or not em.IsPlaying then
				stopEmote(p, 0.35)
			end
		end
		-- the idle variant ends after one pass
		if p.altUntil > 0 and now >= p.altUntil and p.idleAlt then
			p.idleAlt:Stop(0.6)
			p.altUntil = 0
		end
		if p.camDist < N.FaceRange or p.talking then
			face(p, dt, now)
		end
	end
	-- markers bob (only the shown ones)
	local tt = now
	for _, p in people do
		local m = p.markGui
		if m and m.Enabled and p.camDist < m.MaxDistance then
			local y = MARK_LIFT + 0.14 * math.sin(tt * 2.3 + p.markPhase)
			m.StudsOffsetWorldSpace = Vector3.new(0, y, 0)
		end
	end
	frameCost += os.clock() - t0
	frameCount += 1
end

---------------------------------------------------------------------------------------------------------------------
-- Markers
---------------------------------------------------------------------------------------------------------------------
-- who has a quest you can start now: MissionController.offers() (Missions.Rules.offers, since the arcs 2026-11-07: an arc's
-- next quest, THE BOSS's whenever it can start, not the one running; the maps colour the same set). Once per LOD pass.
-- (Without offers: the old rule, one they give, never done, whose "after" is done.)
local offerSet: { [string]: boolean } = {}
-- Who has a quest to start: MissionController.offers() alone (Missions.Rules.offers on the saved clears the server sent,
-- the cooldowns and the running quest), worked out again every frame (the loop below), so the "!" follows every change
-- by itself: the first "state", a clear, a cooldown ending, a quest starting. (2026-11-07: the map markers' icons were
-- a fallback here; they're drawn from this same set, so they never had anything to add.)
local function refreshOffers()
	local set: { [string]: boolean } = {}
	local MC = missionMod()
	if MC and MC.offers then
		local okO, o = pcall(MC.offers)
		if okO and type(o) == "table" then
			for npc in o do
				set[npc] = true
			end
		end
	end
	offerSet = set
end

-- (2026-11-07, the user: "remove ! marks on npc 's during races"): no "!" over anyone while this player's race runs (on its
-- grid, the count, racing, finished); after it, back as before. Only the "!": the talk target's bubble stays.
local RACE_NO_MARK = { Grid = true, Count = true, Racing = true, Finished = true }
local function wantMark(p: Person): string?
	if p.talking then
		return nil
	end
	if player:GetAttribute("MissionKind") == "talk" and player:GetAttribute("MissionTarget") == p.id then
		return TARGET_MARK
	end
	if offerSet[p.id] and not RACE_NO_MARK[player:GetAttribute("RaceState") or ""] then
		return OFFER_MARK
	end
	return nil
end

-- The marker board's look for `icon` (tests: NpcController.markLook). The "!" is seen from far (MarkFar) at ONE world
-- size, Cast.Npc.MarkStuds, on every device at every distance (2026-11-07, user: "make the ! mark icons over npc heads not
-- scale up and down for its billboard gui in world": no MinScreen growing), so further off it simply looks smaller. It
-- stands in the world at its place over the person, so buildings hide it like anything else (2026-11-07, user: "make the !
-- marks not through the world either, like it should be within its position in world"; for a few minutes that day it drew
-- over the world). The bubble is a near sign, its own MARK_STUDS.
local MARK_STUDS = 1.45 -- the bubble's world size (BillboardController's StudsWidth: the board is square)
local function markLook(m: BillboardGui, icon: string?)
	local far = icon == OFFER_MARK
	m.MaxDistance = if far then (if PHONE then N.PhoneMarkFar else N.MarkFar) or N.MarkerRange else N.MarkerRange
	local studs = if far then N.MarkStuds or MARK_STUDS else MARK_STUDS
	if m:GetAttribute("StudsWidth") ~= studs then
		m:SetAttribute("StudsWidth", studs) -- (BillboardController resizes the board on the change)
	end
	if m:GetAttribute("MinScreen") ~= nil then
		m:SetAttribute("MinScreen", nil)
	end
	if m:GetAttribute("MaxGrow") ~= nil then
		m:SetAttribute("MaxGrow", nil)
	end
	if m.AlwaysOnTop then
		m.AlwaysOnTop = false -- (in the world; BillboardController follows it onto the board)
	end
end
NpcController.markLook = markLook

-- How far over its adornee the marker's bottom edge sits: MARK_LIFT, or (their talk prompt showing) just over the prompt's
-- board, whose top is PROMPT.H / 2 GUI px over the anchor's centre at its depth (BillboardController's ScreenFixed)
local function markLift(p: Person, at: Instance?): number
	local s = shown
	local g = promptGui
	if not (s and s.Parent and g and g.Enabled and at and at:IsA("BasePart")) or s:GetAttribute("Npc") ~= p.id then
		return MARK_LIFT
	end
	local a = s.Parent
	local cam = workspace.CurrentCamera
	if not a:IsA("BasePart") or not cam then
		return MARK_LIFT
	end
	local depth = (a.Position - cam.CFrame.Position):Dot(cam.CFrame.LookVector)
	local vy = cam.ViewportSize.Y
	if depth <= 0.05 or vy <= 0 then
		return MARK_LIFT
	end
	local half = PROMPT.H / 2 * 2 * depth * math.tan(math.rad(cam.FieldOfView) / 2) / vy
	return math.max(MARK_LIFT, a.Position.Y + half + MARK_GAP - (at :: BasePart).Position.Y)
end

local function updateMarker(p: Person)
	local m = p.markGui
	if not m then
		return
	end
	local icon = wantMark(p)
	if icon ~= p.markIcon then
		p.markIcon = icon
		local content = m
		local BC = NpcController.billboards
		if BC and BC.Content then
			content = BC:Content(m) or m
		end
		for _, c in content:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		local TP = panelMod()
		if icon and TP then
			local person = Config.People[p.id]
			local color = if icon == TARGET_MARK then CYAN else (person and person.color or CYAN)
			TP.icon(HEAD_ICON[icon] or icon, content, 88, color)
		end
		markLook(m, icon)
	end
	-- over the head while they're built, else over their spot at their head's height
	local at: Instance? = if p.state == "built" and p.head then p.head else markAnchor(p)
	if m.Adornee ~= at then
		m.Adornee = at
	end
	local lift = if icon then markLift(p, at) else MARK_LIFT
	if math.abs(m.StudsOffsetWorldSpace.Y - lift) > 0.02 then
		m.StudsOffsetWorldSpace = Vector3.new(0, lift, 0)
	end
	local on = icon ~= nil
	if m.Enabled ~= on then
		m.Enabled = on
	end
	local n = p.nameGui
	if n and n.Enabled == p.talking then
		n.Enabled = not p.talking
	end
end

-- tests: the marker person `id` gets now, the offers read fresh: "offer" (the "!"), "target" (the bubble) or nil
NpcController.markFor = function(id: string, talking: boolean?): string?
	refreshOffers()
	return wantMark({ id = id, talking = talking == true } :: any)
end

---------------------------------------------------------------------------------------------------------------------
-- The talk prompt
---------------------------------------------------------------------------------------------------------------------
local function promptAllowed(): boolean
	if player:GetAttribute("TalkActive") == true then
		return false
	end
	local cm = player:GetAttribute("ClientMode")
	if cm ~= "OnFoot" and cm ~= "Driving" then
		return false
	end
	if (tonumber(player:GetAttribute("Heat")) or 0) > 0 or player:GetAttribute("TutorialActive") then
		return false
	end
	if player:GetAttribute("Cuffed") ~= nil or player:GetAttribute("Arrest") ~= nil or (tonumber(player:GetAttribute("PullOver")) or 0) > 0 then
		return false
	end
	local u = ui()
	if u then
		if u.modal then
			return false -- (a panel or the gamepad cursor owns the keys)
		end
		local hud = u.hud
		if hud and (hud.pickerOpen or (hud.radio and hud.radio.root and hud.radio.root.Visible)) then
			return false -- (the picker / radio popup own the pad while open)
		end
	end
	-- (TELEPORT TO ROAD showing doesn't hide it since 2026-11-07: that button is on G / gamepad Y, T and LB only talk)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return false
	end
	local seat = hum.SeatPart
	if cm == "OnFoot" then
		return seat == nil -- (a passenger can't)
	end
	-- (driving at any speed since 2026-11-07, user: "the prompt to talk to a npc should show up when moving/driving"; it
	-- was hidden over Cast.Npc.SlowRoll 8 studs/s; the car eases to a stop as the talk opens: DriveController)
	return seat ~= nil
end

local function hidePromptBoard()
	if promptGui then
		promptGui.Enabled = false
	end
end

-- a tap on the prompt board or the TALK button: the talk with whoever's prompt shows
local function startTalk(): boolean
	local s = shown
	local npc = s and s.Parent and s:GetAttribute("Npc")
	if type(npc) == "string" and promptAllowed() then
		talkEvent:Fire(npc)
		return true
	end
	return false
end
NpcController.promptTap = startTalk -- (tests)

-- The prompt's look for one input kind, laid out in GUI px at PROMPT's sizes into `content` (the board's canvas):
-- the pill, the 72 x 72 input square with its 48 round tile and the key / glyph / bubble on it, then (not on touch) the
-- speech bubble in the text's place and the right padding. Returns the board's width and the pill.
local promptInput: string? = nil -- (tests only: an input kind instead of UIController's; nil in the game)
local function layoutPrompt(content: Instance, input: string, prompt: ProximityPrompt): (number, Frame)
	local K, TP = kit(), panelMod()
	local C = K.C
	local tap = input == "Touch"
	local H = PROMPT.H
	local w = if tap then PROMPT.Input else PROMPT.Input + PROMPT.Icon + PROMPT.PadRight
	local pill = K.frame(content, { Name = "Pill", BackgroundTransparency = 0.08, BackgroundColor3 = C.charcoal, Size = UDim2.fromScale(1, 1) })
	K.corner(pill, "full")
	local ps = Instance.new("UIStroke")
	ps.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ps.Color = Color3.new(C.charcoal.R * 0.5, C.charcoal.G * 0.5, C.charcoal.B * 0.5)
	ps.Thickness = 2
	pcall(function()
		(ps :: any).BorderStrokePosition = Enum.BorderStrokePosition.Center
	end)
	ps.Parent = pill
	-- the input square and its round tile (Roblox's RoundFrame: 48, centred in the 72 square)
	local square = K.frame(pill, { Name = "Input", Size = UDim2.fromOffset(PROMPT.Input, H) })
	local tile = K.frame(square, {
		Name = "Tile", BackgroundTransparency = 0, BackgroundColor3 = C.dim, Size = UDim2.fromOffset(PROMPT.Tile, PROMPT.Tile),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	})
	K.corner(tile, "full")
	local ts = Instance.new("UIStroke")
	ts.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ts.Color = Color3.new(C.dim.R * 0.6, C.dim.G * 0.6, C.dim.B * 0.6)
	ts.Thickness = 1.5
	pcall(function()
		(ts :: any).BorderStrokePosition = Enum.BorderStrokePosition.Center
	end)
	ts.Parent = tile
	local glyph: GuiObject? = nil
	if input == "Keyboard" then
		glyph = K.keycap(tile, prompt.KeyboardKeyCode.Name, PROMPT.Key, 1)
	elseif input == "Gamepad" then
		glyph = K.padImage(tile, prompt.GamepadKeyCode, PROMPT.Glyph, 1)
	else
		local slot = K.frame(tile, { Name = "IconSlot", Size = UDim2.fromOffset(PROMPT.TapIcon, PROMPT.TapIcon) })
		TP.icon(PROMPT_ICON, slot, PROMPT.TapIcon, C.silver)
		glyph = slot
	end
	if glyph then
		glyph.AnchorPoint = Vector2.new(0.5, 0.5)
		glyph.Position = UDim2.fromScale(0.5, 0.5)
	end
	-- the speech bubble where Roblox's prompt has its text, then the right padding
	if not tap then
		local slot = K.frame(pill, {
			Name = "IconSlot", Size = UDim2.fromOffset(PROMPT.Icon, PROMPT.Icon), AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, PROMPT.Input, 0.5, 0),
		})
		TP.icon(PROMPT_ICON, slot, PROMPT.Icon, C.silver)
	end
	return w, pill
end

local function fillPrompt(prompt: ProximityPrompt)
	local K, TP = kit(), panelMod()
	local g = promptGui
	if not K or not TP or not g then
		return
	end
	local u = ui()
	local input = promptInput or (u and u.input) or "Keyboard"
	local key = input .. ":" .. prompt.KeyboardKeyCode.Name .. ":" .. prompt.GamepadKeyCode.Name
	local tap = input == "Touch"
	if key == promptKey and g:GetAttribute("For") == prompt:GetAttribute("Npc") then
		return
	end
	promptKey = key
	g:SetAttribute("For", prompt:GetAttribute("Npc"))
	local BC = NpcController.billboards
	local content: Instance = (BC and BC.Content and BC:Content(g)) or g
	for _, c in content:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local w, pill = layoutPrompt(content, input, prompt)
	g.Size = UDim2.fromOffset(w, PROMPT.H)
	g:SetAttribute("Tappable", tap) -- (BillboardController: a board that takes taps, its SurfaceGui in PlayerGui)
	if tap then
		-- the whole board is the button (no look of its own: the pill under it is the look), as Roblox's touch prompt
		local b = Instance.new("TextButton")
		b.Name = "Tap"
		b.Text = ""
		b.AutoButtonColor = false
		b.BackgroundTransparency = 1
		b.BorderSizePixel = 0
		b.Size = UDim2.fromScale(1, 1)
		b.ZIndex = 10
		b.Active = true
		b.Selectable = false
		b.Parent = pill
		b.Activated:Connect(startTalk)
	end
	local sc = Instance.new("UIScale")
	sc.Scale = 0.6
	sc.Parent = pill
	K.tween(sc, 0.24, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
end

local function showPromptBoard(prompt: ProximityPrompt)
	local anchor = prompt.Parent
	if not anchor or not anchor:IsA("BasePart") then
		return
	end
	if not promptGui then
		local g = Instance.new("BillboardGui")
		g.Name = "HeistTalkPrompt"
		g.Size = UDim2.fromOffset(PROMPT.Input + PROMPT.Icon + PROMPT.PadRight, PROMPT.H)
		g.MaxDistance = 80
		g.LightInfluence = 0
		g.Brightness = 1
		-- drawn over the world: a counter, a wall or the car's body never covers it (user: "make it so the open task
		-- hud popup keybind is over parts in world since its sometimes getting covered"); BillboardController follows it
		g.AlwaysOnTop = true
		-- exactly PROMPT.H GUI px tall on screen at every distance, as Roblox's own (BillboardController's ScreenFixed)
		g:SetAttribute("ScreenFixed", true)
		g.ResetOnSpawn = false
		CollectionService:AddTag(g, TAG)
		g.Parent = folder
		promptGui = g
	end
	local g = promptGui :: BillboardGui
	g.Adornee = anchor
	-- centred on the anchor's centre (3.5 over the floor: the person's chest), as Roblox centres its prompt on the prompt's
	-- part (UIOffset 0): no studs offset, no size offset (2026-11-07: until then 0.4 down and 2.2 toward the camera, which
	-- put it off the person whenever you weren't straight in front of them, more the nearer you were)
	g.StudsOffsetWorldSpace = Vector3.zero
	g.StudsOffset = Vector3.zero
	g.SizeOffset = Vector2.zero
	promptKey = ""
	fillPrompt(prompt)
	g.Enabled = true
end

NpcController.PROMPT = PROMPT -- (tests: the native prompt's sizes as we draw them)

local function shownNpc(): string?
	local s = shown
	if s and s.Parent then
		local npc = s:GetAttribute("Npc")
		return if type(npc) == "string" then npc else nil
	end
	return nil
end
NpcController.shownNpc = shownNpc

-- touch: a TALK button in the HUD's ENTER column (re-mounted when the HUD is rebuilt, like UI/RoadButton)
local function mountTouch(allowed: boolean)
	local u = ui()
	local hud = u and u.hud
	if touch and (touch.hud ~= hud or not touch.button.Parent) then
		touch.button:Destroy()
		touch = nil
	end
	local col = hud and hud.context
	if not hud or not col or not col.Parent then
		return
	end
	local K, TP = kit(), panelMod()
	if not touch and K and TP then
		local P = u.phone
		local T = u.tabletK or 1
		local h = math.floor(u:_t(if P then 50 else 54) * T)
		local w = math.floor((if P then 150 else 170) * T)
		local b = K.button(col, {
			name = "Talk", style = "ghost", size = UDim2.fromOffset(w, h), radius = h // 2, selectable = false,
			onActivate = function()
				startTalk()
			end,
		})
		b.LayoutOrder = 2
		b.Visible = false
		local slot = K.frame(b, { Name = "IconSlot", Size = UDim2.fromOffset(h, h), Position = UDim2.fromOffset(math.floor(h * 0.12), 0), ZIndex = 2 })
		TP.icon(PROMPT_ICON, slot, math.floor(h * 0.56), K.C.silver)
		K.label(b, "TALK", if P then 13 else 14, K.F.display, K.C.silver, {
			Name = "Word", Position = UDim2.fromOffset(math.floor(h * 1.1), 0), Size = UDim2.new(1, -math.floor(h * 1.1) - 8, 1, 0), ZIndex = 2,
		})
		K.style(b)
		touch = { hud = hud, button = b }
	end
	if touch then
		local show = allowed and shownNpc() ~= nil and u.input == "Touch"
		if touch.button.Visible ~= show then
			touch.button.Visible = show
		end
	end
end

-- The talk prompt only at the person's level and never from an upgrade shop's drive-in pad (2026-11-07, with the bigger
-- talk ranges: Missions.Rules.talkLevel; MissionService's talk check says the same). The body as the server sees it: your
-- car's PrimaryPart while you sit in it, else your root.
local rulesMod: any = nil
local function talkRules(): any
	if rulesMod == nil and missions then
		local m = (missions :: Instance):FindFirstChild("Rules")
		local ok, mod = pcall(function()
			return require(m :: any)
		end)
		rulesMod = if ok and type(mod) == "table" then mod else false
	end
	return rulesMod or nil
end

local function talkBody(): BasePart?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	local cars = workspace:FindFirstChild("Cars")
	if seat and cars then
		local m: Instance? = seat
		while m and m.Parent ~= cars do
			m = m.Parent
		end
		if m and m:IsA("Model") and m.PrimaryPart then
			return m.PrimaryPart
		end
	end
	local root = char and char:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- (VehicleService.garageZoneAt's box: the pad + 2 round it, 6 up / down)
local function onGaragePad(pos: Vector3): boolean
	for _, z in CollectionService:GetTagged("GarageZone") do
		if z:IsA("BasePart") then
			local lp = z.CFrame:PointToObjectSpace(pos)
			local half = z.Size / 2
			if math.abs(lp.X) <= half.X + 2 and math.abs(lp.Z) <= half.Z + 2 and math.abs(lp.Y) <= half.Y + 6 then
				return true
			end
		end
	end
	return false
end

local function talkSpotOk(npc: any, body: BasePart?): boolean
	local R = talkRules()
	local cf = if type(npc) == "string" then spotOf(npc) else nil
	if not R or not R.talkLevel or not cf or not body then
		return true
	end
	return R.talkLevel(cf.Position, body.Position) and not onGaragePad(body.Position)
end
NpcController.talkSpotOk = talkSpotOk -- (tests)

local function prompts()
	local allowed = promptAllowed()
	local body = if allowed then talkBody() else nil
	local spots = workspace:FindFirstChild("MissionSpots")
	if spots then
		for _, part in spots:GetChildren() do
			local pr = part:FindFirstChildOfClass("ProximityPrompt")
			if pr and pr:GetAttribute("HeistTalk") then
				local npc = pr:GetAttribute("Npc")
				local here = type(npc) ~= "string" or shownFor(npc)
				local on = allowed and here and talkSpotOk(npc, body)
				if pr.Enabled ~= on then
					pr.Enabled = on
				end
				-- someone not here yet: their invisible talk anchor doesn't block this player either (this client only)
				if part:IsA("BasePart") and part.CanCollide ~= here then
					part.CanCollide = here
				end
			end
		end
	end
	if shown and (not allowed or not shown.Parent) then
		hidePromptBoard()
	elseif shown and allowed then
		fillPrompt(shown)
		if promptGui and not promptGui.Enabled then
			promptGui.Enabled = true
		end
	end
	mountTouch(allowed)
end

---------------------------------------------------------------------------------------------------------------------
-- The title screen / intro: nobody shown (the folder out of the world, builds in flight dropped, nothing new built)
---------------------------------------------------------------------------------------------------------------------
local function syncAway()
	local now = AWAY_MODES[player:GetAttribute("ClientMode") or ""] == true
	if now == away then
		return
	end
	away = now
	if now then
		for _, p in people do
			if p.state == "built" then
				setAnimating(p, false)
			elseif p.state == "building" then
				p.token += 1 -- (dropped when it lands)
				p.state = "none"
			end
		end
		hidePromptBoard()
		if folder then
			awayParent = folder.Parent or awayParent
			folder.Parent = nil
		end
	elseif folder then
		folder.Parent = awayParent or workspace
	end
end
NpcController.away = function(): boolean
	return away
end

---------------------------------------------------------------------------------------------------------------------
-- The LOD pass (every Cast.Npc.Tick s)
---------------------------------------------------------------------------------------------------------------------
local function tick()
	syncAway()
	if away then
		return
	end
	loadPlaces()
	local cam = workspace.CurrentCamera
	if not cam or not Config or not Cast then
		return
	end
	local camPos = cam.CFrame.Position
	local view = ViewCull.frame()
	local buildIn = if PHONE then N.PhoneBuildIn else N.BuildIn
	local buildOut = if PHONE then N.PhoneBuildOut else N.BuildOut
	local animIn = if PHONE then N.PhoneAnimIn else N.AnimIn
	local now = os.clock()
	local _, rootPos = playerTargets()
	local talkOn = player:GetAttribute("TalkActive") == true
	local queue = {}
	refreshOffers()
	for id in Config.People do
		local p = people[id] or newPerson(id)
		local cf = spotOf(id)
		if cf ~= p.spot then
			p.spot = cf
			if p.state == "built" then
				place(p)
			end
		end
		if not cf or (not p.talking and not shownFor(id)) then
			if p.state ~= "none" then
				unbuild(p) -- (no spot, or not here yet for this player: THE BOSS until every arc is complete)
			end
			local gone = p.markGui
			if gone and gone.Enabled then
				gone.Enabled = false -- (not here: no marker either)
			end
			continue
		end
		local d = (cf.Position - camPos).Magnitude
		p.camDist = d
		ensureMark(p)
		if p.state == "none" then
			if d < buildIn and now >= p.retryAt and Cast.People[id] then
				table.insert(queue, p)
			end
		elseif d > buildOut and not p.talking then
			unbuild(p)
		elseif p.state == "built" and p.head then
			local onScreen = ViewCull.visible(view, (p.head :: BasePart).Position, 6)
			setAnimating(p, p.talking or (d < animIn and onScreen))
			if p.animating and not p.talking then
				local near = rootPos ~= nil and (rootPos - cf.Position).Magnitude < N.WaveRange
				-- a wave when you walk up (in front of them, not too often)
				if near and not p.wasNear and not talkOn and now - p.lastWave > N.WaveEvery and not p.emote then
					local rel = (p.root :: BasePart).CFrame:PointToObjectSpace(rootPos :: Vector3)
					if math.abs(math.atan2(-rel.X, -rel.Z)) < math.rad(100) then
						p.lastWave = now
						playEmote(p, "wave")
					end
				end
				p.wasNear = near
				-- the idle's variant now and then
				if now >= p.nextAlt and not p.emote and p.idleAlt then
					p.idleAlt:Play(0.6, 1, p.speed)
					local len = p.idleAlt.Length
					p.altUntil = now + (if len > 0 then math.min(len, 6) else 4)
					p.nextAlt = now + rand(N.AltEvery) + (if len > 0 then len else 4)
				end
				-- their own extras, only with nobody near
				local look = Cast.People[id]
				local extras = look and look.extras
				if not near and now >= p.nextExtra and not p.emote and p.altUntil == 0 and extras and #extras > 0 then
					p.nextExtra = now + rand(N.ExtraEvery)
					playEmote(p, extras[math.random(1, #extras)])
				end
			end
		end
		updateMarker(p) -- (everyone here, built or not: the "!" is seen from far)
	end
	table.sort(queue, function(a, b)
		return a.camDist < b.camDist
	end)
	for _, p in queue do
		if building >= N.MaxBuilding then
			break
		end
		startBuild(p)
	end
	prompts()
end

---------------------------------------------------------------------------------------------------------------------
-- API
---------------------------------------------------------------------------------------------------------------------
function NpcController.get(id: string): any
	return people[id]
end

-- where their face is (the head's centre), or an estimate from the spot while they aren't built
function NpcController.facePos(id: string): Vector3?
	local p = people[id]
	if p and p.head and p.state == "built" then
		return p.head.Position
	end
	local cf = spotOf(id)
	local look = Cast and Cast.People[id]
	-- (the Robloxian 2.0 body's head centre sits ~3.2 studs over the floor at height scale 1, before Cast.Npc.Scale)
	return if cf then cf.Position + Vector3.new(0, 3.2 * (N and N.Scale or 1) * ((look and look.height) or 1), 0) else nil
end

-- in a talk: the body turns to `faceTo` (default `lookAt`, the player's head), the head looks at `lookAt`, a soft
-- smile, no name / marker
function NpcController.setTalking(id: string, on: boolean, lookAt: Vector3?, faceTo: Vector3?)
	local p = people[id]
	if not p then
		return
	end
	p.talking = on
	if on then
		local cf = p.spot
		local toward = faceTo or lookAt
		if cf and toward then
			local d = toward - cf.Position
			local flat = Vector3.new(d.X, 0, d.Z)
			if flat.Magnitude > 0.5 then
				p.talkYaw = math.atan2(-flat.X, -flat.Z)
			end
		end
		p.lookAt = lookAt
		p.faceWant = baseFace(p)
		if p.state == "built" then
			setAnimating(p, true)
			if p.idleAlt and p.altUntil > 0 then
				p.idleAlt:Stop(0.4)
				p.altUntil = 0
			end
		end
	else
		p.talkYaw = nil
		p.lookAt = nil
		p.jawTarget = 0
		stopEmote(p, 0.4)
	end
	updateMarker(p)
end

function NpcController.setLook(id: string, pos: Vector3?)
	local p = people[id]
	if p then
		p.lookAt = pos
	end
end

-- the mouth while their line types out: open 0..1 for this letter (it closes by itself between letters)
function NpcController.mouth(id: string, open: number)
	local p = people[id]
	if p then
		p.jawTarget = math.clamp(open, 0, 1)
		p.jawAt = os.clock()
	end
end

function NpcController.emote(id: string, name: string?): boolean
	local p = people[id]
	if not p or not name then
		return false
	end
	return playEmote(p, name)
end

-- tests: where the head points against `target` (degrees between the head's look and the line to it), and the eyes
function NpcController.headAim(id: string, target: Vector3): (number?, number?, number?)
	local p = people[id]
	if not p or not p.root or not p.joints.Neck or not p.joints.Waist or not p.joints.Root then
		return nil
	end
	local nj, headC = neckFrame((p.root :: BasePart).CFrame, p.joints.Root, p.joints.Waist, p.joints.Neck)
	local look = (nj * p.joints.Neck.j.Transform).LookVector
	local want = (target - headC).Unit
	return math.deg(math.acos(math.clamp(look:Dot(want), -1, 1))), math.deg(p.eyeYaw), math.deg(p.eyePitch)
end

-- tests: Lua time per frame (ms, averaged since the last call), people built / animating / building
function NpcController.cost(): any
	local built, anim = 0, 0
	for _, p in people do
		if p.state == "built" then
			built += 1
			if p.animating then
				anim += 1
			end
		end
	end
	local ms = if frameCount > 0 then frameCost / frameCount * 1000 else 0
	frameCost, frameCount = 0, 0
	return { frameMs = ms, built = built, animating = anim, building = building, lastBuildMs = NpcController.lastBuildMs }
end

function NpcController:Init() end

function NpcController:Start()
	if require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("MapsServer")).off("missions") then
		return -- ([MAPS] Testing Server: Shared/MapsServer.Off)
	end
	missions = Shared:WaitForChild("Missions", 60)
	if not missions then
		return
	end
	local okC, cast = pcall(function()
		return require((missions :: Instance):WaitForChild("Cast", 30) :: ModuleScript)
	end)
	local okG, config = pcall(function()
		return require((missions :: Instance):WaitForChild("Config", 30) :: ModuleScript)
	end)
	if not okC or not okG or type(cast) ~= "table" or type(config) ~= "table" then
		warn("[NpcController] Missions.Cast / Config missing")
		return
	end
	Cast, Config = cast, config
	N = Cast.Npc
	loadPlaces()
	local f = Instance.new("Folder")
	f.Name = "HeistNpcs"
	f.Parent = workspace
	folder = f
	local okB, bc = pcall(function()
		return require(script.Parent:WaitForChild("BillboardController") :: ModuleScript)
	end)
	NpcController.billboards = if okB then bc else nil
	-- the title screen / intro: nobody shown, from the first frame of it
	player:GetAttributeChangedSignal("ClientMode"):Connect(syncAway)
	syncAway()

	ProximityPromptService.PromptShown:Connect(function(prompt)
		if not prompt:GetAttribute("HeistTalk") then
			return
		end
		shown = prompt
		if promptAllowed() then
			showPromptBoard(prompt)
		end
		local npc = prompt:GetAttribute("Npc")
		if type(npc) == "string" then
			shownEvent:Fire(npc)
		end
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt)
		if prompt == shown then
			shown = nil
			hidePromptBoard()
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt, who)
		if prompt:GetAttribute("HeistTalk") and (who == nil or who == player) then
			local npc = prompt:GetAttribute("Npc")
			if type(npc) == "string" and promptAllowed() then
				talkEvent:Fire(npc)
			end
		end
	end)
	-- the input kind changed: the prompt's glyph follows
	UserInputService.LastInputTypeChanged:Connect(function()
		task.defer(function()
			if shown then
				fillPrompt(shown)
			end
		end)
	end)
	RunService.PreSimulation:Connect(function(dt)
		local ok, err = pcall(frameUpdate, dt)
		if not ok then
			warn("[NpcController]", err)
		end
	end)
	local acc = N.Tick
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < N.Tick then
			return
		end
		acc = 0
		local ok, err = pcall(tick)
		if not ok then
			warn("[NpcController]", err)
		end
	end)
end

return NpcController
