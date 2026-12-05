--!strict
-- MissionController (heist copy, MISSION agent): the client side of missions. Contract: heist/DESIGN.md.
--   * Only the ACTIVE mission's things exist, in a client folder (workspace.MissionLocal): tokens (a cyan gem in a
--     spinning ring: nothing like the gold road coins), the next Rules.Client.RingsAhead rings of a ring course
--     (one invisible disc + a drawn ring per side), a finish / zone box (ForceField), and a beacon (a tall
--     ForceField pillar) over the next objective.
--   * A screen-edge arrow toward the next objective while it is off screen (the camera is never moved); not while
--     the quest's ping is up (MAP's MapPing arrow guides to it then: one guide on screen).
--   * The quest's ping (MAP's waypoint, exact, by QUEST_BY): a course of several tokens / rings pings only its first
--     one (Rules.multiPing: the first token in Places order, ring 1; a course with an `approach`, SKYLINE, pings that
--     first, on the tower to drive up, and moves on to the first token once the run is armed (FlyFloor) or the player
--     is up at it: approachCheck) and once ANY is collected it is gone for the rest
--     of the quest (a fall respawn too); a person, a zone, a delivery: the objective. An ESCAPE has none. A new
--     objective puts it down over any ping; the player's own ping stays until the next objective; failed / quit clears
--     it; complete clears it (and nothing more since 2026-11-07, user: "after a quest dont ping the next quest area"; but a
--     pingGiver mission's clear, CRUSHER's: the ping on its giver, below).
--   * Predicted pickups: the token hides with a rising chime and a small burst the frame the car passes it; the
--     server's "got" confirms it, an unconfirmed one comes back after Rules.Client.PredictHold s.
--   * MapMarkers (MAP's UI/MapMarkers, required lazily): every person npc_<id> (talkOffer / talk / talkDone), every
--     course start course_<id> (sky / token / ring) and the active objective "target" (pinned, pulsing).
--   * Talk prompts (MissionService's anchors): MaxActivationDistance set on this client to the on-foot range while on
--     foot, the car range while driving (a prompt is judged on the client).
--   * Shares its state with UI/MissionHud: MissionController.state(), MissionController.changed (kind, data).
--   * Phones: no rings round the gems, fewer sparkles.
--   * "fall" (a respawn on a sky run's checkpoint pad): passed on to MissionHud through `changed` (the fade).
--   * Chase quests (MissionService, Missions.ChaseRules): a DELIVER is drawn as its base (to a person = "talk", to a
--     zone = "reach"); "arrived" (its person reached, the quest's chase over) starts the talk with them by itself
--     (TalkController.start, retried for ARRIVE_TRY s while the Heat attribute catches up), so their `arrive` lines
--     play. MissionHud draws the chase bar (UI/MissionChaseBar) from the player attributes.
--   * The jets refill on a quest's landing (Rules.JetRefill, 2026-11-07): DriveController.landingRefill = landingRefill:
--     while JetRefill is set (MissionService), the wheels down after MinAir s in the air with the car over one of the run's
--     pads (Rules.runPads; a roof pad: its roof part) = BOOST and FLY full at once.
--   * The join ping (2026-11-07): the first "state" (the saved clears) puts the ping where a clear in this session would
--     have (Rules.nextStory: an arc under way -> its next quest's giver; every arc done -> THE BOSS until he's first
--     beaten; else none): joinPing / tryJoinPing.
--   * Arcs (2026-11-07): MissionController.offers() = who has a quest the player can start now (Rules.offers on the last
--     "state", the cooldowns counting down here, the running quest left out): the "!" over their heads (NpcController) and
--     their colour on the maps (MinimapPOI, personIcon), one rule; changed (kind "offers") when it changes by itself (a
--     cooldown running out: THE BOSS's 24 h).
--   * Rings that stand in the world (2026-11-07, "start" frames / worldRings, Places v18: MS. VALE's OPENING NIGHT through the
--     Sky Park's own 10 rings): none drawn (no second copy of a ring), each pass predicted on the ring's own frame
--     (Rules.ringFrameAt); their sound is the park's (RingSoundController sounds every pass while you drive your car), so
--     here only when it can't have (not driving) or this client never saw the pass. Beacon, edge arrow and ping as CLOUD
--     RINGS'.
--   * The ring sound's pitch (2026-11-07): UI/RingStreak, one streak shared with RingSoundController (a ring passed soon
--     after the last plays a semitone higher, up to its cap).
--   * pingGiver (Config: CRUSHER; 2026-11-07, the user: "once you beat crusher add ping to his npc again"): each clear of such
--     a mission puts the ping back on its giver the way the join ping does (giverPing); every other clear puts none down.
-- Positions come from data (Shared.Missions.Places + the server's "start" message): StreamingEnabled is on.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local ViewCull = require(Shared:WaitForChild("ViewCull"))
local MissionsFolder = Shared:WaitForChild("Missions")
local Config = require(MissionsFolder:WaitForChild("Config"))
local Rules = require(MissionsFolder:WaitForChild("Rules"))
local C2Places = require(MissionsFolder:WaitForChild("Places")) -- CITY2 (a course's look: POP FESTIVAL)

local MissionController = {}

local player = Players.LocalPlayer
local CYAN = Color3.fromRGB(95, 227, 255)
local CYAN_DEEP = Color3.fromRGB(30, 120, 150)
local RING_DIM = Color3.fromRGB(200, 236, 248)
local GEM = 4.6 -- studs across
local HALO = 9 -- studs across
local BOB, BOB_RATE, SPIN = 0.7, 2.2, 1.8
local BEACON_H = 520
local FACE_WITHIN = 1500 -- SurfaceGuis stop drawing past this
local PHONE = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

local changedEvent = Instance.new("BindableEvent")
MissionController.changed = changedEvent.Event

type Active = {
	id: string,
	kind: string,
	points: { Vector3 },
	got: { [number]: boolean },
	predicted: { [number]: number },
	pingSpent: boolean, -- a token or ring was collected: the quest's ping on a course is gone for the rest of it
	pingAt: Vector3?, -- a course's approach (Places; SKYLINE: on the tower to drive up): where the ping goes first
	approachDone: boolean, -- the run is armed or the player got up to pingAt: the ping is on the first token / ring
	count: number,
	goal: number,
	ring: number,
	ends: number?,
	finish: any?,
	zone: any?,
	target: string?,
	radius: number,
	frames: { CFrame }?, -- rings: each ring's own frame (the "start" message; Places v18), nil = facing the next point
	worldRings: boolean, -- rings: they stand in the world (OPENING NIGHT's, the Sky Park's): none drawn here
	chase: any?, -- a chase quest: { kind = "escape" | "deliver", need?, from? } (the "start" message)
	pads: { any }?, -- the run's pads (Rules.runPads): a landing on one refills the jets (Rules.JetRefill)
	roofParts: { [number]: BasePart }?, -- pad index -> its roof part (a roof pad: found by a ray at its centre)
	ringHeard: { [number]: number }?, -- ring index -> os.clock its sound played here (the pass seen on this client first)
}
local active: Active? = nil
local ARRIVE_TRY = 3 -- s: "arrived" keeps trying to start the talk with the person
local record = { done = {} :: { [string]: number }, ready = {} :: { [string]: number }, readyAt = 0, seen = false }
local places: any = nil

local folder: Folder? = nil
local tokens: { [number]: { gem: BasePart, halo: BasePart?, phase: number } } = {}
local rings: { [number]: BasePart } = {}
local boxPart: BasePart? = nil
local beacon: BasePart? = nil
local burst: ParticleEmitter? = nil
local arrowGui: ScreenGui? = nil
local arrow: Frame? = nil
local prevPos: Vector3? = nil
local prevKey: any = nil
local markersMod: any = false -- nil = not found yet, false = never looked
local markerIds: { [string]: boolean } = {}
local markersDirty = true

---------------------------------------------------------------------------------------------------------------------
-- helpers
---------------------------------------------------------------------------------------------------------------------
local function lazy(parent: string, name: string): any
	local f = script.Parent.Parent:FindFirstChild(parent)
	local m = f and f:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m)
	return if ok then mod else nil
end

local function sound(kind: string, pitch: number?)
	local UISounds = lazy("UI", "UISounds")
	if UISounds and UISounds.play then
		pcall(UISounds.play, kind, pitch)
	end
end

-- A quest start: "confirm" once (2026-11-07, user: "add a sfx after starting a quest"). The talk's ACCEPT plays it at the
-- press (TalkController); the server's "start" comes ~0.1-0.3 s later and plays it only when no confirm played in the last
-- 1.5 s (a quest started some other way), so a start is one sound, not two in a row.
local function startSound()
	local UISounds = lazy("UI", "UISounds")
	if UISounds and UISounds.playOnce then
		pcall(UISounds.playOnce, "confirm", 1.5)
	elseif UISounds and UISounds.play then
		pcall(UISounds.play, "confirm")
	end
end

local function visualPart(props: { [string]: any }): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.CastShadow = false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in props do
		(p :: any)[k] = v
	end
	return p
end

-- A drawn ring on both round faces of a flat invisible cylinder (axis = the part's X).
local function ringFaces(part: BasePart, color: Color3, thickStuds: number, fill: number)
	for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
		local g = Instance.new("SurfaceGui")
		g.Name = "Ring"
		g.Face = face
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 8
		g.LightInfluence = 0
		g.Brightness = 1.3
		g.MaxDistance = FACE_WITHIN
		g.Parent = part
		local disc = Instance.new("Frame")
		disc.Name = "Disc"
		disc.BorderSizePixel = 0
		disc.BackgroundColor3 = color
		disc.BackgroundTransparency = fill
		disc.AnchorPoint = Vector2.new(0.5, 0.5)
		disc.Position = UDim2.fromScale(0.5, 0.5)
		disc.Size = UDim2.fromScale(1, 1)
		disc.Parent = g
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = disc
		local s = Instance.new("UIStroke")
		s.Name = "Stroke"
		s.Color = color
		s.Thickness = thickStuds * g.PixelsPerStud
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		pcall(function()
			(s :: any).BorderStrokePosition = Enum.BorderStrokePosition.Inner
		end)
		s.Parent = disc
	end
end

local function tintRing(part: BasePart, color: Color3, fill: number, strokeT: number)
	for _, g in part:GetChildren() do
		local disc = g:FindFirstChild("Disc")
		if disc and disc:IsA("Frame") then
			disc.BackgroundColor3 = color
			disc.BackgroundTransparency = fill
			local s = disc:FindFirstChild("Stroke")
			if s and s:IsA("UIStroke") then
				s.Color = color
				s.Transparency = strokeT
			end
		end
	end
end

local function ensureFolder(): Folder
	if folder and folder.Parent then
		return folder
	end
	local f = Instance.new("Folder")
	f.Name = "MissionLocal"
	f.Parent = workspace
	folder = f
	local holder = visualPart({ Name = "Burst", Size = Vector3.new(1, 1, 1), Transparency = 1, CFrame = CFrame.new(0, -500, 0) })
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Rate = 0
	e.Color = ColorSequence.new(CYAN)
	e.LightEmission = 0.8
	e.Lifetime = NumberRange.new(0.35, 0.7)
	e.Speed = NumberRange.new(12, 26)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Drag = 3
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(1, 0) })
	e.Parent = holder
	holder.Parent = f
	burst = e
	return f
end

local function burstAt(pos: Vector3, n: number)
	if burst then
		(burst.Parent :: BasePart).CFrame = CFrame.new(pos)
		burst:Emit(if PHONE then math.ceil(n / 2) else n)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Places
---------------------------------------------------------------------------------------------------------------------
local function loadPlaces(): any
	if places then
		return places
	end
	local m = MissionsFolder:FindFirstChild("Places")
	if not m then
		return nil
	end
	local ok, raw = pcall(require, m)
	if ok and type(raw) == "table" then
		places = { Spots = raw.Spots or {}, Courses = raw.Courses or {}, Zones = raw.Zones or {}, Climbs = raw.Climbs or {} }
		markersDirty = true
	end
	return places
end

local function spotPos(npc: string): Vector3?
	local person = Config.People[npc]
	local p = loadPlaces()
	local s = person and p and p.Spots[person.spot]
	return if s and typeof(s.cf) == "CFrame" then s.cf.Position else nil
end

---------------------------------------------------------------------------------------------------------------------
-- World visuals of the active mission
---------------------------------------------------------------------------------------------------------------------
local function clearVisuals()
	for _, t in tokens do
		t.gem:Destroy()
		if t.halo then
			t.halo:Destroy()
		end
	end
	tokens = {}
	for _, r in rings do
		r:Destroy()
	end
	rings = {}
	if boxPart then
		boxPart:Destroy()
		boxPart = nil
	end
	if beacon then
		beacon:Destroy()
		beacon = nil
	end
end

local function makeToken(i: number, p: Vector3)
	local f = ensureFolder()
	local gem = visualPart({
		Name = "Token" .. i, Size = Vector3.new(GEM, GEM, GEM) / math.sqrt(2), Color = CYAN, Reflectance = 0.12,
		CFrame = CFrame.new(p),
	})
	gem.Parent = f
	local halo: BasePart? = nil
	if not PHONE then
		local h = visualPart({ Name = "Halo" .. i, Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, HALO, HALO), Transparency = 1, CFrame = CFrame.new(p) })
		ringFaces(h, CYAN, 0.7, 1)
		h.Parent = f
		halo = h
	end
	tokens[i] = { gem = gem, halo = halo, phase = i * 1.37 }
	-- CITY2 BEGIN: a tokens course with look = "balloon" (POP FESTIVAL) draws each token as a small party balloon
	do
		local m = active and Config.Missions[active.id]
		local course = m and m.course and C2Places.Courses[m.course]
		if course and course.look == "balloon" then
			local cols = { Color3.fromRGB(226, 60, 64), Color3.fromRGB(40, 150, 214), Color3.fromRGB(246, 176, 40),
				Color3.fromRGB(122, 70, 200), Color3.fromRGB(40, 176, 120), Color3.fromRGB(240, 120, 190) }
			gem.Shape = Enum.PartType.Ball
			gem.Size = Vector3.new(6.4, 6.4, 6.4)
			gem.Reflectance = 0.05
			gem.Color = cols[(i - 1) % #cols + 1]
		end
	end
	-- CITY2 END
end

local function boxFor(b: any)
	if not b or typeof(b.cf) ~= "CFrame" or typeof(b.size) ~= "Vector3" then
		return
	end
	local p = visualPart({ Name = "Goal", Size = b.size, CFrame = b.cf, Color = CYAN, Material = Enum.Material.ForceField })
	p.Parent = ensureFolder()
	boxPart = p
end

local function refreshRings()
	local a = active
	if not a or a.kind ~= "rings" or a.worldRings then
		return -- (rings in the world, OPENING NIGHT's: the park's own, nothing drawn here)
	end
	local f = ensureFolder()
	-- (any order since 2026-11-07, user: "for the ring quest ->: make it so you have to go through x amount of rings"):
	-- every ring not passed yet is drawn, all alike (until then the next one bright and the two after it dim)
	for i, part in rings do
		if a.got[i] then
			part:Destroy()
			rings[i] = nil
		end
	end
	for i = 1, #a.points do
		if a.got[i] then
			continue
		end
		local part = rings[i]
		if not part then
			local r = a.radius
			local outer = (r + 1.5) * 2
			local cf = Rules.ringFrameAt(a.points, i, a.frames) * CFrame.Angles(0, math.rad(90), 0) -- the cylinder's X axis onto the ring's normal
			local newPart = visualPart({ Name = "Ring" .. i, Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, outer, outer), Transparency = 1, CFrame = cf })
			ringFaces(newPart, CYAN, 2.4, 0.9)
			newPart.Parent = f
			rings[i] = newPart
			part = newPart
			tintRing(part :: BasePart, CYAN, 0.88, 0)
		end
	end
end

local function buildVisuals()
	clearVisuals()
	local a = active
	if not a then
		return
	end
	local f = ensureFolder()
	if a.kind == "tokens" then
		for i, p in a.points do
			if not a.got[i] then
				makeToken(i, p)
			end
		end
		if a.finish then
			boxFor(a.finish)
			if boxPart then
				boxPart.Transparency = 1 -- shown once every token is taken
			end
		end
	elseif a.kind == "rings" then
		refreshRings()
	elseif a.kind == "reach" then
		boxFor(a.zone)
	end
	local b = visualPart({
		Name = "Beacon", Shape = Enum.PartType.Cylinder, Size = Vector3.new(BEACON_H, 5, 5), Color = CYAN,
		Material = Enum.Material.ForceField, CFrame = CFrame.new(0, -1000, 0),
	})
	b.Parent = f
	beacon = b
end

local function hideToken(i: number, hidden: boolean)
	local t = tokens[i]
	if not t then
		return
	end
	local parent = if hidden then nil else folder
	t.gem.Parent = parent
	if t.halo then
		t.halo.Parent = parent
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Where am I, what's next
---------------------------------------------------------------------------------------------------------------------
local function body(): (BasePart?, boolean)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if player:GetAttribute("ClientMode") == "Driving" then
		local DC = lazy("Controllers", "DriveController")
		local car = DC and DC.getCar and DC.getCar()
		if car and car.PrimaryPart then
			return car.PrimaryPart, true
		end
	end
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root, hum ~= nil and hum.SeatPart ~= nil
	end
	return nil, false
end

-- The next objective's position (nil = nothing to point at).
local function nextObjective(from: Vector3?): Vector3?
	local a = active
	if not a then
		return nil
	end
	if a.kind == "tokens" then
		local best, bd = nil, math.huge
		for i, p in a.points do
			if not a.got[i] and not a.predicted[i] then
				local d = if from then (p - from).Magnitude else i
				if d < bd then
					best, bd = p, d
				end
			end
		end
		if best then
			return best
		end
		return if a.finish then a.finish.cf.Position else nil
	elseif a.kind == "rings" then
		-- (any order since 2026-11-07) the nearest ring not passed yet (none: the finish box, if any)
		local best, bd = nil, math.huge
		for i, p in a.points do
			if not a.got[i] then
				local d = if from then (p - from).Magnitude else i
				if d < bd then
					best, bd = p, d
				end
			end
		end
		return best or (if a.finish then a.finish.cf.Position else nil)
	elseif a.kind == "reach" then
		return a.zone and a.zone.cf.Position or nil
	elseif a.kind == "talk" then
		local p = a.target and spotPos(a.target)
		return if p then p + Vector3.new(0, 4, 0) else nil
	end
	return nil
end
MissionController.nextObjective = nextObjective

---------------------------------------------------------------------------------------------------------------------
-- Map markers (MAP's registry)
---------------------------------------------------------------------------------------------------------------------
local function markers(): any
	if markersMod == false or markersMod == nil then
		local m = lazy("UI", "MapMarkers")
		markersMod = if m and m.set and m.clear then m else nil
		if markersMod then
			markersDirty = true
		end
	end
	return markersMod
end

-- Is this person here for this player? (Missions.Rules.personShown: THE BOSS only once every arc is complete)
local function personShown(npc: string): boolean
	local a = active
	return Rules.personShown(npc, record.done, if a then a.id else nil)
end
MissionController.personShown = personShown -- (NpcController: who to build and give a talk prompt)

-- s until a repeat of mission id can start, from the last "state" (counted down here); 0 = ready
local function readyLeft(id: string): number
	local r = record.ready[id]
	if type(r) ~= "number" then
		return 0
	end
	return math.max(0, r - (os.clock() - record.readyAt))
end

-- Who has a quest the player can start now (Rules.offers: { [person] = mission id }): the "!" over their heads
-- (NpcController) and their colour on the maps (MinimapPOI, the markers' icons). Nothing before the first "state" (the
-- saved clears aren't known yet). The running quest's giver: not for that quest.
local function offers(): { [string]: string }
	if not record.seen then
		return {}
	end
	local a = active
	return Rules.offers(record.done, readyLeft, if a then a.id else nil)
end
MissionController.offers = offers

local function personIcon(npc: string): string
	if npc == "boss" then -- THE BOSS has his own marker (MAP's MapIcons "boss") once MAP draws it
		local MapIcons = lazy("UI", "MapIcons")
		if MapIcons and MapIcons.has and MapIcons.has("boss") then
			return "boss"
		end
	end
	if offers()[npc] then
		return "talkOffer"
	end
	local givesAny, allDone = false, true
	for _, id in Config.Order do
		local m = Config.Missions[id]
		if m.giver == npc then
			givesAny = true
			if (record.done[id] or 0) <= 0 then
				allDone = false
			end
		end
	end
	if givesAny and allDone then
		return "talkDone"
	end
	return "talk"
end
MissionController.personIcon = personIcon -- (tests: the map marker a person gets for the last "state")

local function targetIcon(kind: string): string
	return if kind == "tokens" then "token" elseif kind == "rings" then "ring" elseif kind == "reach" then "zone" else "target"
end

local function setMarker(MM: any, id: string, m: any)
	markerIds[id] = true
	pcall(MM.set, id, m)
end

local function refreshMarkers()
	local MM = markers()
	local p = loadPlaces()
	if not MM or not p then
		return
	end
	markersDirty = false
	for npc in Config.People do
		local pos = spotPos(npc)
		if pos and personShown(npc) then
			setMarker(MM, "npc_" .. npc, { pos = pos, icon = personIcon(npc), color = Config.People[npc].color, z = 2 })
		elseif markerIds["npc_" .. npc] then
			markerIds["npc_" .. npc] = nil -- (THE BOSS before his meeting: no marker)
			pcall(MM.clear, "npc_" .. npc)
		end
	end
	for _, id in Config.Order do
		local m = Config.Missions[id]
		local course = m.course and p.Courses[m.course]
		if course then
			local at = if typeof(course.start) == "CFrame" then course.start.Position elseif course.points and course.points[1] then course.points[1] else nil
			if at then
				local icon = if m.kind == "rings" then "ring" elseif course.finish then "sky" else "token"
				setMarker(MM, m.course, { pos = at, icon = icon, color = CYAN, z = 1 })
			end
		end
	end
end

local function refreshTarget()
	local MM = markers()
	if not MM then
		return
	end
	local a = active
	local b = body()
	local pos = nextObjective(b and b.Position or nil)
	if a and pos then
		setMarker(MM, "target", { pos = pos, icon = targetIcon(a.kind), color = CYAN, pinned = true, pulse = true, z = 10 })
	elseif markerIds.target then
		markerIds.target = nil
		pcall(MM.clear, "target")
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The game's own ping to a person (by = AUTO_BY), now only the join ping below and a pingGiver mission's clear (giverPing:
-- CRUSHER's, back to BIG RAY). (Until 2026-11-07 a clear also moved the ping to the next quest's giver, Rules.nextAfter;
-- user, 2026-11-07: "after a quest dont ping the next quest area".) Set only over an empty ping: never over the player's
-- own. Cleared by MapPing on arrival, by this when the player is by that person or (the join ping) their mission is no
-- longer on offer, and when the player starts that person's quest (giverPing's: any quest).
---------------------------------------------------------------------------------------------------------------------
local AUTO_BY = "mission"
local AUTO_NEAR = 45 -- studs flat from the person: "by them" (MapPing's own arrival is 40)
local AUTO_UP = 30 -- ...and within this up / down (the Sky Deck is 300 up)
local autoNpc: string? = nil
local autoGiver = false -- (2026-11-07) the ping is a pingGiver clear's (giverPing): it stays while they have nothing on offer

local function byThem(at: Vector3?): boolean
	local b = body()
	if not b or not at then
		return false
	end
	local p = b.Position
	return Vector2.new(p.X - at.X, p.Z - at.Z).Magnitude < AUTO_NEAR and math.abs(p.Y - at.Y) < AUTO_UP
end

local function pingAPI(): any
	local MM = markers()
	return if MM and MM.setWaypoint and MM.waypoint and MM.waypointBy then MM else nil
end

local function ourPing(MM: any): boolean
	return MM.waypoint() ~= nil and MM.waypointBy() == AUTO_BY
end

local function clearAutoPing()
	local MM = pingAPI()
	if MM and ourPing(MM) then
		pcall(MM.setWaypoint, nil)
	end
	autoNpc = nil
	autoGiver = false
end

local function offering(npc: string): boolean
	return offers()[npc] ~= nil
end

local function checkAutoPing()
	local npc = autoNpc
	if not npc then
		return
	end
	local MM = pingAPI()
	if not MM or not ourPing(MM) then
		autoNpc = nil -- arrived (MapPing cleared it) or the player put their own ping down
		autoGiver = false
		return
	end
	-- (a pingGiver clear's ping stays while that person has nothing on offer: their thanks wait there)
	if byThem(spotPos(npc)) or (not autoGiver and not offering(npc)) then
		clearAutoPing()
	end
end
MissionController.autoPingState = function(): any -- (tests)
	return { npc = autoNpc, by = AUTO_BY, giver = autoGiver }
end

-- The join ping (2026-11-07, the user: "Whenever you complete the story mission for the npc and it's still on cooldown, it will
-- point you to the next NPC. However, if you rejoin, then it will point you still to the very first NPC"): the auto-ping
-- followed a clear in this session only, so a rejoin had none. The first "state" (the saved clears: MissionService's
-- sendState when the profile loads) puts the ping on Rules.nextStory's giver (a cleared mission on its cooldown counts as
-- cleared): the person a clear would have pinged (since the arcs, 2026-11-07: the next quest of an arc under way, else THE
-- BOSS once every arc is done and he was never beaten; a fresh player, or no arc under way: none, the "!" guide). Once, only
-- over an empty ping, with no mission running, out in the world (ClientMode Driving / OnFoot) and past the tutorial (retried
-- by the 0.5 s loop until then). Nothing once THE BOSS was beaten, nothing when standing by them. (A Studio test starts
-- every join from a new profile: DataService "session".)
local joinPing = false -- the first "state" came: the next giver's ping goes down as soon as it can
local function tryJoinPing()
	if not joinPing then
		return
	end
	local mode = player:GetAttribute("ClientMode")
	if active or player:GetAttribute("TutorialActive") == true or (mode ~= "Driving" and mode ~= "OnFoot") then
		return -- (not yet)
	end
	local MM = pingAPI()
	if not MM or not loadPlaces() then
		return
	end
	joinPing = false
	if MM.waypoint() ~= nil then
		return -- (a ping is down already: the player's own, or the game's)
	end
	local npc = Rules.nextStory(record.done)
	if not npc or not personShown(npc) then
		return
	end
	local at = spotPos(npc)
	if not at or byThem(at) then
		return
	end
	pcall(MM.setWaypoint, at, true, AUTO_BY)
	autoNpc = npc
	autoGiver = false
end
MissionController.joinPingCheck = tryJoinPing -- (tests: what the 0.5 s loop runs)

-- A pingGiver mission's clear (Config `pingGiver`: CRUSHER; 2026-11-07, the user: "once you beat crusher add ping to his npc
-- again"): the ping back on its giver as the join ping puts it (MAP's waypoint on their spot, by AUTO_BY: the world ping,
-- its arrow and the maps' pin), on every clear; only over an empty ping (never over the player's own), never when they're
-- by that person already. It goes on arrival (MapPing), by them (checkAutoPing), when the player puts their own ping down,
-- or when any quest starts (the "start" handler); unlike the join ping it stays while that person has nothing on offer
-- (their thanks still wait there). Every other clear puts no ping down (the user's "after a quest dont ping the next
-- quest area"). true = it went down.
local function giverPing(npc: string): boolean
	local MM = pingAPI()
	if not MM or not loadPlaces() or MM.waypoint() ~= nil or not personShown(npc) then
		return false
	end
	local at = spotPos(npc)
	if not at or byThem(at) then
		return false
	end
	pcall(MM.setWaypoint, at, true, AUTO_BY)
	autoNpc = npc
	autoGiver = true
	return true
end
MissionController.joinPingState = function(): any -- (tests)
	return { pending = joinPing }
end
MissionController.autoPingCheck = checkAutoPing -- (tests: what the 0.5 s loop runs)

---------------------------------------------------------------------------------------------------------------------
-- The quest's ping (user, 2026-11-06: "for first quest add a ping to the first diamond you need to collect", "ALso ping
-- where the player needs to go for all of these quests and then obviously remove the pin if the quest timer runs out"):
-- MAP's waypoint (UI/MapMarkers, exact = the real 3D point, by = QUEST_BY) on the active mission's current objective:
-- tokens / rings only the first one (Rules.multiPing; user, play test 2026-11-06: "make it so the ping only goes to the
-- first one then after thats collected keep it gone": once any is collected, nothing more for that quest; a course with
-- a Places `approach` (SKYLINE: on the tower, the top of its east wall) pings that first, then its first token once the
-- run is armed (FlyFloor) or the player is up at it: approachCheck; user: "make the ping for the climbing building be
-- on that building you have to climb first then ping the first platform"), talk
-- (and a DELIVER to a person) the person's spot, reach (and a DELIVER to a zone) the zone's centre; an ESCAPE has no
-- place, so none. A new objective (the quest starting, a token or ring taken) puts it down over whatever ping is down;
-- the same objective never puts it back (the player's own ping stays until the next objective; MapPing's arrival
-- clear stays). TIME'S UP / MISSION FAILED / caught / quit: cleared if it's still ours; MISSION COMPLETE: cleared.
---------------------------------------------------------------------------------------------------------------------
local QUEST_BY = "quest"
local questKey: string? = nil -- the objective the quest's ping was last put on

-- An approach course (SKYLINE): its ping moves from the approach (on the tower) to the first token once the run is
-- armed (FlyFloor: they stood on its first real pad, the tower's roof; MissionService's) or the player is up at it
-- (Rules.Client.ApproachFlat / ApproachUp: MapPing's arrival box and a little more, so wherever MapPing's own arrival
-- clears the approach ping this moves on too). pos = the body's position (nil: read it). True = moved on just now.
local function approachCheck(a: Active, pos: Vector3?): boolean
	local at = a.pingAt
	if not at or a.approachDone then
		return false
	end
	local up = player:GetAttribute("FlyFloor") ~= nil
	if not up then
		local p = pos
		if not p then
			local b = body()
			p = if b then b.Position else nil
		end
		if p then
			local flat = Vector2.new(p.X - at.X, p.Z - at.Z).Magnitude
			up = flat < Rules.Client.ApproachFlat and math.abs(p.Y - at.Y) < Rules.Client.ApproachUp
		end
	end
	if up then
		a.approachDone = true
	end
	return up
end

-- (key, position) of the objective the quest's ping marks; nil when there is none
local function questObjective(): (string?, Vector3?)
	local a = active
	if not a then
		return nil, nil
	end
	approachCheck(a, nil)
	local key, pos, multi = Rules.multiPing(a.kind, a.points, a.count, a.pingSpent, a.pingAt, a.approachDone)
	if multi then
		return key, pos -- (a course: the first one only, until any is collected)
	elseif a.kind == "reach" then
		if a.zone then
			return "zone:" .. tostring(a.target), a.zone.cf.Position
		end
	elseif a.kind == "talk" then
		local p = a.target and spotPos(a.target)
		if p then
			return "talk:" .. tostring(a.target), p
		end
	end
	return nil, nil
end

local function questPingUp(MM: any?): boolean
	MM = MM or pingAPI()
	return MM ~= nil and MM.waypoint() ~= nil and MM.waypointBy() == QUEST_BY
end

-- force: the quest just started (its objective goes down even if the key matches the last quest's)
local function questPing(force: boolean?)
	local MM = pingAPI()
	if not MM then
		return
	end
	local key, pos = questObjective()
	if key == questKey and not force then
		return
	end
	questKey = key
	if key and pos then
		pcall(MM.setWaypoint, pos, true, QUEST_BY)
		autoNpc = nil -- (the next-giver ping, if any, is replaced)
		autoGiver = false
	elseif questPingUp(MM) then
		pcall(MM.setWaypoint, nil)
	end
end

local function clearQuestPing()
	questKey = nil
	local MM = pingAPI()
	if MM and questPingUp(MM) then
		pcall(MM.setWaypoint, nil)
	end
end
MissionController.questPingCheck = questPing -- (tests: what the 0.5 s loop runs)
MissionController.approachCheck = function(pos: Vector3?): boolean -- (tests: what the frame step runs; pos = the body)
	local a = active
	if a and a.pingAt and not a.approachDone and approachCheck(a, pos) then
		questPing()
		return true
	end
	return false
end
MissionController.questPingState = function(): any -- (tests)
	return { key = questKey, by = QUEST_BY }
end
-- the edge arrow's target: nothing while the quest's ping is up (MapPing's arrow is the guide then)
local function arrowFor(target: Vector3?): Vector3?
	if target and questPingUp() then
		return nil
	end
	return target
end
MissionController.arrowFor = arrowFor -- (tests)

---------------------------------------------------------------------------------------------------------------------
-- Edge arrow (screen edge; never the camera)
---------------------------------------------------------------------------------------------------------------------
local function buildArrow()
	local gui = Instance.new("ScreenGui")
	gui.Name = "MissionArrow"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 48
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = player:WaitForChild("PlayerGui")
	local holder = Instance.new("Frame")
	holder.Name = "Arrow"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Size = UDim2.fromOffset(46, 46)
	holder.Visible = false
	holder.Parent = gui
	-- a cyan disc with a darker cyan rim and a white chevron pointing right (Rotation turns it)
	local disc = Instance.new("Frame")
	disc.Name = "Disc"
	disc.BorderSizePixel = 0
	disc.BackgroundColor3 = CYAN
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	disc.Position = UDim2.fromScale(0.5, 0.5)
	disc.Size = UDim2.fromOffset(34, 34)
	disc.Parent = holder
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = disc
	local s = Instance.new("UIStroke")
	s.Color = CYAN_DEEP
	s.Thickness = 3
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	pcall(function()
		(s :: any).BorderStrokePosition = Enum.BorderStrokePosition.Center
	end)
	s.Parent = disc
	for _, b in { { -6, 45 }, { 6, -45 } } do
		local bar = Instance.new("Frame")
		bar.BorderSizePixel = 0
		bar.BackgroundColor3 = Color3.new(1, 1, 1)
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = UDim2.new(0.5, 2, 0.5, b[1] * 0.75)
		bar.Size = UDim2.fromOffset(15, 5)
		bar.Rotation = b[2]
		local bc = Instance.new("UICorner")
		bc.CornerRadius = UDim.new(1, 0)
		bc.Parent = bar
		bar.Parent = disc
	end
	arrowGui = gui
	arrow = holder
end

local function stepArrow(target: Vector3?)
	local a = arrow
	if not a then
		return
	end
	local cam = workspace.CurrentCamera
	local show = target ~= nil and cam ~= nil and player:GetAttribute("TalkActive") ~= true
		and (player:GetAttribute("ClientMode") == "Driving" or player:GetAttribute("ClientMode") == "OnFoot")
	if not show or not cam or not target then
		if a.Visible then
			a.Visible = false
		end
		return
	end
	local vp = cam.ViewportSize
	local sp, onScreen = cam:WorldToViewportPoint(target)
	local margin = 0.06
	if onScreen and sp.X > vp.X * margin and sp.X < vp.X * (1 - margin) and sp.Y > vp.Y * margin and sp.Y < vp.Y * (1 - margin) then
		if a.Visible then
			a.Visible = false
		end
		return
	end
	-- direction on screen (behind the camera: flipped)
	local rel = cam.CFrame:PointToObjectSpace(target)
	local dir = Vector2.new(rel.X, -rel.Y)
	if dir.Magnitude < 1e-3 then
		dir = Vector2.new(0, 1)
	end
	dir = dir.Unit
	local half = vp / 2
	local inset = half - Vector2.new(48, 48)
	local k = math.min(inset.X / math.max(1e-3, math.abs(dir.X)), inset.Y / math.max(1e-3, math.abs(dir.Y)))
	local p = half + dir * k
	a.Position = UDim2.fromOffset(p.X, p.Y)
	a.Rotation = math.deg(math.atan2(dir.Y, dir.X))
	if not a.Visible then
		a.Visible = true
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Per frame
---------------------------------------------------------------------------------------------------------------------
local function emit(kind: string, data: any)
	changedEvent:Fire(kind, data)
end

-- The ring streak's pitch (UI/RingStreak, one module and one streak shared with RingSoundController; required when first
-- needed: the UI folder's modules may load after the controllers)
local ringStreak: any = nil
local function streakPitch(now: number): number
	ringStreak = ringStreak or lazy("UI", "RingStreak")
	if ringStreak and ringStreak.pass then
		local ok, p = pcall(ringStreak.pass, now)
		if ok and type(p) == "number" then
			return p
		end
	end
	return 1
end

-- Does the park's RingSoundController sound a pass through a ring in the world on this client now? It does while you drive
-- your car (sitting in its DriverSeat) and the car isn't frozen: its own rule.
local function parkSounds(): boolean
	if not script.Parent:FindFirstChild("RingSoundController") then
		return false
	end
	local DC = lazy("Controllers", "DriveController")
	local car = DC and DC.getCar and DC.getCar()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	return car ~= nil and seat ~= nil and seat.Name == "DriverSeat" and seat:IsDescendantOf(car) and car:GetAttribute("Frozen") ~= true
end

-- A ring's sound (2026-11-07, user: "going through the rings should give you a sfx when going through each one"): the
-- ring sound (ProgressConfig.UISounds.ring) at the ring streak's pitch (UI/RingStreak; user: "make it pitch up if you get
-- more in a row up to a certain amount it stays at that pitch if going through rings fast enough"; it rose by the rings
-- heard until then), played the frame this client sees the car go through a ring (seen; the server's "ring" confirms it
-- ~0.1-0.3 s later), played there only if this client missed it. Rings in the world (OPENING NIGHT's): a pass seen while
-- you drive your car is the park's RingSoundController's sound (it saw the same pass): only marked heard here, one sound.
local function ringSound(a: Active, idx: number, now: number?, seen: boolean?)
	local heard = a.ringHeard or {}
	a.ringHeard = heard
	if heard[idx] then
		return
	end
	local t = now or os.clock()
	heard[idx] = t
	if seen and a.worldRings and parkSounds() then
		return
	end
	sound("ring", streakPitch(t))
end

local function predict(a: Active, p0: Vector3, p1: Vector3, inCar: boolean, clock: number)
	if a.kind == "rings" then
		-- any ring not passed yet (any order since 2026-11-07), on its own frame (rings in the world) or facing the next point
		local r = a.radius or Rules.ringRadius(nil)
		for i = 1, #a.points do
			if not a.got[i] and not (a.ringHeard and a.ringHeard[i]) and Rules.segCrossesRing(p0, p1, Rules.ringFrameAt(a.points, i, a.frames), r) then
				ringSound(a, i, clock, true)
			end
		end
		return
	end
	if a.kind ~= "tokens" then
		return
	end
	local r = Rules.pickupRadius(inCar)
	for i, p in a.points do
		if not a.got[i] and not a.predicted[i] and Rules.segHitsPoint(p0, p1, p, r) then
			a.predicted[i] = clock
			a.pingSpent = true
			hideToken(i, true)
			local n = a.count
			for _ in a.predicted do
				n += 1
			end
			sound("coin", 1.1 + 0.05 * math.min(n, 12))
			burstAt(p, 12)
			questPing() -- (the next token in order)
			emit("predict", { index = i })
		end
	end
end

-- the offers as one string (person=mission, sorted): what the 0.5 s loop compares to see them change by themselves
local lastOffers = ""
local function offersSig(): string
	local list = {}
	for npc, id in offers() do
		table.insert(list, npc .. "=" .. id)
	end
	table.sort(list)
	return table.concat(list, ",")
end
-- (tests: what the 0.5 s loop runs: true when the offers changed since the last look; then markers / maps refresh)
local function checkOffers(): boolean
	local sig = offersSig()
	if sig == lastOffers then
		return false
	end
	lastOffers = sig
	markersDirty = true
	emit("offers", nil)
	return true
end
MissionController.offersCheck = checkOffers

local lastSlow = 0
local function step(dt: number)
	local clock = os.clock()
	local a = active
	local b, inCar = body()
	local pos = b and b.Position or nil
	if a and pos then
		if prevPos and prevKey == b and (pos - prevPos).Magnitude <= Rules.Judge.MaxSpeed * math.max(dt, 1 / 30) + 1 then
			predict(a, prevPos, pos, inCar, clock)
		end
	end
	prevPos, prevKey = pos, b
	-- an approach course (SKYLINE): up at the approach, on the tower -> the ping moves on to the first token at once
	-- (MapPing clears the approach ping on arrival in these same frames)
	if a and a.pingAt and not a.approachDone and approachCheck(a, pos) then
		questPing()
	end
	if a then
		-- predictions the server never confirmed come back
		for i, at in a.predicted do
			if not a.got[i] and clock - at > Rules.Client.PredictHold then
				a.predicted[i] = nil
				hideToken(i, false)
			end
		end
		-- spin / bob the tokens in view
		local view = ViewCull.frame()
		local t = workspace:GetServerTimeNow()
		local parts, cfs = {}, {}
		for i, tk in tokens do
			if tk.gem.Parent then
				local p = a.points[i]
				if ViewCull.visible(view, p, HALO) and (not pos or (p - pos).Magnitude < Rules.Client.DrawWithin) then
					local y = p.Y + math.sin(t * BOB_RATE + tk.phase) * BOB
					local spin = (t * SPIN + tk.phase) % (2 * math.pi)
					parts[#parts + 1] = tk.gem
					cfs[#cfs + 1] = CFrame.new(p.X, y, p.Z) * CFrame.Angles(0, spin, 0) * CFrame.Angles(math.rad(45), 0, math.rad(35.26))
					if tk.halo then
						parts[#parts + 1] = tk.halo
						cfs[#cfs + 1] = CFrame.new(p.X, y, p.Z) * CFrame.Angles(0, -spin * 0.6, 0)
					end
				end
			end
		end
		if #parts > 0 then
			workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
	local target = nextObjective(pos)
	-- (the player's own map pin, the "ping", is MAP's: UI/MapPing guides it with its own 3D arrow, distance and world
	-- marker and clears it on arrival, since 2026-11-06; this edge arrow is the mission objective's only)
	if beacon then
		if target then
			local cf = CFrame.new(target + Vector3.new(0, BEACON_H / 2 + 6, 0)) * CFrame.Angles(0, 0, math.rad(90))
			if (beacon.Position - cf.Position).Magnitude > 0.5 then
				beacon.CFrame = cf
			end
		elseif beacon.Position.Y > -900 then
			beacon.CFrame = CFrame.new(0, -1000, 0)
		end
	end
	stepArrow(arrowFor(target))
	-- slower work: prompts, markers
	if clock - lastSlow >= 0.5 then
		lastSlow = clock
		local spots = workspace:FindFirstChild("MissionSpots")
		if spots then
			local range = Rules.talkRange(player:GetAttribute("ClientMode") == "Driving")
			for _, part in spots:GetChildren() do
				local prompt = part:FindFirstChildOfClass("ProximityPrompt")
				if prompt and prompt:GetAttribute("HeistTalk") and prompt.MaxActivationDistance ~= range then
					prompt.MaxActivationDistance = range
				end
			end
		end
		checkOffers() -- (a cooldown running out, THE BOSS's 24 h: the "!" and the maps' colours follow)
		if markersDirty or markersMod == nil then
			refreshMarkers()
		end
		refreshTarget()
		checkAutoPing()
		tryJoinPing()
		questPing()
		if not places then
			loadPlaces()
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Server messages
---------------------------------------------------------------------------------------------------------------------
local function onMission(kind: string, data: any)
	if type(data) ~= "table" then
		return
	end
	if kind == "start" then
		local m = Config.Missions[data.id]
		if not m then
			return
		end
		local pts = {}
		if type(data.points) == "table" then
			for i, p in data.points do
				if typeof(p) == "Vector3" then
					pts[i] = p
				end
			end
		end
		-- (rings in the world, Places v18: each ring's own frame, one for each point; else none)
		local frames: { CFrame }? = nil
		if type(data.frames) == "table" and #pts > 0 and #data.frames == #pts then
			local fs: { CFrame } = {}
			local n = 0
			for i = 1, #pts do
				local f = data.frames[i]
				if typeof(f) == "CFrame" then
					fs[i] = f
					n += 1
				end
			end
			if n == #pts then
				frames = fs
			end
		end
		local a: Active = {
			id = data.id, kind = data.kind or Rules.drawKind(data.id) or m.kind, points = pts, got = {}, predicted = {}, pingSpent = false, count = tonumber(data.count) or 0, -- (SKYDIVE 3 2026-11-26: a start sent again may carry the count so far)
			pingAt = if typeof(data.pingAt) == "Vector3" then data.pingAt else nil, approachDone = false,
			goal = tonumber(data.goal) or #pts, ring = tonumber(data.ring) or 1, ends = data.ends, finish = data.finish,
			zone = nil, target = data.target, radius = tonumber(data.radius) or Rules.ringRadius(nil),
			frames = frames, worldRings = data.worldRings == true,
			chase = if type(data.chase) == "table" then data.chase else nil,
			pads = Rules.runPads(data.id, loadPlaces()),
		}
		joinPing = false -- (a quest's own ping from now on)
		if a.kind == "reach" then
			local p = loadPlaces()
			a.zone = p and m.zone and p.Zones[m.zone] or nil
		end
		active = a
		if autoNpc and (m.giver == autoNpc or autoGiver) then
			clearAutoPing() -- talked to them: the ping did its job (a pingGiver clear's ping: any quest starting)
		end
		questPing(true) -- the quest's ping on its first objective, over whatever ping is down
		buildVisuals()
		startSound()
		markersDirty = true
		emit("start", data)
	elseif kind == "got" then
		local a = active
		if a and a.id == data.id and type(data.index) == "number" then
			if not a.predicted[data.index] then
				-- the server saw it first (lag, or the car clipped it on a frame we skipped): the same feel now
				local p = a.points[data.index]
				if p then
					sound("coin", 1.1 + 0.05 * math.min(a.count + 1, 12))
					burstAt(p, 12)
				end
			end
			a.got[data.index] = true
			a.pingSpent = true
			a.predicted[data.index] = nil
			a.count = tonumber(data.got) or a.count + 1
			hideToken(data.index, true)
			local all = true
			for i in a.points do
				if not a.got[i] then
					all = false
					break
				end
			end
			if all and boxPart then
				boxPart.Transparency = 0
			end
			questPing()
			emit("got", data)
		end
	elseif kind == "ring" then
		local a = active
		if a and a.id == data.id then
			local idx = tonumber(data.index) or a.ring
			local part = rings[idx]
			if part then
				rings[idx] = nil
				burstAt(part.Position, 16)
				for _, g in part:GetChildren() do
					local disc = g:FindFirstChild("Disc")
					local s = disc and disc:FindFirstChild("Stroke")
					if s then
						TweenService:Create(s, TweenInfo.new(0.35), { Transparency = 1 }):Play()
					end
				end
				task.delay(0.4, function()
					part:Destroy()
				end)
			elseif a.worldRings and a.points[idx] then
				burstAt(a.points[idx], 16) -- (a ring in the world, OPENING NIGHT's: its sparkles; the ring itself stays)
			end
			a.ring = idx + 1
			a.got[idx] = true -- (any order since 2026-11-07: which rings are passed)
			a.pingSpent = true
			a.count = tonumber(data.got) or a.count + 1
			ringSound(a, idx, nil, false) -- (nothing if this client already heard it as the car went through)
			questPing() -- (spent: nothing more for a course)
			refreshRings()
			emit("ring", data)
		end
	elseif kind == "complete" or kind == "fail" or kind == "quit" then
		local a = active
		if a and a.id == data.id then
			if kind == "complete" then
				-- (rings in the world, any order: at the ring passed last)
				local last = if a.worldRings then a.points[a.ring - 1] else nil
				burstAt(last or a.points[#a.points] or (prevPos or Vector3.zero), 24)
			end
			active = nil
			clearQuestPing() -- (complete, failed or quit: gone)
			clearVisuals()
			refreshTarget()
		end
		if kind == "complete" and type(data.id) == "string" and Config.Missions[data.id] then
			-- (the server's "state" follows this message: count it done now so the next mission reads as open)
			record.done[data.id] = math.max(record.done[data.id] or 0, 1)
			-- no ping to the next quest's giver any more (2026-11-07, user: "after a quest dont ping the next quest area"):
			-- the "!" over people and their colour on the map show where to go; but a pingGiver mission's clear puts the ping
			-- back on its own giver (CRUSHER: BIG RAY; the user: "once you beat crusher add ping to his npc again")
			local m = Config.Missions[data.id]
			if m.pingGiver == true and type(m.giver) == "string" then
				giverPing(m.giver)
			end
		end
		-- (a quest's completion sound plays with its MISSION COMPLETE banner: MissionHud, 2026-11-07)
		if kind == "fail" then
			sound("error", 1)
		end
		markersDirty = true
		emit(kind, data)
	elseif kind == "arrived" then
		-- a DELIVER reached its person: MissionService ended the quest's chase; the talk with them starts by itself
		-- (their `arrive` lines, which complete it). Heat may still read the chase for a moment: retried.
		local a = active
		if a and a.id == data.id then
			a.ends = nil
			a.chase = nil
		end
		local npc = data.target
		if type(npc) == "string" then
			task.spawn(function()
				local t0 = os.clock()
				while os.clock() - t0 < ARRIVE_TRY do
					local cur = active
					if not cur or cur.id ~= data.id then
						return
					end
					local TC = lazy("Controllers", "TalkController")
					if TC and TC.active and TC.active() then
						return
					end
					if TC and TC.start and (tonumber(player:GetAttribute("Heat")) or 0) <= 0 then
						local ok, began = pcall(TC.start, npc)
						if ok and began then
							return
						end
					end
					task.wait(0.15)
				end
			end)
		end
		markersDirty = true
		emit("arrived", data)
	elseif kind == "fall" then
		-- a fall off a sky run (MissionService, Rules.Fall): "out" = the screen fades to black while the server puts
		-- the car back on the checkpoint pad, "in" = it's there (MissionHud draws the fade); no swept prediction
		-- across the jump
		prevPos, prevKey = nil, nil
		emit("fall", data)
	elseif kind == "state" then
		record.done = if type(data.done) == "table" then data.done else {}
		record.ready = if type(data.ready) == "table" then data.ready else {}
		record.readyAt = os.clock()
		markersDirty = true
		if not record.seen then
			record.seen = true -- (the first: the profile's saved clears) -> the join ping
			joinPing = true
			tryJoinPing()
		end
		emit("state", data)
	end
end
MissionController.debugMessage = onMission -- (previews / tests)

---------------------------------------------------------------------------------------------------------------------
-- The jets' landing refill (Rules.JetRefill): DriveController asks on each landing
---------------------------------------------------------------------------------------------------------------------
local landParams = RaycastParams.new()
landParams.FilterType = Enum.RaycastFilterType.Exclude
-- the part straight under `at` within len studs (the player's character, every car, the talk anchors and our own visuals
-- ignored), nil = none / terrain
local function partUnder(at: Vector3, len: number): BasePart?
	local ignore: { Instance } = {}
	if player.Character then
		table.insert(ignore, player.Character)
	end
	for _, name in { "Cars", "MissionSpots", "MissionLocal" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(ignore, f)
		end
	end
	pcall(function()
		landParams.FilterDescendantsInstances = ignore
	end)
	local ok, r = pcall(function()
		return workspace:Raycast(at, Vector3.new(0, -len, 0), landParams)
	end)
	if not ok then
		return nil
	end
	local inst = r and r.Instance
	if inst and inst:IsA("BasePart") and not inst:IsA("Terrain") then
		return inst
	end
	return nil
end

-- a landing (the wheels down after `air` s in the air) with the car's centre at `pos`: refill? (JetRefill set by the server,
-- the car over one of the run's pads: its footprint + JetRefill.Pad, or a roof pad's whole roof part)
local climbCache: any = { id = nil, roofParts = nil } -- (a climb armed by an offer: its roof parts once found)
local function landingRefill(pos: Vector3, air: number): boolean
	local a: any = active
	local J = Rules.JetRefill
	local pads = a and a.pads
	if not a and record.seen then
		-- (2026-11-07) no quest running: a climb armed by an offer (Rules.offerClimb: THE BOSS's / SKYE's "!"; MissionService
		-- sets JetRefill near it; two armed at once: the one nearest the landing, as the server picks it)
		local cid, c = Rules.offerClimb(loadPlaces(), record.done, readyLeft, nil, pos)
		if cid and c then
			if climbCache.id ~= cid then
				climbCache = { id = cid, roofParts = nil }
			end
			a, pads = climbCache, c.pads
		end
	end
	if not a or not pads or air < J.MinAir or player:GetAttribute("JetRefill") ~= true then
		return false
	end
	for _, pad in pads do
		if Rules.onPad(pad, pos, J.Pad) then
			return true
		end
	end
	local under: BasePart? = nil
	for i, pad in pads do
		if pad.roof == true and typeof(pad.cf) == "CFrame" then
			local roofs: { [number]: BasePart } = a.roofParts or {}
			a.roofParts = roofs
			if not roofs[i] then
				local found = partUnder(pad.cf.Position + Vector3.new(0, 3, 0), 6) -- (MissionService's roofPartsFor)
				if found then
					roofs[i] = found
				end
			end
			local roof = roofs[i]
			if roof then
				under = under or partUnder(pos, Rules.Fall.Stand + 0.5)
				if under == roof then
					return true
				end
			end
		end
	end
	return false
end
MissionController.landingRefill = landingRefill -- (tests)

-- For MissionHud and tests.
function MissionController.state(): any
	local a = active
	return {
		active = a and {
			id = a.id, kind = a.kind, count = a.count, goal = a.goal, ends = a.ends, target = a.target, ring = a.ring,
			chase = a.chase,
		} or nil,
		done = record.done,
		ready = record.ready,
	}
end

function MissionController:Init() end

function MissionController:Start()
	Net.listen("Mission", function(kind: string, data: any)
		local ok, err = pcall(onMission, kind, data)
		if not ok then
			warn("[MissionController]", err)
		end
	end)
	buildArrow()
	ensureFolder()
	-- the jets' landing refill (Rules.JetRefill): DriveController asks us on each landing
	local DC = lazy("Controllers", "DriveController")
	if DC then
		DC.landingRefill = landingRefill
	end
	MissionsFolder.ChildAdded:Connect(function(c)
		if c.Name == "Places" then
			places = nil
			task.defer(loadPlaces)
		end
	end)
	RunService.RenderStepped:Connect(function(dt)
		local ok, err = pcall(step, dt)
		if not ok then
			warn("[MissionController]", err)
		end
	end)
end

return MissionController
