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
--     it; complete clears it, then the next-giver jump (not to the person just talked to: "complete" `here`).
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
	chase: any?, -- a chase quest: { kind = "escape" | "deliver", need?, from? } (the "start" message)
}
local active: Active? = nil
local ARRIVE_TRY = 3 -- s: "arrived" keeps trying to start the talk with the person
local record = { done = {} :: { [string]: number }, ready = {} :: { [string]: number }, readyAt = 0 }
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
		places = { Spots = raw.Spots or {}, Courses = raw.Courses or {}, Zones = raw.Zones or {} }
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
	if not a or a.kind ~= "rings" then
		return
	end
	local f = ensureFolder()
	for i, part in rings do
		if i < a.ring or i >= a.ring + Rules.Client.RingsAhead then
			part:Destroy()
			rings[i] = nil
		end
	end
	for i = a.ring, math.min(#a.points, a.ring + Rules.Client.RingsAhead - 1) do
		local part = rings[i]
		if not part then
			local r = a.radius
			local outer = (r + 1.5) * 2
			local cf = Rules.ringFrame(a.points, i) * CFrame.Angles(0, math.rad(90), 0) -- the cylinder's X axis onto the ring's normal
			local newPart = visualPart({ Name = "Ring" .. i, Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, outer, outer), Transparency = 1, CFrame = cf })
			ringFaces(newPart, CYAN, 2.4, 0.9)
			newPart.Parent = f
			rings[i] = newPart
			part = newPart
		end
		if i == a.ring then
			tintRing(part :: BasePart, CYAN, 0.88, 0)
		else
			tintRing(part :: BasePart, RING_DIM, 0.96, 0.45)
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
		return a.points[a.ring] or (if a.finish then a.finish.cf.Position else nil)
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

-- Is this person here for this player? (Missions.Rules.personShown: THE BOSS only from his meeting on)
local function personShown(npc: string): boolean
	local a = active
	return Rules.personShown(npc, record.done, if a then a.id else nil)
end
MissionController.personShown = personShown -- (NpcController: who to build and give a talk prompt)

