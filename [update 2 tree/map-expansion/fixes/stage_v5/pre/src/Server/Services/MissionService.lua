--!strict
-- MissionService (heist copy, MISSION agent): the people you talk to and the missions they give.
-- Contract: heist/DESIGN.md. Data: Shared.Missions.Config (people, missions, lines), numbers and formulas:
-- Shared.Missions.Rules, where things are: Shared.Missions.Places (WORLD's; read at Start, re-read when it appears
-- or changes, missing ids never error).
--   * Talk anchors: one invisible anchored part per person's spot in workspace.MissionSpots (attribute Npc), collides
--     with characters only (group "HeistNpc"), with a Custom ProximityPrompt (attribute HeistTalk) that TALK draws.
--   * MissionTalk(npc) -> what the person says (offer / progress / arrive / done / hello) or why not (far, chase,
--     tutorial, busy). Arriving at a talk mission's target completes it here. An arrive or a thanks carries `next` =
--     that person's offer when one can start now (one conversation; st.offer is set for it).
--   * MissionAccept(id) / MissionQuit(): one active mission; accepting replaces it.
--   * The judge: Rules.Judge.Hz samples a second of each player with an active mission (car or character), swept
--     segments, so a car at 250 studs/s never skips a token; implausible jumps count for nothing.
--   * Rewards through DataService:addCash; profile field `missions = { done = {id = n}, last = {id = os.time},
--     best = {id = s} }` (FIELD_OWNERS row "missions" = "MissionService", sanitizer below).
--   * To the client: Net "Mission" (start / got / ring / complete / fail / quit / state) and player attributes
--     MissionId, MissionKind, MissionGot, MissionGoal, MissionEnds (server time), MissionTarget.
--   * Falls off a sky run (Rules.Fall): runs with pads (Places.Courses[id].pads, Places.Climbs) keep a checkpoint (the
--     furthest pad stood on; any-order runs, Rules.Fall.AnyOrder: the last one); a fall under the run, or into the
--     water, sends Net "Mission" "fall" { phase = "out" } (the client fades to black), puts the car / character on the
--     checkpoint pad, then "fall" { phase = "in" } (it fades back). A `ground` pad never arms a run. A `roof` pad's
--     whole roof part (found by a ray at its centre) counts as the pad: standing anywhere on it, never "the ground".
--   * FlyFloor (player attribute, a world Y): the checkpoint pad's top while a run with pads is armed and the player
--     is within its area (Rules.Fall.Leash); nil otherwise. The heist Arcade hook measures the FLY hover height from
--     it (above MaxHeight over the ground the jets only hover: over the floor they climb to the next pad).
--   * fullJets missions (Config): player attribute TutorialFly while active, so FLY never runs out (DriveController and
--     VehicleService skip the drain while it's set); cleared on complete / fail / quit / replaced / leave.
--   * The jets refill at once (Rules.JetRefill, 2026-11-07): a mission with run pads or rings sets the player attribute
--     JetRefill while active (the client refills both meters on each landing on a pad; VehicleService keeps its mirror full);
--     each ring passed and each fall's respawn onto the checkpoint pad call VehicleService:refillJets. Cleared like TutorialFly.
--   * Falls are friendlier since 2026-11-07 (Rules.Fall Grace / Rise): fallen for Grace s in a row, never while FLY is on,
--     BOOST climbs or the body rises.
--   * Rings that stand in the world (2026-11-07, Places v18 `frames` / `worldRings`: MS. VALE's OPENING NIGHT through the Sky
--     Park's own 10 rings): each ring judged on its own frame (Rules.ringFrameAt), both sent in "start" (the client draws
--     none and predicts on the same planes).
--   * Chase quests (Config `chase`: kinds "escape" and "deliver"; Missions.ChaseRules): the quest's own chase starts
--     Rules.Chase.StartDelay s after MissionAccept (ChaseService:startChase; ChaseService.override, a hook, gives it
--     the quest's cops by stage and car: MissionService.chaseOverride). ESCAPE counts its seconds (chased, moving
--     ChaseRules.Count.MinSpeed+ over the ground with SlowGrace, no officer on his way, not by a stunt piece for longer
--     than Count.StuntGrace) to `escape`: then the chase ends (ChaseService:setMode "None", fromProfile: no fine, the
--     empty pot dropped) and it's complete.
--     DELIVER to a person: arriving at them ends the chase (Net "Mission" "arrived"; the client starts the talk and
--     their `arrive` lines play, which completes it); to a zone: reaching it ends the chase and completes it.
--     Caught = failed "caught" (no fine: the table has none), and only once the arrest is locked in (arrestOf:
--     ArrestService:phase past "run": the car held at the door, the driver pulled out, cuffed; or the Cuffed attribute).
--     An officer still on his way only stops the count: driving off escapes him, as in any chase (2026-11-07, the user,
--     on LOSE THEM: "I got a something failed notification despite not being arrested yet": it failed as he set off).
--     However the quest ends, its chase ends with it (endQuestChase): an officer still on his way is called off
--     (ArrestService:cancel), then the chase (ChaseService:setMode "None", which it refuses during an arrest); a
--     locked-in arrest goes on and its catch ends it; anything left is ended on the next ticks (st.chaseLeft). Until
--     then a quest that ended while an officer ran left its chase on for good (the cops after the player, Heat stuck,
--     no talks, NO POLICE doing nothing: "this glitched the game"). The chase ending any other way (NO POLICE in the
--     picker: a ChaseService hook ends it) = quit "police". Player attributes while it runs: MissionChase (true),
--     MissionChaseKind, MissionCount / MissionNeed (escape, whole s), MissionPaused (escape: true while the count
--     stands still), MissionFrom (deliver: flat studs to the target at the start), MissionStage (0-based).
--   * Arcs (2026-11-07, Config `arc` / `unlock`, Missions.Rules.unlocked / arcsDone): every arc's first mission is open from
--     the start, inside an arc each needs the one before; THE BOSS (Config.People appears "arcs") is here, and his GETAWAY
--     open, once every arc is complete. His first talk is his meeting (GETAWAY's convo.intro "boss_meet", once a server
--     session) and then his offer, one conversation (the reply's `next`, as an arrive / thanks carries it).
--   * THE BOSS's badge (Config.BossBadgeId, 0 = none yet): a GETAWAY clear (Config `badge`) and the join of a player who has
--     cleared it before award it unless they own it (bossBadge: UserHasBadgeAsync first, pcalls, never on a Studio test).
--   * SKYDIVE 2026-11-22 (contract V): kind "skydive" (JETT's LEAP OF FAITH): Cloud Nine's rings from Shared/Skydive, drawn
--     by the client as a ring course in the world (base "rings"); Services/SkydiveService judges the dives and reports to
--     MissionService.skydiveEvent (rings; the islet landing clears it at `need` rings). JETT's first talk while the player has
--     no parachute is its sale (SkydiveConfig.Shop: a card with a price, its ACCEPT buys and starts his quest); a mission
--     marked `needs = "parachute"` can't start without it.
-- Missions keep running in a police chase; nobody can be TALKED to in a chase or during the tutorial.
-- Death fails the active mission ("died"); a car put away or called mid-mission is fine (tokens count on foot too;
-- the first sample after the switch starts a new path). Leaving drops the state.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PhysicsService = game:GetService("PhysicsService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local MissionsFolder = Shared:WaitForChild("Missions")
local Config = require(MissionsFolder:WaitForChild("Config"))
local Rules = require(MissionsFolder:WaitForChild("Rules"))
local ChaseRules = require(MissionsFolder:WaitForChild("ChaseRules"))

local MissionService = {}

local GROUP = "HeistNpc" -- the anchors' collision group: collides with "Characters" only
local BODY_GROUP = "HeistNpcBody" -- (2026-11-07) the people's bodies (NpcController, on each client): collides with nothing
local CHAR_GROUP = "Characters" -- CharacterService's on-foot group
-- (2026-11-07, user: "i can climb npc's i should not be able to climb npcs") 16 tall, 4.5 into the floor to 11.5 over it:
-- its centre stays 3.5 over the floor (the talk prompt's place and its distance), and its top is out of a jump's reach (a
-- character jumps 6.4 studs: JumpPower 50, gravity 196.2; from a 4-stud ledge beside it, 10.4). It was floor to 7: a jump off
-- anything a little higher than the floor landed on it, on the person's head.
local ANCHOR_SIZE = Vector3.new(2.4, 16, 2.4)
local ANCHOR_LIFT = 3.5 -- the anchor's centre over the spot (Places: cf = the floor under the feet)
local PROMPT_KEY = Enum.KeyCode.T
local PROMPT_PAD = Enum.KeyCode.ButtonL1 -- LB (E / X enter the car, Y calls it, D-pad right opens the world map)

type Active = {
	id: string,
	kind: string,
	points: { Vector3 },
	got: { [number]: boolean },
	count: number,
	goal: number,
	ring: number, -- rings: the last ring passed + 1 (any order since 2026-11-07: a.got holds which)
	lastRing: number?, -- rings: the ring passed last
	finish: any?, -- { cf, size } after the points
	zone: any?, -- reach: { cf, size }
	target: string?, -- talk: person id; reach: zone id
	ends: number?, -- server time
	started: number, -- os.clock
	radius: number?, -- rings: inner radius + slack
	frames: { CFrame }?, -- rings: each ring's own frame (Places `frames`: rings in the world); nil = facing the next point
	worldRings: boolean?, -- rings: they stand in the world (the client draws none)
	pads: { any }?, -- falls: the run's pads, in order (Rules.Fall)
	padFrom: number, -- the first pad that arms the respawn (2 on a climb: its first pad is the ground)
	cp: number, -- the checkpoint: the furthest pad stood on (0 = none yet: no respawn); "last" runs: the last one
	padOrder: string, -- "forward" (the furthest pad, list order) | "last" (any-order runs: Rules.Fall.AnyOrder)
	hasRoof: boolean, -- a pad with `roof = true` (its whole roof part counts as the pad)
	roofParts: { [number]: BasePart }?, -- pad index -> its roof part, once all are found (roofPartsFor)
	roofCount: number, -- roof parts found so far
	falling: boolean, -- a respawn is under way
	fallReady: number, -- os.clock: no new respawn before this
	fellAt: number?, -- os.clock: fallen (and not getting back up) since then, in a row (Rules.Fall.Grace)
	yLast: number?, -- the body's height at the last fall check (its climb rate: Rules.Fall.Rise)
	yAt: number?,
	climbTarget: Vector3?, -- a climb's talk target (the leash)
	base: string?, -- deliver: "talk" (a person) | "reach" (a zone); skydive: "rings" (drawn as a ring course) (SKYDIVE 2026-11-22)
	chase: ChaseRun?, -- a chase quest's own chase (Config `chase`)
	approach: Vector3?, -- SKYDIVE 2026-11-22: where the quest's ping goes first when no course gives one (the jump runway's end)
	pay: number?, -- STORES 2 2026-11-23: this run's own pay (a shop's getaway: by the things carried out); nil = the quest's reward
	carWait: boolean?, -- SKYDIVE 3 2026-11-26: a skydive landed on the islet with enough rings: it clears when the player drives their car
}
type ChaseRun = {
	spec: any, -- Config `chase` { from, to, every, grace }
	need: number, -- escape: s to count (0 for deliver)
	counted: number, -- escape: s counted so far
	clock: number, -- deliver: s chased so far (the stage clock)
	stage: number, -- 0-based ChaseRules stage (only goes up)
	on: boolean, -- ChaseService took the chase
	ended: boolean, -- over (escaped, arrived, or the mission ended)
	arrived: boolean, -- deliver to a person: reached them
	startAt: number, -- os.clock: the chase starts from here
	power: number, -- ChaseRules.power of the car (the Bar row)
	powerAt: number,
	tickAt: number?,
	lastPos: Vector3?, -- speed over the ground, sampled every ChaseRules.Count.Sample s
	lastAt: number,
	speed: number,
	slowAt: number?, -- os.clock it dropped under MinSpeed (nil = moving)
	from: number?, -- deliver: flat studs to the target at the start
	written: { [string]: any },
	stuntAt: number?, -- (2026-11-07) escape: os.clock it came by a stunt piece (nil = not by one): ChaseRules.Count.StuntGrace
	paused: boolean?, -- (2026-11-07) escape: the count stood still on the last tick (MissionPaused)
}
type State = {
	active: Active?,
	offer: { id: string, npc: string, at: number, extra: number? }?, -- extra: s more to accept a chained offer
	prev: Vector3?,
	prevAt: number,
	prevKey: any,
	justDone: { [string]: { id: string, at: number } },
	conns: { RBXScriptConnection },
	jets: boolean, -- we set TutorialFly for a fullJets mission
	floor: number?, -- the FlyFloor we set (nil = none)
	refill: boolean, -- we set JetRefill (Rules.JetRefill)
	intros: { [string]: boolean }, -- missions whose convo.intro played this session (THE BOSS's meeting: once)
	climb: Active?, -- (2026-11-07) a climb armed by an offer (Rules.offerClimb, climbStep): no quest runs
	climbId: string?,
	readySent: boolean?, -- (2026-11-07) the first "state" went (onPlayer's ready: the profile in)
	chaseLeft: string?, -- (2026-11-07) a quest over whose chase couldn't end yet (a locked-in arrest): chaseLeftStep ends it
}

local states: { [Player]: State } = {}
local services: { [string]: any } = {}
local places: any = { Spots = {}, Courses = {}, Zones = {}, Climbs = {} }
local placesModule: ModuleScript? = nil
local placesConn: RBXScriptConnection? = nil
local anchors: { [string]: BasePart } = {}
local folder: Folder? = nil
local started = false

local function svc(name: string): any
	local s = services[name]
	if s then
		return s
	end
	local m = script.Parent:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m)
	if ok and type(mod) == "table" then
		services[name] = mod
		return mod
	end
	return nil
end

local function serverNow(): number
	return workspace:GetServerTimeNow()
end

-- SKYDIVE 2026-11-22: Cloud Nine's skydive (Shared/SkydiveConfig, Shared/Skydive; Services/SkydiveService judges the dives):
-- the kind "skydive" (LEAP OF FAITH), JETT's parachute card. Required lazily: a place without them runs as before.
local skyMods: any = nil
local function sky(): (any, any)
	if skyMods == nil then
		local ok, cfg, rules = pcall(function()
			local c = Shared:FindFirstChild("SkydiveConfig")
			local r = Shared:FindFirstChild("Skydive")
			return if c then require(c) else nil, if r then require(r) else nil
		end)
		skyMods = if ok and cfg and rules then { cfg = cfg, rules = rules } else false
	end
	if skyMods then
		return skyMods.cfg, skyMods.rules
	end
	return nil, nil
end
local function notice(player: Player, key: string)
	pcall(function()
		require((script.Parent.Parent :: any).Lib.Notices).tell(player, key)
	end)
end

---------------------------------------------------------------------------------------------------------------------
-- Places (WORLD's data)
---------------------------------------------------------------------------------------------------------------------
-- An ordered pad list ({ cf, size } each); nil when there is none (no pads = no respawn).
local function cleanPads(raw: any): { any }?
	if type(raw) ~= "table" then
		return nil
	end
	local out = {}
	for _, pad in raw do
		if type(pad) == "table" and typeof(pad.cf) == "CFrame" and typeof(pad.size) == "Vector3" then
			-- (after: rings passed before it, a ring course's own order: it counts as reached once that many are passed)
			-- (ground: a map surface the run starts from; it never arms the run)
			table.insert(out, {
				cf = pad.cf, size = pad.size, after = if type(pad.after) == "number" then pad.after else nil,
				ground = pad.ground == true,
				roof = pad.roof == true, -- (the pad lies on one roof part: the whole part counts as the pad, roofPartsFor)
			})
		end
	end
	return if #out > 0 then out else nil
end

-- a ring course's own frames (Places v18 `frames`): one CFrame for each of its n points, else nil (its rings face the next
-- point, Rules.ringFrame)
local function cleanFrames(raw: any, n: number): { CFrame }?
	if type(raw) ~= "table" or n == 0 or #raw ~= n then
		return nil
	end
	local out = {}
	for i = 1, n do
		if typeof(raw[i]) ~= "CFrame" then
			return nil
		end
		out[i] = raw[i]
	end
	return out
end

local function cleanPlaces(raw: any): any
	local out = { Spots = {}, Courses = {}, Zones = {}, Climbs = {} }
	if type(raw) ~= "table" then
		return out
	end
	for id, s in (if type(raw.Spots) == "table" then raw.Spots else {}) :: any do
		if type(id) == "string" and type(s) == "table" and typeof(s.cf) == "CFrame" then
			out.Spots[id] = s
		end
	end
	for id, c in (if type(raw.Courses) == "table" then raw.Courses else {}) :: any do
		if type(id) == "string" and type(c) == "table" and type(c.points) == "table" then
			local pts = {}
			for _, p in c.points do
				if typeof(p) == "Vector3" then
					table.insert(pts, p)
				end
			end
			local finish = nil
			if type(c.finish) == "table" and typeof(c.finish.cf) == "CFrame" and typeof(c.finish.size) == "Vector3" then
				finish = c.finish
			end
			out.Courses[id] = {
				kind = c.kind, start = c.start, points = pts, ringRadius = c.ringRadius, finish = finish, pads = cleanPads(c.pads),
				padOrder = if c.padOrder == "last" or c.padOrder == "forward" then c.padOrder else nil,
				approach = if typeof(c.approach) == "Vector3" then c.approach else nil, -- (where the quest's ping goes first)
				frames = cleanFrames(c.frames, #pts), -- (v18: each ring's own frame)
				worldRings = if c.worldRings == true then true else nil, -- (v18: the rings stand in the world)
			}
		end
	end
	for id, z in (if type(raw.Zones) == "table" then raw.Zones else {}) :: any do
		if type(id) == "string" and type(z) == "table" and typeof(z.cf) == "CFrame" and typeof(z.size) == "Vector3" then
			out.Zones[id] = z
		end
	end
	for id, c in (if type(raw.Climbs) == "table" then raw.Climbs else {}) :: any do
		if type(id) == "string" and type(c) == "table" and (type(c.missions) == "table" or type(c.people) == "table") then
			local pads = cleanPads(c.pads)
			local ms, people = {}, {}
			for _, mid in (if type(c.missions) == "table" then c.missions else {}) :: any do
				if type(mid) == "string" then
					ms[mid] = true
				end
			end
			-- (2026-11-07) `people`: armed by their offer while no quest runs (Rules.offerClimb, climbStep)
			for _, npc in (if type(c.people) == "table" then c.people else {}) :: any do
				if type(npc) == "string" and Config.People[npc] then
					table.insert(people, npc)
				end
			end
			if pads then
				out.Climbs[id] = { missions = ms, people = if #people > 0 then people else nil, pads = pads }
			end
		end
	end
	return out
end

-- (fresh = require a clone: a re-read after the module changed would otherwise return the cached first result)
local function readPlaces(fresh: boolean): any
	local m = MissionsFolder:FindFirstChild("Places")
	if not m or not m:IsA("ModuleScript") then
		return cleanPlaces(nil)
	end
	local target: ModuleScript = m
	local clone: ModuleScript? = nil
	if fresh then
		clone = m:Clone()
		clone.Parent = script -- (not under Missions: ChildAdded "Places" would re-trigger watchPlaces; gone right after)
		target = clone :: ModuleScript
	end
	local ok, raw = pcall(require, target)
	if clone then
		clone:Destroy()
	end
	if not ok then
		warn("[MissionService] Places failed to load:", raw)
		return cleanPlaces(nil)
	end
	return cleanPlaces(raw)
end

local function setupCollision()
	pcall(function()
		if not PhysicsService:IsCollisionGroupRegistered(GROUP) then
			PhysicsService:RegisterCollisionGroup(GROUP)
		end
	end)
	-- (2026-11-07) the people's bodies: a Humanoid keeps its torso parts CanCollide on, so each client puts every part of a
	-- person in this group (NpcController), which collides with nothing: nobody stands on, climbs or drives into a person
	pcall(function()
		if not PhysicsService:IsCollisionGroupRegistered(BODY_GROUP) then
			PhysicsService:RegisterCollisionGroup(BODY_GROUP)
		end
	end)
	pcall(function()
		for _, g in PhysicsService:GetRegisteredCollisionGroups() do
			PhysicsService:CollisionGroupSetCollidable(GROUP, g.name, g.name == CHAR_GROUP)
			PhysicsService:CollisionGroupSetCollidable(BODY_GROUP, g.name, false)
		end
	end)
end
MissionService.setupCollision = setupCollision -- (tests)

local function anchorFor(npc: string, spot: any): BasePart
	local p = anchors[npc]
	local cf = spot.cf * CFrame.new(0, ANCHOR_LIFT, 0)
	if p and p.Parent then
		if p.CFrame ~= cf then
			p.CFrame = cf
		end
		return p
	end
	local part = Instance.new("Part")
	part.Name = npc
	part.Size = ANCHOR_SIZE
	part.CFrame = cf
	part.Anchored = true
	part.Transparency = 1
	part.CanCollide = true
	part.CanTouch = false
	part.CanQuery = false -- (2026-11-07: no ray finds it: not a car's Stick / wall ride / landing, not a camera's)
	part.CastShadow = false
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.CollisionGroup = GROUP
	part:SetAttribute("Npc", npc)
	local person = Config.People[npc]
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Talk"
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt.MaxActivationDistance = Rules.talkRange(true) -- the client lowers it on foot (MissionController)
	prompt.KeyboardKeyCode = PROMPT_KEY
	prompt.GamepadKeyCode = PROMPT_PAD
	prompt.ActionText = "TALK"
	prompt.ObjectText = if person then person.name else npc
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
	prompt:SetAttribute("HeistTalk", true)
	prompt:SetAttribute("Npc", npc)
	prompt.Parent = part
	part.Parent = folder
	anchors[npc] = part
	return part
end

local function buildAnchors()
	if not folder then
		local f = workspace:FindFirstChild("MissionSpots")
		if not f then
			f = Instance.new("Folder")
			f.Name = "MissionSpots"
			f.Parent = workspace
		end
		folder = f :: Folder
	end
	local seen: { [string]: boolean } = {}
	for npc, person in Config.People do
		local spot = places.Spots[person.spot]
		if spot then
			anchorFor(npc, spot)
			seen[npc] = true
		end
	end
	for npc, p in anchors do
		if not seen[npc] then
			p:Destroy()
			anchors[npc] = nil
		end
	end
end

local function loadPlaces(fresh: boolean)
	places = readPlaces(fresh)
	if started then
		buildAnchors()
	end
end

local function watchPlaces()
	local m = MissionsFolder:FindFirstChild("Places")
	if m == placesModule then
		return
	end
	placesModule = m :: ModuleScript?
	if placesConn then
		placesConn:Disconnect()
		placesConn = nil
	end
	if m and m:IsA("ModuleScript") then
		placesConn = m.Changed:Connect(function(prop: string)
			if prop == "Source" then
				loadPlaces(true)
			end
		end)
	end
	loadPlaces(m ~= nil and started)
end

---------------------------------------------------------------------------------------------------------------------
-- Players
---------------------------------------------------------------------------------------------------------------------
local function stateOf(player: Player): State
	local st = states[player]
	if not st then
		st = { active = nil, offer = nil, prev = nil, prevAt = 0, prevKey = nil, justDone = {}, conns = {}, jets = false, floor = nil, refill = false, intros = {} }
		states[player] = st
	end
	return st :: State
end

-- What the server tracks: (part, inCar). The car while seated in a player car (workspace.Cars), else the root.
local function bodyOf(player: Player): (BasePart?, boolean)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not hum or hum.Health <= 0 then
		return nil, false
	end
	local seat = hum.SeatPart
	local cars = workspace:FindFirstChild("Cars")
	if seat and cars then
		local m: Instance? = seat
		while m and m.Parent ~= cars do
			m = m.Parent
		end
		if m and m:IsA("Model") and m.PrimaryPart then
			return m.PrimaryPart, true
		end
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root, false
	end
	return nil, false
end

-- profile.missions, made when missing (new players: sanitizers only run on stored profiles)
local function record(player: Player): any
	local DS = svc("DataService")
	local profile = DS and DS.get and DS:get(player)
	if not profile then
		return nil
	end
	local m = profile.missions
	if type(m) ~= "table" then
		m = { done = {}, last = {}, best = {} }
		profile.missions = m
	end
	m.done = if type(m.done) == "table" then m.done else {}
	m.last = if type(m.last) == "table" then m.last else {}
	m.best = if type(m.best) == "table" then m.best else {}
	return m
end

local function sendState(player: Player)
	local rec = record(player)
	local done, ready = {}, {}
	local now = os.time()
	if rec then
		for id, n in rec.done do
			done[id] = n
			ready[id] = Rules.cooldownLeft(rec.last[id], now, id)
		end
	end
	local st = states[player]
	Net.fire(player, "Mission", "state", { done = done, ready = ready, active = st and st.active and st.active.id or nil })
end

local function setAttrs(player: Player, a: Active?)
	player:SetAttribute("MissionId", a and a.id or nil)
	player:SetAttribute("MissionKind", a and (a.base or a.kind) or nil) -- (a DELIVER reads as its base: "talk" / "reach")
	player:SetAttribute("MissionGot", a and a.count or nil)
	player:SetAttribute("MissionGoal", a and a.goal or nil)
	player:SetAttribute("MissionEnds", a and a.ends or nil)
	player:SetAttribute("MissionTarget", a and a.target or nil)
	player:SetAttribute("MissionPay", a and a.pay or nil) -- STORES 2 2026-11-23: a run that carries its own pay (UI/MissionChaseBar shows it)
end

-- fullJets: FLY never runs out while the mission runs (TutorialFly is read by DriveController and VehicleService).
local function setJets(player: Player, st: State, on: boolean)
	if on then
		st.jets = true
		if player:GetAttribute("TutorialFly") ~= true then
			player:SetAttribute("TutorialFly", true)
		end
	elseif st.jets then
		st.jets = false
		if not player:GetAttribute("TutorialActive") then -- (the tutorial's own FLY step owns it then)
			player:SetAttribute("TutorialFly", nil)
		end
	end
end

-- FlyFloor: the checkpoint pad's top while armed and in the run's area (written only when it changes)
local function setFloor(player: Player, st: State, y: number?)
	if st.floor ~= y then
		st.floor = y
		player:SetAttribute("FlyFloor", y)
	end
end

-- JetRefill (Rules.JetRefill): BOOST and FLY refill at once on a quest with run pads or rings (the client on each landing on a
-- pad; VehicleService keeps its mirror full while it's set); written only when it changes
local function setRefill(player: Player, st: State, on: boolean)
	if st.refill ~= on then
		st.refill = on
		player:SetAttribute("JetRefill", if on then true else nil)
	end
end

-- (2026-11-07) a climb armed by an offer (climbStep) ends: its FlyFloor and JetRefill go
local function endClimb(player: Player, st: State)
	st.climb = nil
	st.climbId = nil
	setFloor(player, st, nil)
	setRefill(player, st, false)
end

-- both meters full now (a ring passed, a respawn onto the checkpoint pad): VehicleService:refillJets
local function refillJets(player: Player)
	local VS = svc("VehicleService")
	if VS and VS.refillJets then
		pcall(VS.refillJets, VS, player)
	end
end

-- A chase quest's player attributes (written only when they change; all nil once the chase is over)
local CHASE_ATTRS = { "MissionChase", "MissionChaseKind", "MissionCount", "MissionNeed", "MissionFrom", "MissionStage", "MissionPaused" }
local function chaseAttrs(player: Player, a: Active?)
	local c = a and a.chase
	local live = c ~= nil and not c.ended
	local vals: { [string]: any } = {}
	if live and a and c then
		vals.MissionChase = true
		vals.MissionChaseKind = a.kind
		vals.MissionStage = c.stage
		if a.kind == "escape" then
			vals.MissionCount = math.floor(c.counted)
			vals.MissionNeed = c.need
			vals.MissionPaused = if c.paused then true else nil -- (2026-11-07: the bar shows the count standing still)
		else
			vals.MissionFrom = c.from
		end
	end
	local w = if c then c.written else nil
	for _, name in CHASE_ATTRS do
		local v = vals[name]
		if not w or w[name] ~= v then
			if w then
				w[name] = v
			end
			if player:GetAttribute(name) ~= v then
				player:SetAttribute(name, v)
			end
		end
	end
end

-- Is quest `id`'s chase still on for this player? (its ChaseService table carries the mission's id: ChaseRules.difficulty)
local function questChaseOn(player: Player, id: string): boolean
	local CS = svc("ChaseService")
	if not CS or not CS.difficultyOf then
		return false
	end
	local ok, d = pcall(CS.difficultyOf, CS, player)
	return ok and type(d) == "table" and d.MissionChase == id
end

-- The quest's chase ends (no fine, no pot): only while it really is this quest's (ChaseRules' table). An officer still on his
-- way is called off first (ArrestService:cancel): ChaseService never ends a chase during an arrest (setMode / endChase return
-- early), so until 2026-11-07 a quest that ended while one ran (a fail as he set off, a time-out, an arrival) left its chase on
-- with nobody to end it: the cops after the player for good, Heat stuck, no talks, and NO POLICE in the picker doing nothing
-- (the mode already read NO POLICE). A locked-in arrest (the car held at the door, the driver out, cuffed) goes on; its catch
-- ends the chase (ChaseService:caught). True = the chase is over now.
local function endQuestChase(player: Player, id: string): boolean
	if not questChaseOn(player, id) then
		return true
	end
	local AS = svc("ArrestService")
	if AS and AS.cancel then
		pcall(AS.cancel, AS, player)
	end
	local CS = svc("ChaseService")
	pcall(CS.setMode, CS, player, "None", true)
	return not questChaseOn(player, id)
end

local function stopChase(player: Player, a: Active?)
	local c = a and a.chase
	if a and c and not c.ended then
		c.ended = true
		if c.on then
			local st = states[player]
			if not endQuestChase(player, a.id) and st then
				st.chaseLeft = a.id -- (still on, a locked-in arrest: chaseLeftStep ends whatever is left)
			end
		end
	end
end

-- (2026-11-07) A quest over whose chase couldn't end at once: ended as soon as it can be (MissionService:tick), never left on.
local function chaseLeftStep(player: Player, st: State)
	local id = st.chaseLeft
	if id and (not questChaseOn(player, id) or endQuestChase(player, id)) then
		st.chaseLeft = nil
	end
end

local function clearActive(player: Player, st: State)
	local a = st.active
	stopChase(player, a) -- (a chase quest's chase ends first: escaped, delivered, quit, failed)
	st.active = nil
	st.prev = nil
	setAttrs(player, nil)
	chaseAttrs(player, nil)
	setJets(player, st, false)
	setFloor(player, st, nil)
	setRefill(player, st, false)
end

local function fail(player: Player, st: State, reason: string)
	local a = st.active
	if not a then
		return
	end
	clearActive(player, st)
	Net.fire(player, "Mission", "fail", { id = a.id, reason = reason })
	sendState(player)
end

-- THE BOSS's badge (2026-11-07, user: "when a player beats it the first time, then they get the badge which I will make using
-- that image and give you the id"): Config.BossBadgeId (0 = not made yet: nothing happens). A clear of a mission marked
-- `badge` (GETAWAY) and the join of a player who has cleared one before (so those who beat him before the id was set get it
-- too) award it, unless they already own it: UserHasBadgeAsync first, then AwardBadgeAsync, each in a pcall, in its own
-- thread. One try per player per server session (a failed one lets the next clear / join try again). Never on a Studio
-- test (logged only: Studio profiles are throwaway and Roblox refuses enabled badges there).
local badgeTried: { [Player]: boolean } = {}
MissionService.badgeTries = 0 -- (tests: how many award attempts started)
local function bossBadge(player: Player, why: string)
	local id = tonumber(Config.BossBadgeId) or 0
	if id <= 0 or id ~= id or badgeTried[player] then
		return
	end
	badgeTried[player] = true
	MissionService.badgeTries += 1
	task.spawn(function()
		local BS = game:GetService("BadgeService")
		local okH, has = pcall(function()
			return BS:UserHasBadgeAsync(player.UserId, id)
		end)
		if okH and has == true then
			return -- (owns it already)
		end
		if game:GetService("RunService"):IsStudio() then
			print(string.format("[MissionService] THE BOSS's badge %d for %s (%s): awarded only on live servers", id, player.Name, why))
			return
		end
		if player.Parent == nil then
			badgeTried[player] = nil
			return
		end
		local okA, res = pcall(function()
			return BS:AwardBadgeAsync(player.UserId, id)
		end)
		if not okA or res ~= true then
			badgeTried[player] = nil -- (the next clear / join tries again)
			warn("[MissionService] THE BOSS's badge", id, "for", player.Name, "not awarded:", if okA then tostring(res) else res)
		end
	end)
end
MissionService.bossBadge = bossBadge -- (tests)

-- Has this player cleared a mission whose clears award THE BOSS's badge (Config `badge`)?
local function beatBoss(rec: any): boolean
	if type(rec) ~= "table" or type(rec.done) ~= "table" then
		return false
	end
	for id, m in Config.Missions do
		if m.badge == true and (tonumber(rec.done[id]) or 0) > 0 then
			return true
		end
	end
	return false
end

-- A clear: pays (first / repeat share), records, tells the client. Returns (amount, first). here = the person being
-- talked to when it clears (an arrive): the client's next-giver auto-ping skips them (their offer is in this talk).
local function complete(player: Player, st: State, here: string?): (number, boolean)
	local a = st.active
	if not a then
		return 0, false
	end
	local m = Config.Missions[a.id]
	local rec = record(player)
	local n = rec and rec.done[a.id] or 0
	local amount, first = Rules.payout(m.reward, n, a.id)
	if type(a.pay) == "number" then
		amount = a.pay -- STORES 2 2026-11-23: a shop's getaway pays by the things carried out (startDirect's `pay`)
	end
	local seconds = math.floor((os.clock() - a.started) * 10 + 0.5) / 10
	if rec then
		rec.done[a.id] = n + 1
		rec.last[a.id] = os.time()
		local best = rec.best[a.id]
		if type(best) ~= "number" or seconds < best then
			rec.best[a.id] = seconds
		end
	end
	clearActive(player, st)
	if m.giver then -- (a `direct` mission has none: THE BANK JOB)
		st.justDone[m.giver] = { id = a.id, at = os.clock() }
	end
	local DS = svc("DataService")
	if DS and DS.addCash and amount > 0 then
		DS:addCash(player, amount, "Mission " .. a.id)
	end
	-- crates on every clear (Config "crates"; GETAWAY: 5 Pro), into the crate inventory
	local crates = if type(m.crates) == "table" then m.crates else nil
	if crates then
		local Shop = svc("ShopService")
		if Shop and Shop.giveCrate then
			for crateId, count in crates do
				local ok, err = pcall(Shop.giveCrate, Shop, player, crateId, count)
				if not ok then
					warn("[MissionService] crates", a.id, err)
				end
			end
			if DS and DS.push then
				pcall(DS.push, DS, player)
			end
		else
			crates = nil
		end
	end
	Net.fire(player, "Mission", "complete", { id = a.id, reward = amount, first = first, seconds = seconds, ending = m.convo.ending, here = here, crates = crates })
	sendState(player)
	if m.badge == true then
		bossBadge(player, "clear") -- (THE BOSS beaten: his badge, if they don't own it yet)
	end
	return amount, first
end

local function inChase(player: Player): boolean
	local CS = svc("ChaseService")
	if CS and CS.heatOf then
		local ok, heat = pcall(CS.heatOf, CS, player)
		if ok and type(heat) == "number" then
			return heat > 0
		end
	end
	local h = player:GetAttribute("Heat")
	return type(h) == "number" and h > 0
end

-- Can this player talk to this person right now? (ok, reason?)
local function talkCheck(player: Player, npc: string): (boolean, string?)
	local person = Config.People[npc]
	if not person then
		return false, "far"
	end
	if person.appears then
		-- not here yet for this player (Missions.Rules.personShown: THE BOSS until every arc is complete)
		local rec = record(player)
		local cur = states[player]
		if not Rules.personShown(npc, rec and rec.done, cur and cur.active and cur.active.id) then
			return false, "far"
		end
	end
	if player:GetAttribute("TutorialActive") then
		return false, "tutorial"
	end
	if inChase(player) then
		return false, "chase"
	end
	if player:GetAttribute("RaceState") ~= nil then
		return false, "busy" -- (races, 2026-11-06 port: in a race lobby or a race, RaceService; a quest never starts there)
	end
	local spot = places.Spots[person.spot]
	if not spot then
		return false, "far"
	end
	local body, inCar = bodyOf(player)
	if not body then
		return false, "busy"
	end
	if not Rules.inTalkRange(spot.cf.Position, body.Position, inCar, true) or not Rules.talkLevel(spot.cf.Position, body.Position, true) then
		return false, "far"
	end
	-- never from an upgrade shop's drive-in pad (2026-11-07, the bigger car range reaches ROSA's tuning shop pad; NpcController
	-- hides the prompt there too)
	local VS = svc("VehicleService")
	if VS and VS.garageZoneAt and VS.garageZoneAt(body.Position) then
		return false, "far"
	end
	return true, nil
end

-- The car's power for the Bar's rows (ChaseRules.power of DataService:stats; 0 without a profile)
local function powerOf(player: Player): number
	local DS = svc("DataService")
	local ok, stats = pcall(function()
		return DS and DS.stats and DS:stats(player)
	end)
	return if ok then ChaseRules.power(stats) else 0
end

-- Builds the active mission from Places; nil + reason when its place is missing.
local function makeActive(id: string): (Active?, string?)
	local m = Config.Missions[id]
	local a: Active = {
		id = id, kind = m.kind, points = {}, got = {}, count = 0, goal = 1, ring = 1,
		finish = nil, zone = nil, target = nil, ends = Rules.deadline(id, serverNow()), started = os.clock(), radius = nil,
		pads = nil, padFrom = 1, cp = 0, padOrder = "forward", hasRoof = false, roofParts = nil, roofCount = 0, falling = false, fallReady = 0, climbTarget = nil,
	}
	if m.kind == "tokens" or m.kind == "rings" then
		local course = places.Courses[m.course]
		if not course or #course.points == 0 then
			return nil, "missing"
		end
		for i, p in course.points do
			a.points[i] = p
		end
		a.finish = course.finish
		a.goal = Rules.goal(id, places)
		a.target = m.course
		if m.kind == "rings" then
			a.radius = Rules.ringRadius(course)
			a.frames = course.frames -- (v18: rings in the world, judged on their own frames)
			a.worldRings = course.worldRings
		end
	elseif m.kind == "reach" then
		local z = places.Zones[m.zone]
		if not z then
			return nil, "missing"
		end
		a.zone = z
		a.target = m.zone
	elseif m.kind == "talk" or (m.kind == "deliver" and not m.zone) then
		local target = Config.People[m.target]
		if not target or not places.Spots[target.spot] then
			return nil, "missing"
		end
		a.target = m.target
		if m.kind == "deliver" then
			a.base = "talk"
		end
	elseif m.kind == "deliver" then
		local z = places.Zones[m.zone]
		if not z then
			return nil, "missing"
		end
		a.zone = z
		a.target = m.zone
		a.base = "reach"
	elseif m.kind == "skydive" then
		-- SKYDIVE 2026-11-22: Cloud Nine's rings, in the world (31_skyshop.lua stands them), each on its own frame; SkydiveService
		-- judges the dives and tells skydiveEvent (below); the client draws and predicts it as a ring course (base "rings"),
		-- its ping first on the jump runway's end
		local K, SD = sky()
		if not K or not SD then
			return nil, "missing"
		end
		local frames = {}
		for i, r in SD.rings() do
			a.points[i] = r.pos
			frames[i] = r.cf
		end
		if #a.points == 0 then
			return nil, "missing"
		end
		a.frames = frames
		a.worldRings = true
		a.radius = K.Rings.Radius + Rules.Ring.Slack
		-- SKYDIVE 4 2026-11-27: rings of many sizes and rings that move: the client's own pass guess (one radius, each ring at
		-- rest) would ring for near misses; 0 = no guess, every pass sounds on the server's own word ("ring")
		if type(K.Rings.Kinds) == "table" then
			a.radius = 0
		end
		a.goal = math.clamp(math.floor(tonumber(m.need) or #a.points), 1, #a.points)
		a.base = "rings"
		a.approach = Vector3.new(K.World.Runway.x, K.World.Street, K.World.Runway.z1)
		-- SKYDIVE 2 2026-11-23 (contract V2): the quest's ping goes to the runway's launch pad (stop on it: the car takes off)
		if K.Launch and K.Launch.Pads and K.Launch.Pads[1] then
			a.approach = K.Launch.Pads[1].pos
		end
	end
	if m.chase then
		a.chase = {
			spec = m.chase, need = if m.kind == "escape" then tonumber(m.escape) or 60 else 0, counted = 0, clock = 0,
			stage = ChaseRules.stageAt(m.chase, 0), on = false, ended = false, arrived = false,
			startAt = os.clock() + Rules.Chase.StartDelay, power = 0, powerAt = -math.huge, tickAt = nil, lastPos = nil,
			lastAt = 0, speed = 0, slowAt = nil, from = nil, written = {},
		}
	end
	-- the run's pads (falls): the course's own, else a climb listed for this mission
	if m.course and places.Courses[m.course] and places.Courses[m.course].pads then
		local course = places.Courses[m.course]
		a.pads = course.pads
		-- (any-order runs: the last pad stood on; a course's own padOrder wins over Rules.Fall.AnyOrder)
		a.padOrder = course.padOrder or (if Rules.Fall.AnyOrder[m.course] then "last" else "forward")
	else
		for _, c in places.Climbs do
			if c.missions[id] then
				a.pads = c.pads
				a.padFrom = math.min(2, #c.pads)
				if m.target and (m.kind == "talk" or (m.kind == "deliver" and not m.zone)) then -- (a DELIVER to a person too)
					local person = Config.People[m.target]
					local spot = person and places.Spots[person.spot]
					a.climbTarget = spot and spot.cf.Position or nil
				end
				break
			end
		end
	end
	for _, pad in a.pads or {} do
		if pad.roof then
			a.hasRoof = true
		end
	end
	return a, nil
end

-- the "start" message for an active mission (SKYDIVE 2026-11-22: made a function, so a skydive's new try can send it again
-- to reset the client's view: skydiveEvent)
local function startPayload(a: Active, m: any): any
	local c = a.chase
	return {
		id = a.id, kind = a.base or a.kind, points = if #a.points > 0 then a.points else nil, got = {}, goal = a.goal, ends = a.ends,
		course = m.course, zone = m.zone, target = a.target, ring = if a.kind == "rings" then 1 else nil,
		finish = if a.finish then { cf = a.finish.cf, size = a.finish.size } else nil,
		radius = a.radius,
		frames = a.frames, worldRings = a.worldRings, -- (rings in the world: their own frames; the client draws none)
		-- a course's approach (Places, WORLD's; SKYLINE: on the tower, the top of its climbable east wall): the quest's
		-- ping goes there first, then on to the first token (the client, Rules.multiPing, MissionController)
		-- (SKYDIVE 2026-11-22: a skydive's own approach, the jump runway's end)
		pingAt = a.approach or (if m.course and places.Courses[m.course] then places.Courses[m.course].approach else nil),
		chase = if c then { kind = a.kind, need = if a.kind == "escape" then c.need else nil, from = c.from } else nil,
	}
end

local function start(player: Player, st: State, id: string, pay: number?): boolean -- (STORES 2 2026-11-23: + pay)
	local a, why = makeActive(id)
	if not a then
		Net.fire(player, "Mission", "fail", { id = id, reason = why or "missing" })
		return false
	end
	if type(pay) == "number" and pay == pay and pay >= 0 and pay < math.huge then
		a.pay = math.floor(pay) -- STORES 2 2026-11-23: only startDirect hands one in (a server call: no remote reaches it)
	end
	local old = st.active
	if old then
		Net.fire(player, "Mission", "quit", { id = old.id, replaced = true })
		stopChase(player, old)
		chaseAttrs(player, nil)
		setJets(player, st, false)
		setFloor(player, st, nil)
		setRefill(player, st, false)
	end
	if st.climb then
		endClimb(player, st) -- (a climb armed by an offer: the quest's own run takes over)
	end
	st.active = a
	st.offer = nil
	st.prev = nil
	setAttrs(player, a)
	local m = Config.Missions[id]
	if m.fullJets then
		setJets(player, st, true)
	end
	-- the jets refill at once on a run with pads or a rings course (Rules.JetRefill)
	setRefill(player, st, a.pads ~= nil or a.kind == "rings")
	local c = a.chase
	if c then
		c.power, c.powerAt = powerOf(player), os.clock()
		if a.kind == "deliver" then
			local body = bodyOf(player)
			local to: Vector3? = nil
			if a.zone then
				to = a.zone.cf.Position
			elseif a.target and Config.People[a.target] then
				local spot = places.Spots[Config.People[a.target].spot]
				to = spot and spot.cf.Position or nil
			end
			if body and to then
				local d = (to :: Vector3) - body.Position
				c.from = math.floor(Vector3.new(d.X, 0, d.Z).Magnitude + 0.5)
			end
		end
		chaseAttrs(player, a)
	end
	Net.fire(player, "Mission", "start", startPayload(a, m))
	sendState(player)
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- The judge
---------------------------------------------------------------------------------------------------------------------
local function judgeSegment(player: Player, st: State, a: Active, p0: Vector3, p1: Vector3, inCar: boolean)
	if a.kind == "tokens" then
		local r = Rules.pickupRadius(inCar)
		local n = #a.points
		for i, p in a.points do
			if not a.got[i] and Rules.segHitsPoint(p0, p1, p, r) then
				a.got[i] = true
				a.count += 1
				player:SetAttribute("MissionGot", a.count)
				Net.fire(player, "Mission", "got", { id = a.id, index = i, got = a.count, goal = a.goal })
			end
		end
		local all = true
		for i = 1, n do
			if not a.got[i] then
				all = false
				break
			end
		end
		if all then
			if a.finish then
				if Rules.segHitsBox(p0, p1, a.finish.cf, a.finish.size) then
					a.count += 1
					complete(player, st)
				end
			else
				complete(player, st)
			end
		end
	elseif a.kind == "rings" then
		-- (2026-11-07, user: "for the ring quest ->: make it so you have to go through x amount of rings"): any ring not
		-- passed yet counts, once, in any order; the goal (Rules.goal: the mission's `need`) completes it
		local r = a.radius or Rules.ringRadius(nil)
		local rings = if a.finish then a.goal - 1 else a.goal
		for i = 1, #a.points do
			if st.active ~= a or a.count >= rings then
				break
			end
			if not a.got[i] and Rules.segCrossesRing(p0, p1, Rules.ringFrameAt(a.points, i, a.frames), r) then
				a.got[i] = true
				a.lastRing = i
				a.ring = i + 1 -- (kept: the last ring passed + 1)
				a.count += 1
				player:SetAttribute("MissionGot", a.count)
				Net.fire(player, "Mission", "ring", { id = a.id, index = i, got = a.count, goal = a.goal })
				if Rules.JetRefill.Rings and st.refill then
					refillJets(player) -- (each ring passed: BOOST and FLY full)
				end
				if a.count >= rings and not a.finish then
					complete(player, st)
					return
				end
			end
		end
		if st.active == a and a.count >= rings and a.finish and Rules.segHitsBox(p0, p1, a.finish.cf, a.finish.size) then
			a.count += 1
			complete(player, st)
		end
	elseif a.kind == "reach" or a.base == "reach" then
		local z = a.zone
		if z and Rules.segHitsBox(p0, p1, z.cf, z.size) then
			a.count = 1
			complete(player, st) -- (a DELIVER's chase ends first: clearActive)
		end
	end
	-- "talk" (and a DELIVER to a person): completed by MissionTalk at the target
end

---------------------------------------------------------------------------------------------------------------------
-- Falls off a sky run (Rules.Fall)
---------------------------------------------------------------------------------------------------------------------
MissionService.debugFalls = 0 -- respawns started (tests)

-- The objective's bottom: the next ring's rim (or the last one passed, if lower: a climb back up after a dive), the
-- first token not got yet (or the last one got, if lower), else the finish box's bottom.
local function objectiveBottom(a: Active, pos: Vector3?): number?
	local f = Rules.Fall
	local y: number? = nil
	local function low(v: number)
		y = if y then math.min(y :: number, v) else v
	end
	if a.kind == "tokens" and a.padOrder == "last" and pos then
		-- an any-order run: the nearest token not got yet (flat), whichever it is in the list
		local best, bestD = nil, math.huge
		for i, p in a.points do
			if not a.got[i] then
				local dx, dz = p.X - pos.X, p.Z - pos.Z
				local d = dx * dx + dz * dz
				if d < bestD then
					best, bestD = p, d
				end
			end
		end
		if best then
			return best.Y - f.Margin
		end
		if a.finish then
			return a.finish.cf.Position.Y - a.finish.size.Y / 2
		end
		return nil
	end
	if a.kind == "rings" then
		-- (any order since 2026-11-07) the ring not passed yet nearest the body (flat; else the first not passed) and the
		-- ring passed last
		local r = (a.radius or Rules.ringRadius(nil)) + f.Margin
		local p: Vector3? = nil
		local bestD = math.huge
		for i, pt in a.points do
			if not a.got[i] then
				local d = if pos then (pt.X - pos.X) ^ 2 + (pt.Z - pos.Z) ^ 2 else i
				if d < bestD then
					p, bestD = pt, d
				end
			end
		end
		local q = if a.lastRing then a.points[a.lastRing] else nil
		if p then
			low(p.Y - r)
			if q then
				low(q.Y - r)
			end
			return y
		end
		if q then
			low(q.Y - r)
		end
	elseif a.kind == "tokens" then
		local lastGot: number? = nil
		for i, p in a.points do
			if a.got[i] then
				lastGot = i
			end
		end
		for i, p in a.points do
			if not a.got[i] then
				low(p.Y - f.Margin)
				if lastGot then
					low(a.points[lastGot :: number].Y - f.Margin)
				end
				return y
			end
		end
		if lastGot then
			low(a.points[lastGot :: number].Y - f.Margin)
		end
	else
		return nil -- (a climb: the checkpoint only)
	end
	if a.finish then
		low(a.finish.cf.Position.Y - a.finish.size.Y / 2)
	end
	return y
end

-- Within Leash (flat) of the run: its pads, its objectives, a climb's target.
local function nearRun(a: Active, pos: Vector3): boolean
	local L2 = Rules.Fall.Leash * Rules.Fall.Leash
	local function close(q: Vector3): boolean
		local dx, dz = q.X - pos.X, q.Z - pos.Z
		return dx * dx + dz * dz <= L2
	end
	for _, pad in a.pads or {} do
		if close(pad.cf.Position) then
			return true
		end
	end
	for _, p in a.points do
		if close(p) then
			return true
		end
	end
	return (a.finish ~= nil and close(a.finish.cf.Position)) or (a.climbTarget ~= nil and close(a.climbTarget :: Vector3))
end

-- At a person's spot, at their level (talking, or about to)
local function atPerson(pos: Vector3, inCar: boolean): boolean
	for _, person in Config.People do
		local spot = places.Spots[person.spot]
		if spot then
			local sp = spot.cf.Position
			if pos.Y >= sp.Y - 3 and Rules.inTalkRange(sp, pos, inCar, true) then
				return true
			end
		end
	end
	return false
end

-- An arrest: (caught, arresting). caught = locked in: ArrestService:phase past "run" (the car held at the door, the driver pulled
-- out, cuffed) or the Cuffed attribute; arresting = an officer on his way (ArrestService:isArresting, the Arrest attribute), whom
-- driving off still escapes (Chase.AbortSpeed), as in any chase (2026-11-07; until then the officer setting off failed the quest)
local function arrestOf(player: Player): (boolean, boolean)
	if player:GetAttribute("Cuffed") ~= nil then
		return true, true
	end
	local AS = svc("ArrestService")
	local arresting = player:GetAttribute("Arrest") ~= nil
	if AS and AS.isArresting then
		local ok, r = pcall(AS.isArresting, AS, player)
		arresting = arresting or (ok and r == true)
	end
	if arresting and AS and AS.phase then
		local ok, ph = pcall(AS.phase, AS, player)
		if ok and type(ph) == "string" and ph ~= "run" then
			return true, true
		end
	end
	return false, arresting
end

-- Cuffed, being arrested (ArrestService), or an arrest under way (Arrest attribute): no fall respawn, no quest chase starting
local function held(player: Player): boolean
	local caught, arresting = arrestOf(player)
	return caught or arresting
end

-- A ray straight down from `from` (the player's own character, every car, the talk anchors ignored; water counts)
local function rayDown(player: Player, from: Vector3, len: number): RaycastResult?
	local ignore = {}
	if player.Character then
		table.insert(ignore, player.Character)
	end
	local cars = workspace:FindFirstChild("Cars")
	if cars then
		table.insert(ignore, cars)
	end
	if folder then
		table.insert(ignore, folder)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = false
	pcall(function()
		params.FilterDescendantsInstances = ignore
	end)
	local ok, res = pcall(function()
		return workspace:Raycast(from, Vector3.new(0, -len, 0), params)
	end)
	return if ok then res else nil
end

-- What the body is over, within Rules.Fall.Ground
local function groundHit(player: Player, pos: Vector3): RaycastResult?
	return rayDown(player, pos, Rules.Fall.Ground)
end

-- Roof pads (Places `roof = true`; WORLD, 2026-11-06: CRUSHER's W1 / W2 / W3 cover a 20-40-stud strip of an 82-92-wide
-- roof, one BasePart with the kickers on top): the part under the pad's centre counts as that pad, all of it (standing
-- on it makes the pad the checkpoint; it is never "the ground below"). The respawn spot stays the pad's own footprint.
-- Found by a ray down at each roof pad's centre; until every one is found, looked for again next check.
local function roofPartsFor(player: Player, a: Active): { [number]: BasePart }
	if a.roofParts then
		return a.roofParts
	end
	local parts, missing, n = {}, false, 0
	for i, pad in a.pads or {} do
		if pad.roof then
			local res = rayDown(player, pad.cf.Position + Vector3.new(0, 3, 0), 6)
			local inst = res and res.Instance
			if inst and inst:IsA("BasePart") and not inst:IsA("Terrain") then
				parts[i] = inst :: BasePart
				n += 1
			else
				missing = true
			end
		end
	end
	a.roofCount = n
	if not missing then
		a.roofParts = parts
	end
	return parts
end

-- Is this 4-stud terrain cell at least half water? (CarPhysics.inWater's test: a ray that starts inside water sees none)
local function cellWet(p: Vector3): boolean
	local x, y, z = math.floor(p.X / 4) * 4, math.floor(p.Y / 4) * 4, math.floor(p.Z / 4) * 4
	local ok, ch = pcall(function()
		local cell = Region3.new(Vector3.new(x, y, z), Vector3.new(x + 4, y + 4, z + 4))
		return workspace.Terrain:ReadVoxelChannels(cell, 4, { "LiquidOccupancy" })
	end)
	if not ok or type(ch) ~= "table" then
		return false
	end
	local lo = (ch :: any).LiquidOccupancy
	local v = lo and lo[1] and lo[1][1] and lo[1][1][1]
	return type(v) == "number" and v >= 0.5
end

-- Is the body in terrain water (Rules.Fall water)? A ray from 4 over it down past its wheels hitting water (afloat at
-- the surface), or its own cell or the one under its wheels at least half water (sunk, however fast and deep).
-- (tests: MissionService.debugWater(pos) answers instead when set)
MissionService.debugWater = nil :: any
local function inWater(player: Player, pos: Vector3): boolean
	if MissionService.debugWater then
		return MissionService.debugWater(pos) == true
	end
	local probe = Rules.Fall.WaterProbe
	if cellWet(pos) or cellWet(pos - Vector3.new(0, probe, 0)) then
		return true
	end
	local res = rayDown(player, pos + Vector3.new(0, 4, 0), 4 + probe + 1)
	return res ~= nil and res.Material == Enum.Material.Water
end

-- Spots on a pad to try, as shares of its size (centre first, then a little in each way)
local PAD_TRY = { Vector3.zero, Vector3.new(0, 0, -0.25), Vector3.new(0, 0, 0.25), Vector3.new(0.25, 0, 0), Vector3.new(-0.25, 0, 0) }

-- The car onto the pad (VehicleService:teleport: standing still, facing on). A pad spot the spawn guard calls
-- blocked is never used (teleport would fall back to a Home stall): the next spot in, else false.
local function placeCar(player: Player, VS: any, car: Model, pad: any): boolean
	local ground: CFrame? = nil
	for _, k in PAD_TRY do
		local g = Rules.padGround(pad, Vector3.new(k.X * pad.size.X, 0, k.Z * pad.size.Z))
		local blocked = VS.blockedAt and VS.blockedAt(g, car)
		if not blocked then
			ground = g
			break
		end
	end
	if not ground then
		return false
	end
	local seq = car:GetAttribute("TeleportSeq") or 0
	local ok = pcall(VS.teleport, VS, player, ground, true)
	return ok and (car:GetAttribute("TeleportSeq") or 0) ~= seq
end

local function placeChar(player: Player, pad: any): boolean
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not char or not hum or hum.Health <= 0 or not root then
		return false
	end
	local size = (root :: any).Size
	local lift = (tonumber((hum :: any).HipHeight) or 2) + (if typeof(size) == "Vector3" then size.Y / 2 else 1) + 0.1
	char:PivotTo(Rules.padGround(pad) + Vector3.new(0, lift, 0))
	pcall(function()
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end)
	return true
end

local function respawn(player: Player, st: State, a: Active, body: BasePart, inCar: boolean)
	local VS = svc("VehicleService")
	local car: Model? = nil
	if inCar then
		car = VS and VS.getCar and VS:getCar(player)
		if not car or car.PrimaryPart ~= body then
			return -- a passenger: the driver's car isn't theirs to move
		end
	end
	local f = Rules.Fall
	a.falling = true
	a.fellAt = nil
	MissionService.debugFalls += 1
	Net.fire(player, "Mission", "fall", { id = a.id, phase = "out", checkpoint = a.cp })
	local function finish(placed: boolean)
		a.falling = false
		a.fallReady = os.clock() + f.Cooldown
		a.yLast, a.yAt = nil, nil -- (it jumped: no climb rate across the move)
		st.prev = nil
		if placed and Rules.JetRefill.Respawn and st.refill and (st.active == a or st.climb == a) then
			refillJets(player) -- (back on the checkpoint pad: BOOST and FLY full)
		end
		Net.fire(player, "Mission", "fall", { id = a.id, phase = "in", placed = placed })
	end
	local function place(tries: number)
		if not player.Parent or states[player] ~= st or (st.active ~= a and st.climb ~= a) or held(player) or not a.pads then
			finish(false) -- (the mission ended or an arrest started during the fade: just fade back)
			return
		end
		local pad = a.pads[a.cp]
		local ok
		if car then
			ok = placeCar(player, VS, car, pad)
			if not ok and tries > 0 then
				task.delay(f.Retry, place, tries - 1)
				return
			end
		else
			ok = placeChar(player, pad)
		end
		finish(ok)
	end
	task.delay(f.FadeOut + 0.05, place, 1)
end

-- Can the body still get back up by itself? (Rules.Fall: FLY on, BOOST on and climbing: the car's Flying / BoostActive,
-- VehicleService's mirror of what its driver holds; or rising faster than Rules.Fall.Rise, vy = studs/s since the last check)
local function recovering(body: BasePart, inCar: boolean, vy: number): boolean
	if vy > Rules.Fall.Rise then
		return true
	end
	if inCar then
		local car: any = (body :: any).Parent
		if car and type(car.GetAttribute) == "function" then
			if car:GetAttribute("Flying") == true then
				return true
			end
			if vy > 0 and car:GetAttribute("BoostActive") == true then
				return true
			end
		end
	end
	return false
end

local function fallCheck(player: Player, st: State, a: Active, body: BasePart, inCar: boolean)
	local pads = a.pads
	if not pads then
		setFloor(player, st, nil)
		return
	end
	if a.falling then
		return
	end
	local pos = body.Position
	local now = os.clock()
	-- (the body's climb since the last check, studs/s: still rising is never a fall yet)
	local vy = 0
	local yl, ya = a.yLast, a.yAt
	if yl and ya and now > ya then
		vy = (pos.Y - yl) / (now - ya)
	end
	a.yLast, a.yAt = pos.Y, now
	-- (a `ground` pad never arms the run: once armed it counts like any other)
	local function counts(i: number): boolean
		return i >= a.padFrom and (a.cp >= 1 or not pads[i].ground)
	end
	-- on pad i: its footprint, or (a roof pad) anywhere on its roof part within Stand over it
	local roofs = if a.hasRoof then roofPartsFor(player, a) else nil
	local underRoof: BasePart? = nil
	if roofs and next(roofs) ~= nil then
		local res = rayDown(player, pos, Rules.Fall.Stand + 0.5)
		local inst = res and res.Instance
		if inst then
			for _, part in roofs do
				if part == inst then
					underRoof = part
					break
				end
			end
		end
	end
	local function onIt(i: number): boolean
		return Rules.onPad(pads[i], pos) or (underRoof ~= nil and roofs ~= nil and roofs[i] == underRoof)
	end
	if a.padOrder == "last" then
		-- an any-order run: the last pad stood on (the one the body is on now; of two that overlap, the higher top)
		if not (a.cp >= 1 and onIt(a.cp)) then
			local best, bestY = nil, -math.huge
			for i, pad in pads do
				if onIt(i) and counts(i) and pad.cf.Position.Y > bestY then
					best, bestY = i, pad.cf.Position.Y
				end
			end
			if best then
				a.cp = best
			end
		end
	else
		-- the checkpoint: the furthest pad stood on (only forward; a climb's ground pad never counts)
		for i = #pads, a.cp + 1, -1 do
			if onIt(i) then
				if counts(i) then
					a.cp = i
				end
				break
			end
		end
	end
	-- ...or, once the run is armed (a pad stood on), the furthest pad whose `after` is at or under the rings passed (CLOUD
	-- RINGS with full jets: nobody lands on F1 / F2, so a fall after ring 4 goes to F1, after ring 7 to F2; WORLD's v6)
	if a.cp >= 1 and a.kind == "rings" then
		-- (any order since 2026-11-07: the furthest ring along the course passed, so a fall goes back near where they got to)
		local passed = 0
		for i in a.got do
			if type(i) == "number" and i > passed then
				passed = i
			end
		end
		for i = #pads, a.cp + 1, -1 do
			local after = pads[i].after
			if after and after >= 1 and after <= passed and i >= a.padFrom then
				a.cp = i
				break
			end
		end
	end
	local inArea = a.cp >= 1 and nearRun(a, pos)
	setFloor(player, st, if inArea then pads[a.cp].cf.Position.Y else nil)
	if a.cp < 1 or not inArea then
		a.fellAt = nil
		return
	end
	-- in the water (the sea at the harbour): a fall at once, before VehicleService's sea return / TELEPORT TO ROAD
	if now >= a.fallReady - (Rules.Fall.Cooldown - Rules.Fall.WaterCooldown) and inWater(player, pos) then
		if not held(player) and not atPerson(pos, inCar) then
			respawn(player, st, a, body, inCar)
		end
		return
	end
	if now < a.fallReady then
		a.fellAt = nil
		return
	end
	local cpTop = pads[a.cp].cf.Position.Y
	local objBottom = objectiveBottom(a, pos)
	local low = math.min(cpTop, objBottom or math.huge)
	local fell = pos.Y < Rules.fallLine(cpTop, objBottom)
	if not fell and pos.Y - Rules.Fall.Ground < low - Rules.Fall.GroundDrop then
		local res = groundHit(player, pos)
		local hit = res and res.Position
		if res and hit and hit.Y < low - Rules.Fall.GroundDrop then
			fell = true
			for _, pad in pads do
				if Rules.onPadTop(pad, hit) then
					fell = false -- (one of the run's own pads: stand on and carry on)
					break
				end
			end
			for _, part in roofs or {} do
				if res.Instance == part then
					fell = false -- (a roof pad's own roof part, outside its strip)
					break
				end
			end
		end
	end
	-- (2026-11-07, the user: "checkpoint teleporting thing should be a bit more friendlier", "it just teleports you back if
	-- you even go away an inch", "so one wrong drift for example and it ruins your flow"): only once it has stayed fallen for
	-- Rules.Fall.Grace s in a row, and never while it can still get back up by itself (recovering)
	if fell and not held(player) and not atPerson(pos, inCar) and not recovering(body, inCar, vy) then
		local since = a.fellAt or now
		a.fellAt = since
		if now - since >= Rules.Fall.Grace then
			respawn(player, st, a, body, inCar)
		end
	else
		a.fellAt = nil
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Chase quests (Config `chase`, Missions.ChaseRules)
---------------------------------------------------------------------------------------------------------------------
local function quit(player: Player, st: State, reason: string?)
	local a = st.active
	if not a then
		return
	end
	clearActive(player, st)
	Net.fire(player, "Mission", "quit", { id = a.id, reason = reason })
	sendState(player)
end

-- ChaseService.override (a hook): the quest's cops while its chase is on (nil = the game's own rules)
function MissionService.chaseOverride(player: Player): (any, string?)
	local st = states[player]
	local a = st and st.active
	local c = a and a.chase
	if not a or not c or c.ended then
		return nil, nil
	end
	local CC = require(Shared:WaitForChild("ChaseConfig")) :: any
	return ChaseRules.difficulty(CC, a.id, c.spec, c.stage, c.power)
end

-- Arrived at a DELIVER's person: the chase ends, the clock stops, the client starts the talk (their `arrive` lines)
local function arrive(player: Player, st: State, a: Active)
	local c = a.chase :: ChaseRun
	c.arrived = true
	stopChase(player, a)
	a.ends = nil
	player:SetAttribute("MissionEnds", nil)
	chaseAttrs(player, a)
	Net.fire(player, "Mission", "arrived", { id = a.id, target = a.target })
end

local function chaseStep(player: Player, st: State, a: Active, body: BasePart, inCar: boolean, clock: number)
	local c = a.chase
	if not c or c.ended then
		return
	end
	local CS = svc("ChaseService")
	if not CS then
		return
	end
	local dt = if c.tickAt then math.clamp(clock - (c.tickAt :: number), 0, 0.5) else 0
	c.tickAt = clock
	if clock - c.powerAt >= Rules.Chase.PowerEvery then
		c.power, c.powerAt = powerOf(player), clock
	end
	if not c.on then
		if clock < c.startAt or held(player) then
			return
		end
		local okH, heat = pcall(CS.heatOf, CS, player)
		if okH and type(heat) == "number" and heat > 0 then
			-- (a chase of their own, picked in the moment before ours: it ends, no fine; ours starts next look)
			pcall(CS.setMode, CS, player, "None", true)
			return
		end
		local ok, began = pcall(CS.startChase, CS, player, "Normal")
		if ok and began then
			c.on = true
			chaseAttrs(player, a)
		elseif clock - c.startAt > Rules.Chase.Retry then
			fail(player, st, "police") -- (the chase never could start: a cooldown or the cuffs that never ended)
		end
		return
	end
	-- caught = the arrest locked in (arrestOf); an officer only on his way stops the count (isChased is false then too) and
	-- driving off escapes him (2026-11-07: the quest failed the moment he set off)
	local caught, arresting = arrestOf(player)
	if caught then
		fail(player, st, "caught") -- (the arrest goes on with the quest's table: no fine; its catch ends the chase)
		return
	end
	local okH, heat = pcall(CS.heatOf, CS, player)
	if okH and type(heat) == "number" and heat <= 0 then
		c.ended = true -- (it ended without us: NO POLICE in the picker, or anything else)
		quit(player, st, "police")
		return
	end
	-- how fast they're really going over the ground (not the physics velocity a wedged car can shake up)
	local pos = body.Position
	local K = ChaseRules.Count
	if not c.lastPos then
		c.lastPos, c.lastAt = pos, clock
	elseif clock - c.lastAt >= K.Sample then
		local d = pos - (c.lastPos :: Vector3)
		c.speed = Vector3.new(d.X, 0, d.Z).Magnitude / (clock - c.lastAt)
		c.lastPos, c.lastAt = pos, clock
	end
	local moving = c.speed >= K.MinSpeed
	if moving then
		c.slowAt = nil
	elseif not c.slowAt then
		c.slowAt = clock
	end
	moving = moving or (c.slowAt ~= nil and clock - (c.slowAt :: number) < K.SlowGrace)
	local okC, chased = pcall(CS.isChased, CS, player)
	local counting = false
	if okC and chased and not arresting then
		if a.kind == "escape" then
			-- beside or on a stunt piece the cops don't follow onto (PoliceService.isStuntAt: nobody is pulled over there either)
			-- the count goes on for ChaseRules.Count.StuntGrace s: driving past a loop or along a wall-ride strip counts, circling
			-- one doesn't (2026-11-07, the user: "the bar filled so slow"; it stood still at once there, 11 % of the Ring road)
			local PS = svc("PoliceService")
			local onStunt = false
			if PS and PS.isStuntAt then
				local okS, r = pcall(PS.isStuntAt, PS, pos, body)
				onStunt = okS and r == true
			end
			if not onStunt then
				c.stuntAt = nil
			elseif not c.stuntAt then
				c.stuntAt = clock
			end
			local byStunt = onStunt and clock - (c.stuntAt :: number) >= (K.StuntGrace or 0)
			if moving and not byStunt then
				c.counted += dt
				counting = true
			end
		else
			c.clock += dt
			counting = true
		end
	end
	c.paused = not counting
	c.stage = math.max(c.stage, ChaseRules.stageAt(c.spec, if a.kind == "escape" then c.counted else c.clock))
	chaseAttrs(player, a)
	if a.kind == "escape" and c.counted >= c.need then
		complete(player, st) -- escaped: the chase ends first (clearActive), then the reward
		return
	end
	if a.base == "talk" and a.target then
		local person = Config.People[a.target]
		local spot = person and places.Spots[person.spot]
		if spot then
			local sp = spot.cf.Position
			if pos.Y >= sp.Y - Rules.Chase.ArriveBelow and Rules.inTalkRange(sp, pos, inCar, true) then
				arrive(player, st, a)
			end
		end
	end
end

local function judge(player: Player, st: State, now: number, clock: number)
	local a = st.active
	if not a then
		return
	end
	if a.ends and now >= a.ends then
		fail(player, st, "time")
		return
	end
	local body, inCar = bodyOf(player)
	if not body then
		st.prev = nil
		return
	end
	local pos = body.Position
	if a.falling then
		st.prev = nil -- (a respawn is under way: nothing counts until the car is back on the pad)
		return
	end
	local prev = st.prev
	if prev and st.prevKey == body and Rules.plausible(prev, pos, clock - st.prevAt) then
		judgeSegment(player, st, a, prev, pos, inCar)
	elseif not prev then
		judgeSegment(player, st, a, pos, pos, inCar) -- (standing on a token when the mission starts)
	end
	st.prev, st.prevAt, st.prevKey = pos, clock, body
	if st.active == a then
		if st.jets and player:GetAttribute("TutorialFly") ~= true then
			player:SetAttribute("TutorialFly", true) -- (kept on: nothing else may clear it mid-run)
		end
		fallCheck(player, st, a, body, inCar)
	end
	if st.active == a and a.chase then
		chaseStep(player, st, a, body, inCar, clock)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- SKYDIVE 2026-11-22: a skydive quest (kind "skydive", LEAP OF FAITH) is judged by SkydiveService, the one judge of a dive's
-- rings and landing, which tells this: "bail" (a new dive: the quest's rings count from none again), "ring" { index }
-- (passed in this dive), "land" { rings } (on the islet: cleared when the rings reach the need; short of it the quest stays
-- and its rings start again), "putback" (the sea or anything else: the rings start again). On a new try the client's quest
-- view is reset by the "start" message again (under the put-back's fade). No other mission is touched.
-- SKYDIVE 3 2026-11-26 (contract V3 3.6): "land" with enough rings no longer clears it: the player has to get back into their
-- own car first (SkydiveService: attribute SkyCar). Meanwhile the quest's ping points at the car ("land"'s `car`: the
-- "start" message again with the car as its approach: the client's own approach ping, Rules.multiPing). Then "car"
-- { enough, why } (driving their own car, or Intro.CarWait s ran out, or the character went) clears it: its pay, JETT's
-- thanks as every quest; "bail" / "putback" in between start its rings again.
---------------------------------------------------------------------------------------------------------------------
local function skyReset(player: Player, a: Active, resend: boolean)
	a.got = {}
	a.count = 0
	a.lastRing = nil
	a.ring = 1
	player:SetAttribute("MissionGot", 0)
	if resend then
		local m = Config.Missions[a.id]
		if m then
			Net.fire(player, "Mission", "start", startPayload(a, m))
		end
	end
end

function MissionService.skydiveEvent(player: Player, kind: string, data: any?)
	local st = states[player]
	local a = st and st.active
	if not st or not a or a.kind ~= "skydive" then
		return
	end
	if kind == "bail" then
		a.carWait = nil -- SKYDIVE 3 2026-11-26
		skyReset(player, a, false)
	elseif kind == "ring" then
		local i = type(data) == "table" and tonumber(data.index) or nil
		if i and a.points[i] and not a.got[i] then
			a.got[i] = true
			a.lastRing = i
			a.ring = i + 1
			a.count += 1
			player:SetAttribute("MissionGot", a.count)
			Net.fire(player, "Mission", "ring", { id = a.id, index = i, got = a.count, goal = a.goal })
		end
	elseif kind == "land" then
		if a.count >= a.goal then
			-- SKYDIVE 3 2026-11-26: enough: the quest waits for the player to drive their own car; the ping on the car
			a.carWait = true
			local at = if type(data) == "table" and typeof(data.car) == "Vector3" then data.car else nil
			local m = Config.Missions[a.id]
			if at and m then
				local padPing = a.approach
				a.approach = at
				local payload = startPayload(a, m)
				payload.count = a.count -- (the card keeps the rings passed: MissionController reads `count`)
				Net.fire(player, "Mission", "start", payload)
				a.approach = padPing -- (the next try's ping is pad 1 again)
			end
		else
			skyReset(player, a, true)
		end
	elseif kind == "car" then
		-- SKYDIVE 3 2026-11-26: back in their own car (or the wait is over): the clear, as every quest's
		if a.carWait then
			a.carWait = nil
			complete(player, st)
		end
	elseif kind == "putback" then
		a.carWait = nil -- SKYDIVE 3 2026-11-26
		skyReset(player, a, true)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Climbs armed by an offer (2026-11-07, climbs agent; the coordinator: since the quest arcs no quest takes you up to THE BOSS
-- or SKYE, so the climb to the Sky Deck had no fall fade-back or jets refill): a Places climb with `people` is armed while no
-- quest runs and one of its people has a quest the player can start now (their "!": Rules.offerClimb -> Rules.offers). Its
-- pads then work as a quest's run's: falls fade back onto the furthest pad stood on, FlyFloor over it (fallCheck); and the
-- jets refill on its pads (JetRefill, the client's landingRefill) while the body is within Rules.Fall.Leash of it (nearRun:
-- not all over the city, VehicleService holds its mirror full while JetRefill is set). A quest starting ends it (start).
---------------------------------------------------------------------------------------------------------------------
local function climbFor(player: Player, st: State, pos: Vector3?): (string?, any?)
	if st.active then
		return nil, nil
	end
	local rec = record(player)
	if not rec then
		return nil, nil
	end
	local now = os.time()
	return Rules.offerClimb(places, rec.done, function(id: string): number
		return Rules.cooldownLeft(rec.last[id], now, id)
	end, nil, pos)
end

local function makeClimb(cid: string, c: any): Active
	local a: Active = {
		id = cid, kind = "climb", points = {}, got = {}, count = 0, goal = 0, ring = 1, finish = nil, zone = nil, target = nil,
		ends = nil, started = os.clock(), radius = nil, pads = c.pads, padFrom = math.min(2, #c.pads), cp = 0,
		padOrder = "forward", hasRoof = false, roofParts = nil, roofCount = 0, falling = false, fallReady = 0, climbTarget = nil,
	}
	for _, pad in c.pads do
		if pad.roof then
			a.hasRoof = true
		end
	end
	for _, npc in c.people or {} do -- (the leash: the run's pads and the first of its people's spots)
		local person = Config.People[npc]
		local spot = person and places.Spots[person.spot]
		if spot then
			a.climbTarget = spot.cf.Position
			break
		end
	end
	return a
end

local function climbStep(player: Player, st: State)
	local body, inCar = bodyOf(player)
	-- (2026-11-07, the dock arc) two climbs armed at once (IRIS's and the Sky Deck's): the one nearest the body (Rules.offerClimb
	-- pos); a respawn under way keeps its own (its checkpoint pad is nearest itself)
	local cur = st.climb
	local pos: Vector3? = if body then body.Position else nil
	if cur and cur.falling and cur.pads and cur.pads[math.max(cur.cp, 1)] then
		pos = cur.pads[math.max(cur.cp, 1)].cf.Position
	end
	local cid, c = climbFor(player, st, pos)
	if not cid then
		if st.climb then
			endClimb(player, st)
		end
		return
	end
	if not st.climb or st.climbId ~= cid then
		if st.climb then
			endClimb(player, st)
		end
		st.climb = makeClimb(cid :: string, c)
		st.climbId = cid
	end
	local a = st.climb :: Active
	if not body then
		return
	end
	setRefill(player, st, nearRun(a, body.Position))
	if not a.falling then
		fallCheck(player, st, a, body, inCar)
	end
end

-- One judge pass (the loop in Start calls it Rules.Judge.Hz times a second; the sim calls it with a fake clock).
function MissionService:tick()
	local now, clock = serverNow(), os.clock()
	for player, st in states do
		if st.chaseLeft then
			local okL, errL = pcall(chaseLeftStep, player, st)
			if not okL then
				warn("[MissionService] chase left:", errL)
			end
		end
		if st.active then
			if st.climb then
				endClimb(player, st)
			end
			local ok, err = pcall(judge, player, st, now, clock)
			if not ok then
				warn("[MissionService] judge:", err)
			end
		else
			local ok, err = pcall(climbStep, player, st)
			if not ok then
				warn("[MissionService] climb:", err)
			end
		end
	end
end

-- (tests) the climb armed by an offer, if any
function MissionService.debugClimb(player: Player): any
	local st = states[player]
	local a = st and st.climb
	return a and { id = a.id, cp = a.cp, falling = a.falling, fellAt = a.fellAt, floor = st.floor, refill = st.refill } or nil
end

---------------------------------------------------------------------------------------------------------------------
-- Remotes
---------------------------------------------------------------------------------------------------------------------
-- npc's offer, if one of theirs can start now: their first mission that can, a first clear before any repeat (BIG RAY
-- offers LOSE THEM before a repeat of his CRUSHER). Sets st.offer (what MissionAccept checks). Returns (the offer's reply
-- fields, nil, 0), or (nil, the mission on cooldown, s left).
-- chained: it rides on an arrive / thanks (both convos play before the card): Rules.Offer.Chained s more to accept it.
local function offerFor(player: Player, st: State, npc: string, chained: boolean?): (any?, string?, number)
	local rec = record(player)
	local done = rec and rec.done or {}
	local last = rec and rec.last or {}
	local now = os.time()
	local waitId, wait = nil, 0
	local ordered = {}
	for _, id in Config.Order do
		if (done[id] or 0) <= 0 then
			table.insert(ordered, id)
		end
	end
	for _, id in Config.Order do
		if (done[id] or 0) > 0 then
			table.insert(ordered, id)
		end
	end
	for _, id in ordered do
		local m = Config.Missions[id]
		if m and m.giver == npc then
			local can, why = Rules.canStart(id, done, last, now)
			if can then
				local amount, first = Rules.payout(m.reward, done[id] or 0, id)
				st.offer = { id = id, npc = npc, at = os.clock(), extra = if chained then Rules.Offer.Chained else nil }
				return {
					convo = m.convo.offer, offer = id, reward = amount, time = m.time, first = first,
					repeatShare = if first then nil else Rules.Repeat.share,
				}, nil, 0
			elseif why == "cooldown" then
				local left = Rules.cooldownLeft(last[id], now, id)
				if left > wait then
					waitId, wait = id, left
				end
			end
		end
	end
	return nil, waitId, wait
end

-- One conversation (user, play test 2026-11-06: "if lets say you talk to someone + get a quest form them, dont make it
-- so players have to talk twice, just do it all in 1 convo"): an arrive (a talk / DELIVER reaching its person) or a
-- giver's thanks after a clear carries `next` = that person's offer when one of theirs can start now (the same fields
-- as a plain offer; st.offer is set for it, so MissionAccept takes it as usual). `reward` / `done` / `cleared` stay
-- what they were: the clear just paid.
local function onTalk(player: Player, npc: string): any
	if type(npc) ~= "string" or not Config.People[npc] then
		return { ok = false, reason = "far" }
	end
	local ok, reason = talkCheck(player, npc)
	if not ok then
		return { ok = false, reason = reason }
	end
	local st = stateOf(player)
	local a = st.active
	-- arriving at a talk target completes it (a DELIVER to a person too: its chase ended as they arrived)
	if a and (a.kind == "talk" or a.base == "talk") and a.target == npc then
		local m = Config.Missions[a.id]
		local id = a.id
		local amount, first = complete(player, st, npc)
		local res: any = { ok = true, npc = npc, convo = m.convo.arrive, done = true, mission = id, reward = amount, first = first }
		res.next = (offerFor(player, st, npc, true))
		return res
	end
	-- the giver of the running mission: a reminder
	if a and Config.Missions[a.id].giver == npc then
		return { ok = true, npc = npc, convo = Config.Missions[a.id].convo.progress, active = a.id }
	end
	-- just cleared one of theirs: their thanks (and their next offer in the same talk)
	local jd = st.justDone[npc]
	if jd then
		st.justDone[npc] = nil
		if os.clock() - jd.at <= Rules.Done.Window then
			local res: any = { ok = true, npc = npc, convo = Config.Missions[jd.id].convo.done, cleared = jd.id }
			res.next = (offerFor(player, st, npc, true))
			return res
		end
	end
	-- SKYDIVE 2026-11-22: a person who sells something (SkydiveConfig.Shop: JETT's parachute) offers it first while the player
	-- doesn't own it: a card with its price (TalkController / TalkPanel `price`); its ACCEPT buys it and starts their quest
	-- (onAccept), so it is one conversation
	local K = sky()
	if K and K.Enabled and K.Shop.Npc == npc then
		local SD = svc("SkydiveService")
		if SD and SD.owns and not SD:owns(player) then
			st.offer = { id = K.Shop.OfferId, npc = npc, at = os.clock(), extra = nil }
			return {
				ok = true, npc = npc, convo = K.Shop.Convo, offer = K.Shop.OfferId, price = K.Shop.Price, title = K.Shop.Title,
				icon = K.Shop.Icon,
			}
		end
	end
	-- an offer
	local offer, waitId, wait = offerFor(player, st, npc)
	if offer then
		-- a first offer with an intro (THE BOSS: his meeting lines, then his challenge): one conversation, once a session,
		-- the offer riding on it like an arrive's next offer (a chained offer's extra time to accept: both convos play first)
		local om = Config.Missions[offer.offer]
		local intro = om and om.convo.intro
		if offer.first and type(intro) == "string" and Config.Convos[intro] and not st.intros[offer.offer] then
			st.intros[offer.offer] = true
			if st.offer and st.offer.id == offer.offer then
				st.offer.extra = Rules.Offer.Chained
			end
			return { ok = true, npc = npc, convo = intro, next = offer }
		end
		offer.ok = true
		offer.npc = npc
		return offer
	end
	if waitId then
		return { ok = true, npc = npc, convo = Config.Missions[waitId].convo.done, wait = wait, cleared = waitId }
	end
	return { ok = true, npc = npc, convo = Config.Hello[npc] }
end

-- SKYDIVE 3 2026-11-26 (contract V3 3.1): right after LEAP OF FAITH starts at JETT, SkydiveService:intro(player, "talk"): the
-- film, the hold, the dive. Refused (a chase, a race ...): SkydiveService says why (a Notice); the quest stays active and the
-- launch pad still starts it. Under a pcall: the accept is never undone by it.
local function skyIntro(player: Player)
	local SD = svc("SkydiveService")
	if SD and SD.intro then
		local ok, err = pcall(SD.intro, SD, player, "talk")
		if not ok then
			warn("[MissionService] skydive intro:", err)
		end
	end
end

-- SKYDIVE 2026-11-22: ACCEPT on the parachute's card (SkydiveConfig.Shop.OfferId: not a mission): the same checks as a quest's
-- ACCEPT (the last talk's offer, not run out, still by the person), then SkydiveService:buy (the cash, once), then the seller's
-- quest starts when it can (Shop.StartsQuest)
local function acceptSale(player: Player, K: any)
	local st = stateOf(player)
	local offer = st.offer
	if not offer or offer.id ~= K.Shop.OfferId or os.clock() - offer.at > Rules.Offer.Expire + (offer.extra or 0) then
		notice(player, "talkAgain")
		return
	end
	local canTalk, whyNot = talkCheck(player, offer.npc)
	if not canTalk then
		notice(player, if whyNot == "far" then "closer" elseif whyNot == "busy" then "busy" else whyNot or "busy")
		return
	end
	local SD = svc("SkydiveService")
	if not SD or not SD.buy then
		return
	end
	local ok, why = SD:buy(player)
	if not ok then
		notice(player, if why == "cash" then "cash" else "busy")
		return
	end
	st.offer = nil
	local qid = K.Mission.Id
	local rec = record(player)
	if K.Shop.StartsQuest and Config.Missions[qid] and rec and Rules.canStart(qid, rec.done, rec.last, os.time()) then
		if start(player, st, qid) then
			skyIntro(player) -- SKYDIVE 3 2026-11-26: the intro right after the accept
		end
	end
end

local function onAccept(player: Player, id: string)
	local K = sky() -- (SKYDIVE 2026-11-22: the parachute's card)
	if K and K.Enabled and id == K.Shop.OfferId then
		acceptSale(player, K)
		return
	end
	local m = Config.Missions[id]
	if not m then
		return
	end
	local st = stateOf(player)
	local offer = st.offer
	if not offer or offer.id ~= id or os.clock() - offer.at > Rules.Offer.Expire + (offer.extra or 0) then
		pcall(function() require((script.Parent.Parent :: any).Lib.Notices).tell(player, "talkAgain") end) -- (UI/Notice: why ACCEPT did nothing)
		return
	end
	local canTalk, whyNot = talkCheck(player, m.giver)
	if not canTalk then
		pcall(function() require((script.Parent.Parent :: any).Lib.Notices).tell(player, if whyNot == "far" then "closer" elseif whyNot == "busy" then (if player:GetAttribute("RaceState") == "Lobby" then "lobby" elseif player:GetAttribute("RaceState") ~= nil then "racing" else "busy") else whyNot) end) -- (UI/Notice)
		return
	end
	local rec = record(player)
	if not Rules.canStart(id, rec and rec.done or {}, rec and rec.last or {}, os.time()) then
		pcall(function() require((script.Parent.Parent :: any).Lib.Notices).tell(player, "busy") end) -- (UI/Notice)
		return
	end
	if m.needs == "parachute" then -- SKYDIVE 2026-11-22: LEAP OF FAITH needs the parachute (a stale card can't start it without)
		local SD = svc("SkydiveService")
		if not (SD and SD.owns and SD:owns(player)) then
			notice(player, "buyFirst")
			return
		end
	end
	local started = start(player, st, id)
	if started and K and K.Enabled and id == K.Mission.Id then
		skyIntro(player) -- SKYDIVE 3 2026-11-26: LEAP OF FAITH's own card (the parachute owned): the intro right after the accept
	end
end

-- A `direct` mission (Missions.Config: no giver; THE BANK JOB, 2026-11-20) is started by another service, not by a talk:
-- Services/BankHeistService, when a player carries the bank's diamond out of the building. The same refusals as a talk's
-- (the tutorial, a race or its lobby, cuffed or held, no profile yet, its cooldown), except a chase of the player's own:
-- that one ends without a fine as this quest's chase starts (chaseStep). (ok, why?)
-- STORES 2 2026-11-23: `pay` (optional) = what THIS run pays on its clear in place of the quest's reward (a shop's
-- getaway: BankHeist.pay by the things carried out). Server-side only; left out, everything is as it was.
function MissionService.startDirect(player: Player, id: string, pay: number?): (boolean, string?)
	local m = Config.Missions[id]
	if not m or m.direct ~= true then
		return false, "unknown"
	end
	if player:GetAttribute("TutorialActive") then
		return false, "tutorial"
	end
	if player:GetAttribute("RaceState") ~= nil then
		return false, "busy"
	end
	if player:GetAttribute("Cuffed") ~= nil or held(player) then
		return false, "busy"
	end
	if not bodyOf(player) then
		return false, "busy"
	end
	local rec = record(player)
	if not rec then
		return false, "busy"
	end
	local can, why = Rules.canStart(id, rec.done, rec.last, os.time())
	if not can then
		return false, why
	end
	return start(player, stateOf(player), id, pay), nil
end

-- Seconds until a mission can be started again (0 = now; a mission never cleared: 0). nil while the profile isn't loaded.
function MissionService.cooldownLeft(player: Player, id: string): number?
	local rec = record(player)
	if not rec then
		return nil
	end
	if (rec.done[id] or 0) <= 0 then
		return 0
	end
	return Rules.cooldownLeft(rec.last[id], os.time(), id)
end

local function onQuit(player: Player)
	local st = states[player]
	if not st or not st.active then
		return
	end
	quit(player, st, nil)
end

local function sanitizeMissions(raw: any): any
	local out = { done = {}, last = {}, best = {} }
	if type(raw) ~= "table" then
		return out
	end
	local function each(src: any, dst: any, low: number, high: number, whole: boolean)
		if type(src) ~= "table" then
			return
		end
		local n = 0
		for id, v in src do
			if type(id) == "string" and #id <= 40 and type(v) == "number" and v == v and v >= low and v <= high then
				n += 1
				if n > 200 then
					break
				end
				dst[id] = if whole then math.floor(v) else v
			end
		end
	end
	each(raw.done, out.done, 0, 1e6, true)
	each(raw.last, out.last, 0, 4e9, true)
	each(raw.best, out.best, 0, 1e5, false)
	return out
end
MissionService.sanitize = sanitizeMissions -- (tests)

local function onPlayer(player: Player)
	local st = stateOf(player)
	local function onChar(char: Model)
		st.prev = nil
		local hum = char:WaitForChild("Humanoid", 10)
		if hum and hum:IsA("Humanoid") then
			table.insert(st.conns, hum.Died:Connect(function()
				if states[player] == st and st.active then
					fail(player, st, "died")
				end
			end))
		end
	end
	table.insert(st.conns, player.CharacterAdded:Connect(onChar))
	if player.Character then
		task.spawn(onChar, player.Character)
	end
	-- The saved clears to the client the moment the profile is in (2026-11-07, the user's fresh-profile test: "initially i
	-- still dont see any ! or npc quests thjey are all grey"): DataService:onReady drops the callback of a player whose
	-- session isn't made yet, and when our Start ran before DataService's (each service starts in its own thread) a player
	-- who was in already got no first "state": the client knew no saves (no "!", every person grey on the map) until a
	-- first quest's events sent one. Now: DataService's ProfileLoaded attribute (set once the profile is in), or onReady
	-- when the session is there; whichever comes first, once.
	local function ready()
		if states[player] ~= st or st.readySent then
			return
		end
		st.readySent = true
		sendState(player)
		if beatBoss(record(player)) then
			bossBadge(player, "join") -- (beat THE BOSS before: his badge, if they don't own it yet)
		end
	end
	if player:GetAttribute("ProfileLoaded") == true then
		task.spawn(ready)
	else
		local okSig, sig = pcall(function()
			return player:GetAttributeChangedSignal("ProfileLoaded") -- (the sims' stand-in players may not have it)
		end)
		if okSig and sig then
			table.insert(st.conns, sig:Connect(function()
				if player:GetAttribute("ProfileLoaded") == true then
					ready()
				end
			end))
		end
	end
	local DS = svc("DataService")
	if DS and DS.onReady then
		DS:onReady(player, ready)
	end
end

local function onLeave(player: Player)
	local st = states[player]
	if st then
		setJets(player, st, false)
		setFloor(player, st, nil)
		setRefill(player, st, false)
		for _, c in st.conns do
			c:Disconnect()
		end
	end
	states[player] = nil
	badgeTried[player] = nil
end

function MissionService:Init()
	Net.handle("MissionTalk", onTalk)
	Net.on("MissionAccept", onAccept)
	Net.on("MissionQuit", onQuit)
	local DS = svc("DataService")
	if DS and DS.addSanitizer then
		DS:addSanitizer(function(profile: any, raw: any)
			profile.missions = sanitizeMissions(type(raw) == "table" and raw.missions or nil)
		end, "MissionService")
	end
end

function MissionService:Start()
	started = true
	setupCollision()
	-- (groups registered by services that start after this one collide with everything until told: told here again)
	task.delay(5, setupCollision)
	task.delay(30, setupCollision)
	watchPlaces()
	buildAnchors()
	MissionsFolder.ChildAdded:Connect(function(c)
		if c.Name == "Places" then
			task.defer(watchPlaces)
		end
	end)
	MissionsFolder.ChildRemoved:Connect(function(c)
		if c.Name == "Places" then
			task.defer(watchPlaces)
		end
	end)
	-- the quest chases' cops (ChaseService.override, a hook in ChaseService); kept in front of any other override
	local CS = svc("ChaseService")
	if CS then
		local prev = CS.override
		CS.override = function(player: Player)
			local d, name = MissionService.chaseOverride(player)
			if d then
				return d, name
			end
			if type(prev) == "function" then
				return prev(player)
			end
			return nil, nil
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	Players.PlayerRemoving:Connect(onLeave)
	for _, p in Players:GetPlayers() do
		task.spawn(onPlayer, p)
	end
	-- groups registered after our Start (late services) collide with the anchors by default: once more later
	task.delay(5, setupCollision)
	task.spawn(function()
		local dt = 1 / Rules.Judge.Hz
		while true do
			task.wait(dt)
			MissionService:tick()
		end
	end)
end

-- Tests / tools
function MissionService.debug(player: Player): any
	local st = states[player]
	return st and st.active and {
		id = st.active.id, count = st.active.count, goal = st.active.goal, ring = st.active.ring, ends = st.active.ends,
		got = table.clone(st.active.got), lastRing = st.active.lastRing,
		cp = st.active.cp, pads = if st.active.pads then #st.active.pads else 0, falling = st.active.falling,
		padOrder = st.active.padOrder, roofs = st.active.roofCount,
		jets = st.jets, floor = st.floor, refill = st.refill, fellAt = st.active.fellAt,
		chase = st.active.chase and {
			on = st.active.chase.on, ended = st.active.chase.ended, counted = st.active.chase.counted,
			clock = st.active.chase.clock, stage = st.active.chase.stage, power = st.active.chase.power,
			speed = st.active.chase.speed, arrived = st.active.chase.arrived, from = st.active.chase.from,
			paused = st.active.chase.paused,
		} or nil,
	} or nil
end
function MissionService.places(): any
	return places
end
-- (tests) a quest over whose chase is still being ended (chaseLeftStep)
function MissionService.debugChaseLeft(player: Player): string?
	local st = states[player]
	return st and st.chaseLeft or nil
end
-- Studio only (coordinator, 2026-11-06; arcs 2026-11-07): mark what `id` needs as done, so a play test can start it without
-- playing what comes before: the missions before it in its own arc, or for THE BOSS's GETAWAY (unlock "arcs") every arc's
-- missions. In a play test, Server view:
--   require(game.ServerScriptService.Services.MissionService).debugSkipTo(game.Players:GetPlayers()[1], "getaway")
-- Only adds clears (never removes any), never pays, and is refused outside Studio.
function MissionService.debugSkipTo(player: Player, id: string): string
	if not game:GetService("RunService"):IsStudio() then
		return "refused: Studio only"
	end
	local target = Config.Missions[id]
	if not target then
		return "no mission " .. tostring(id)
	end
	local rec = record(player)
	if not rec then
		return "no profile yet"
	end
	local n = 0
	for _, mid in Config.Order do
		if mid == id then
			break
		end
		local m = Config.Missions[mid]
		local needed = m ~= nil and ((target.unlock == "arcs" and m.arc ~= nil) or (target.arc ~= nil and m.arc == target.arc))
		if needed and not rec.done[mid] then
			rec.done[mid] = 1
			n += 1
		end
	end
	sendState(player)
	return string.format("%d missions marked done before %s", n, id)
end
function MissionService.reloadPlaces()
	loadPlaces(true)
end

return MissionService