local function personIcon(npc: string): string
	if npc == "boss" then -- THE BOSS has his own marker (MAP's MapIcons "boss") once MAP draws it
		local MapIcons = lazy("UI", "MapIcons")
		if MapIcons and MapIcons.has and MapIcons.has("boss") then
			return "boss"
		end
	end
	local givesAny, open, allDone = false, false, true
	for _, id in Config.Order do
		local m = Config.Missions[id]
		if m.giver == npc then
			givesAny = true
			local n = record.done[id] or 0
			if n <= 0 then
				allDone = false
				if not m.after or (record.done[m.after] or 0) > 0 then
					open = true
				end
			end
		end
	end
	if open then
		return "talkOffer"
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
-- Auto-ping (user, play test 2026-11-06: "after i finished the 1st task where do i go", then "Yes, auto-ping them"):
-- when a mission completes and that opens the next story mission (Config.Order, `after` = the one just done, not
-- done yet), the ping (MAP's waypoint, UI/MapMarkers) jumps to that mission's giver, at their spot, so MAP's ping
-- guide (UI/MapPing: the arrow + metres at the bottom centre, the world pin) leads there. Set with by = AUTO_BY, and only
-- over an empty ping or one set by AUTO_BY: never over the player's own. Cleared by MapPing on arrival, by this
-- when the player is by that person or their mission is no longer on offer. Nothing after GETAWAY (no mission
-- after it), nothing when the next one is already done (a repeat), nothing when the player already stands there.
---------------------------------------------------------------------------------------------------------------------
local AUTO_BY = "mission"
local AUTO_NEAR = 45 -- studs flat from the person: "by them" (MapPing's own arrival is 40)
local AUTO_UP = 30 -- ...and within this up / down (the Sky Deck is 300 up)
local autoNpc: string? = nil

-- The giver (and id) of the mission that completing doneId opens, if it isn't done yet.
local function nextOffer(doneId: string): (string?, string?)
	for _, id in Config.Order do
		local m = Config.Missions[id]
		if m.after == doneId and id ~= doneId and (record.done[id] or 0) <= 0 then
			return m.giver, id
		end
	end
	return nil, nil
end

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
end

-- here: the person the player was talking to as it cleared ("complete" `here`): their offer is in that talk
local function autoPing(doneId: string, here: string?)
	local MM = pingAPI()
	if not MM then
		return
	end
	local npc = nextOffer(doneId)
	if not npc then
		return
	end
	if here and npc == here then
		clearAutoPing() -- (one conversation: the next mission is offered right there)
		return
	end
	if MM.waypoint() ~= nil and not ourPing(MM) then
		return -- the player's own ping: never replaced
	end
	local at = spotPos(npc)
	if not at then
		return
	end
	if byThem(at) then
		clearAutoPing() -- already standing by them (THE ENGINEER ends at NOVA, who gives CLOUD RINGS)
		return
	end
	pcall(MM.setWaypoint, at, true, AUTO_BY)
	autoNpc = npc
end

local function offering(npc: string): boolean
	for _, id in Config.Order do
		local m = Config.Missions[id]
		if m.giver == npc and (record.done[id] or 0) <= 0 and (not m.after or (record.done[m.after] or 0) > 0) then
			return true
		end
	end
	return false
end

local function checkAutoPing()
	local npc = autoNpc
	if not npc then
		return
	end
	local MM = pingAPI()
	if not MM or not ourPing(MM) then
		autoNpc = nil -- arrived (MapPing cleared it) or the player put their own ping down
		return
	end
	if byThem(spotPos(npc)) or not offering(npc) then
		clearAutoPing()
	end
end
MissionController.autoPingState = function(): any -- (tests)
	return { npc = autoNpc, by = AUTO_BY }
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
-- clear stays). TIME'S UP / MISSION FAILED / caught / quit: cleared if it's still ours; MISSION COMPLETE: cleared,
-- then the next-giver jump (autoPing).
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

local function predict(a: Active, p0: Vector3, p1: Vector3, inCar: boolean, clock: number)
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
		if markersDirty or markersMod == nil then
			refreshMarkers()
		end
		refreshTarget()
		checkAutoPing()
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
		local a: Active = {
			id = data.id, kind = data.kind or Rules.drawKind(data.id) or m.kind, points = pts, got = {}, predicted = {}, pingSpent = false, count = 0,
			pingAt = if typeof(data.pingAt) == "Vector3" then data.pingAt else nil, approachDone = false,
			goal = tonumber(data.goal) or #pts, ring = tonumber(data.ring) or 1, ends = data.ends, finish = data.finish,
			zone = nil, target = data.target, radius = tonumber(data.radius) or Rules.ringRadius(nil),
			chase = if type(data.chase) == "table" then data.chase else nil,
		}
		if a.kind == "reach" then
			local p = loadPlaces()
			a.zone = p and m.zone and p.Zones[m.zone] or nil
		end
		active = a
		if autoNpc and m.giver == autoNpc then
			clearAutoPing() -- talked to them: the ping did its job
		end
		questPing(true) -- the quest's ping on its first objective, over whatever ping is down
		buildVisuals()
		sound("confirm", 1)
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
			end
			a.ring = idx + 1
			a.pingSpent = true
			a.count = tonumber(data.got) or a.count + 1
			sound("confirm", 1 + 0.04 * a.count)
			questPing() -- (the next ring)
			refreshRings()
			emit("ring", data)
		end
	elseif kind == "complete" or kind == "fail" or kind == "quit" then
		local a = active
		if a and a.id == data.id then
			if kind == "complete" then
				burstAt(a.points[#a.points] or (prevPos or Vector3.zero), 24)
			end
			active = nil
			clearQuestPing() -- (complete: the next-giver jump below; failed / quit: gone)
			clearVisuals()
			refreshTarget()
		end
		if kind == "complete" and type(data.id) == "string" and Config.Missions[data.id] then
			-- (the server's "state" follows this message: count it done now so the next mission reads as open)
			record.done[data.id] = math.max(record.done[data.id] or 0, 1)
			local ok, err = pcall(autoPing, data.id, if type(data.here) == "string" then data.here else nil)
			if not ok then
				warn("[MissionController] auto-ping", err)
			end
		end
		if kind == "complete" then
			sound("reward", 1)
		elseif kind == "fail" then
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
		emit("state", data)
	end
end
MissionController.debugMessage = onMission -- (previews / tests)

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
