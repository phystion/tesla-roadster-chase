--!strict
--[[
	PoliceService (chase agent): server-driven police cars, roadblocks, spike strips and
	spin-outs. Police are Shared/CarPhysics chassis (makeChassis) named
	Police_<n> in workspace.Cars with attributes Police, NoStick, TopSpeed, Accel; the server
	owns their physics and steps them every PreSimulation. PoliceController (client) builds
	their visuals and the roadblock cruisers; EffectsController draws spikes.

	AI
	  far or unseen  road route (CarPhysics.autopilot) to where the target was last seen;
	                 from RadioPing heats the radio reveals the real position now and then.
	  seen, close    direct pursuit with lead; inside RamRange aim at the car itself; every
	                 other cop flanks; within reach cops dodge traffic by TrafficAwareness.
	  stunts         while the target is airborne or on a Stick surface they regroup on the
	                 road below at RegroupSpeed (they can't follow loops, walls, jumps).
	  flying         (2026-10-20, cop cars fly too) a target that FLIES (attribute Flying,
	                 or high above the ground) is followed into the air on the jets (model
	                 attribute Flying, CarPhysics.fly); they land once it has been down a moment,
	                 beside it on clear ground, never on it or on any car (2026-11-07,
	                 PoliceFlightConfig.Clear: PoliceRoof.besideThem / settle).
	  roofs          (2026-10-23) a target on a building roof: up to Flyers cops fly up on the
	                 jets, land near them and chase on the roof; the rest wait below; they
	                 fly back down when the target leaves (Lib/PoliceRoof,
	                 Shared/PoliceFlightConfig; called first in think). A high-roof chase
	                 (PoliceFlightConfig.HighRoofs: THE BOSS's GETAWAY) measures "left behind"
	                 flat while the target is up on a roof (manage: PoliceRoof.recycleDistance).
	  on foot        a thief out of their car is chased on foot (ChaseService.bodyOf);
	                 spikes, rams and speeding only count for players driving.
	  oncoming       (2026-10-28, EXTREME / INSANE: Difficulty.Oncoming) extra cops spawned
	                 ahead on the road a fast-driving target is on, in their lane, that come
	                 head-on at them and commit inside Oncoming.Commit (a late swerve dodges);
	                 past the target they join the pack, or drive off if it is full.
	                 Since 2026-10-30 (HARD too) Oncoming.Teleport.Share of them are instead
	                 teleported straight into the target's path, already driving at them, on a road
	                 or open ground (the only kind off-road): teleOncomingPoint.
	  teleports      (2026-10-30, user: "if the player goes too far from the police then the police
	                 teleport a little closer rather than having to catch up by driving all the
	                 way") a pursuer Recycle.Far+ studs from its target for Recycle.After s is moved
	                 (landPoint) to Recycle.Land studs from them, where they can't see it appear
	                 (behind / beside them, or round a corner ahead with Recycle.Ahead), on a road or,
	                 off-road, on open ground, already driving at their speed; one per Recycle.Every s
	                 per chase. No spot: replaced as before (the spawn loop).
	  off the road   (2026-11-02, user: "when a player goes off the road, the police just drive back to
	                 the roads for some reason. This doesnt make sense since this is an open world and
	                 the players can drive anywhere to run") with the target or the cop off the road the
	                 "road route" above is the straight line across open ground instead, round what can't
	                 be driven through (Lib/PoliceOffroad); new and teleported cops land on open ground near
	                 them; one blocked for long (the Ring's sound wall) is teleported closer. Props (trees,
	                 lamps, signs: cars run them over) don't hide anyone from a cop any more.
	  blocking       Precise.Flank / CutIn (HARD and up): how far out they flank / cut in ahead.
	  spin-outs      traffic crashes: SpinUntil/SpinDir (CarPhysics spins them),
	                 blind and harmless while spinning; the player responsible gets a takedown.
	Difficulty (2026-10-20): every number that makes the police harder comes from the chased
	player's ChaseConfig.Difficulty table (Units, TopSpeed, Accel, TrafficAwareness and
	RadioPing per escalation level, DirectRange, RamRange, CatchUpBoost, Fly / FlySpeed,
	Roadblocks); patrols use Normal level 1. Server cap ChaseConfig.Chase.GlobalPoliceCap.
	Patrols no longer start chases (a chase is the player's choice). ArrestService stops a
	cop next to the player (holdCop) while its officer makes the arrest.
	Per-player cops (2026-10-29, Shared/CopView): model attribute ChaseOf = the UserId of the player
	whose chase a cop is part of (kept while it drives off afterwards; 0 = a patrol). Clients show and
	touch only their own (or, as a passenger, the driver's); here only a player's own cops observe
	them (the pull-over, the pot's range), stand next to them for an arrest (nearestCop with a player),
	bump them or get rammed by them, and only their own roadblock's spikes hit them. A cop can still
	bounce off another player's car on the server (it is that car's owner who passes through it).
	  PoliceService:nearestCop(pos, maxDist, player?) -> Cop? (player: only that player's cops) ; PoliceService:holdCop(cop, on)

	API (ChaseService / TrafficService)
	  PoliceService:observe(player, pos) -> (seen, nearestActiveCopDistance)
	  PoliceService:release(player)               chase over: its cops drive off
	  PoliceService:cops() -> { Cop }             { model, chassis, sim, target }
	  PoliceService:trafficHit(cop, speed)        TrafficService: cop overlapped a traffic car
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ChaseConfig = require(Shared:WaitForChild("ChaseConfig"))
local CarPhysics = require(Shared:WaitForChild("CarPhysics"))
local Traffic = require(Shared:WaitForChild("Traffic"))
local Net = require(Shared:WaitForChild("Net"))
local SafeZone = require(Shared:WaitForChild("SafeZone"))
local PoliceRoof = require(script.Parent.Parent:WaitForChild("Lib"):WaitForChild("PoliceRoof"))
local PoliceFlightConfig = require(Shared:WaitForChild("PoliceFlightConfig"))
local PoliceOffroad = require(script.Parent.Parent:WaitForChild("Lib"):WaitForChild("PoliceOffroad"))

local CC = ChaseConfig
local P = CC.Police
local PoliceService = {}

local GROUP = "Police"

export type Cop = {
	id: number,
	model: Model,
	streamFor: Player?, -- who always has this cop (syncStreaming)
	chassis: BasePart,
	sim: any,
	target: Player?,
	mode: string, -- "pursuit" | "patrol" | "leave"
	spawnedAt: number,
	flank: number,
	aim: Vector3?,
	aimSpeed: number,
	useRoute: boolean,
	routeTarget: Vector3?,
	routeAt: number,
	progressPos: Vector3,
	progressAt: number,
	flippedSince: number?,
	reverseUntil: number,
	reverseSteer: number,
	slowUntil: number,
	dodge: number,
	dodgeUntil: number,
	lastTakedown: number,
	ramAt: number,
	knockAt: number, -- last time a player's car flung it (knockCop)
	touchCar: Model?, -- the car it chases while close enough to touch it (think; drive: no humping)
	touchAt: number, -- last time it touched that car (drive: Police.TouchCalm)
	leaveAt: number,
	sees: { [Player]: boolean },
	flying: boolean,
	flyAim: Vector3?,
	flySpeed: number,
	landAt: number,
	holding: boolean,
	-- roof chases (Lib/PoliceRoof)
	air: any?,
	onRoof: any?,
	roofCareful: boolean?,
	roofRetryAt: number?,
	roofDownSince: number?,
	leaveFly: Vector3?,
	-- lazy difficulties (ChaseConfig.FirstNormal ThinkInterval / FollowGap)
	gentle: boolean?,
	nextThink: number?,
	-- an oncoming cop (Difficulty.Oncoming): spawned ahead, coming the other way; passedAt once
	-- it is past its target (then an ordinary pursuer, or sent off when the pack is full)
	oncoming: boolean?,
	passedAt: number?,
	farSince: number?, -- os.clock() since it has been Recycle.Far+ from its target
	noSpot: boolean?, -- its teleport closer (Recycle.Land) found no spot: replaced instead
	-- off the road (Lib/PoliceOffroad)
	road: any?, -- what is under it
	wayAt: number?,
	wayDir: Vector3?, -- the way round while the straight line is blocked
	waySide: number?,
	wayRoom: number?,
	wayBest: number?,
	wayBestAt: number?,
	wayOffUntil: number?,
	trapped: boolean?, -- blocked for long: teleported closer (manage)
	seenReached: Vector3?, -- the last sighting it has been to
	-- (2026-11-05 audit, long chases)
	heldSince: number?, -- manage: first seen holding (a hold with no arrest going on lets go after HOLD_LIMIT s)
	anchorPos: Vector3?, -- think: where it was when it last covered STUCK_GROUND studs...
	anchorAt: number?, -- ...and when
	stuckOut: boolean?, -- no ground covered for STUCK_OUT s while after a moving player: teleported closer (manage)
	regroupAt: number?, -- the last think it regrouped under a stunt (it waits there: not stuck)
}

local cops: { Cop } = {}
local nextId = 0
local folder: Folder? = nil
local fxFolder: Folder
local services: { [string]: any } = {}
local graph: any = nil
local lastSpawn: { [Player]: number } = {}
local lastOncoming: { [Player]: number } = {}
local lastWarp: { [Player]: number } = {} -- the last teleport closer (Recycle.Land) per chased player
local lastRoadblock: { [Player]: number } = {}
local lastPing: { [Player]: number } = {}
local roadblocks: { any } = {}
local spikeHits: { [Instance]: { [Player]: boolean } } = {}
local carPrev: { [Player]: Vector3 } = {}
local velPrev: { [Player]: Vector3 } = {} -- the car's velocity at the last contacts check (a cop's shove)
-- (PoliceController's chassis boxes, 1 stud bigger all round: touching or about to)
local BUMP_ME, BUMP_COP = Vector2.new(4.6, 8.6), Vector2.new(4.6, 8.4)
-- long chases (2026-11-05 audit; user: "theres absolutely no bug if a player spends a really long time on a chase, and cops always will follow
-- them and not randomly stop")
local HOLD_LIMIT = 15 -- s a cop stays held with no arrest of its player going on (manage)
local STUCK_OUT, STUCK_GROUND = 12, 40 -- no STUCK_GROUND studs covered in STUCK_OUT s while after a moving player: stuck (think)
local PARKED_BELOW = 12 -- studs/s: a player this slow with the wheels down is parked: nothing round them counts as a stunt
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true
local boxParams = OverlapParams.new() -- teleport spots (clearAt): the rays' exclusions + terrain and roads
boxParams.FilterType = Enum.RaycastFilterType.Exclude
boxParams.RespectCanCollide = true
local roadsFolder: Instance? = nil -- workspace.Map.Roads (standAt)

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

local function flat(v: Vector3): Vector3
	return CarPhysics.flat(v)
end

local function roads(): any
	if graph then
		return graph
	end
	local m = Shared:FindFirstChild("RoadNetwork")
	if m then
		local ok, RN = pcall(require, m)
		if ok and type(RN) == "table" then
			graph = Traffic.graph(RN)
		end
	end
	return graph
end

local function refreshRayFilter()
	local list: { Instance } = { fxFolder }
	for _, name in { "Cars", "LocalTraffic", "LocalEffects" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	rayParams.FilterDescendantsInstances = list
	-- (a landing spot may slope or sit on a ramp: only what stands on the ground blocks it)
	local box = table.clone(list)
	table.insert(box, workspace.Terrain)
	local map = workspace:FindFirstChild("Map")
	roadsFolder = map and map:FindFirstChild("Roads")
	if roadsFolder then
		table.insert(box, roadsFolder)
	end
	boxParams.FilterDescendantsInstances = box
end

local function carOf(player: Player): Model?
	local CS = svc("ChaseService")
	return if CS then CS:carOf(player) else nil
end

-- Where the player is: the car they sit in, or their character on foot.
local function bodyOf(player: Player): BasePart?
	local CS = svc("ChaseService")
	return if CS and CS.bodyOf then CS:bodyOf(player) else nil
end

-- Their own car, only while they drive it (spikes, rams, speeding, roadblocks).
local function drivingCar(player: Player): Model?
	local CH = svc("CharacterService")
	if CH and CH.isDriving and not CH:isDriving(player) then
		return nil
	end
	return carOf(player)
end

local function heatOf(player: Player): number
	local CS = svc("ChaseService")
	return if CS then CS:heatOf(player) else 0
end

-- The difficulty table and escalation level driving a cop after `player` (patrols: Normal 1).
local function profileFor(player: Player?): (any, number)
	if not player then
		return CC.Difficulty.Normal, 1
	end
	local CS = svc("ChaseService")
	local d = CS and CS.difficultyOf and CS:difficultyOf(player)
	return d or CC.Difficulty.Normal, math.clamp(heatOf(player), 1, CC.MaxHeat)
end

-- (2026-11-06, escalation: Difficulty.Sharpen[level] moves a lazy difficulty's aim, LeadScale / BlockScale toward 1 and ThinkInterval toward
-- none, that far toward a HARD cop's as the chase's level rises)
local function sharpen(D: any, heat: number): number
	local s = D.Sharpen
	return if type(s) == "table" then (s[heat] or s[#s] or 0) else 0
end
local function lazyToward(v: number?, D: any, heat: number, extra: number?): number
	local base = v or 1
	return base + (1 - base) * math.min(1, sharpen(D, heat) + (extra or 0)) -- (extra: a stock car's Sharpen step, 2026-11-06)
end

-- A stock car's steps now (ChaseService:stock, Difficulty.StockSteps / NoPass, 2026-11-06; neutral without a chase)
local NO_STOCK = CC.stockNow(nil, 0, 0, 0)
local function stockOf(player: Player?): any
	local CS = player and svc("ChaseService")
	return if CS and CS.stock then CS:stock(player :: Player) else NO_STOCK
end
-- Overtime (ChaseService:overtime, Difficulty.Overtime): extra cops, extra oncoming cops past the last level; and a stock car's (StockSteps)
local function overtimeOf(player: Player): (number, number)
	local CS = svc("ChaseService")
	local units, oncoming = 0, 0
	if CS and CS.overtime then
		units, oncoming = CS:overtime(player)
	end
	local S = stockOf(player)
	return units + S.Units, oncoming + S.Oncoming
end
-- This chase's cops fly after a flying target: Difficulty.Fly (4 and 5 stars), or a stock car's step (HARD from 3:00, 2026-11-06: StockSteps Fly)
local function fliesAfter(player: Player?): boolean
	return (profileFor(player)).Fly == true or stockOf(player).Fly == true
end

-- Teleports by helicopter (2026-11-14, user: "when the player is followed by the helicopter make it so that the police navigate
-- to the player more. for the current teleport system that means that dont make them teleport as much and then make them teleport
-- as normal as they do now when helicopter follows"; Shared/HeliConfig.Teleports, Services/HeliService): with no helicopter over
-- the player a left-behind cop is teleported closer only after After x as long and one per Every x as long, and OncomingShare x as
-- many oncoming cops are teleported into their path; with one following, the difficulty's own numbers (as before).
local HeliConfig = require(Shared:WaitForChild("HeliConfig"))
local thinned: { [any]: any } = setmetatable({}, { __mode = "k" }) :: any
local function heliThins(player: Player?): boolean
	local HS = svc("HeliService")
	return player ~= nil and HS ~= nil and HS.thins ~= nil and HS:thins(player) == true
end
local function recycleOf(player: Player?, R: any): any
	if type(R) ~= "table" or not heliThins(player) then
		return R
	end
	local s = thinned[R]
	if not s then
		s = table.clone(R)
		s.After = (R.After or 2) * HeliConfig.Teleports.After
		s.Every = (R.Every or 2) * HeliConfig.Teleports.Every
		thinned[R] = s
	end
	return s
end
PoliceService.recycleOf = recycleOf -- (tests)

local function ground(pos: Vector3): Vector3?
	local res = workspace:Raycast(pos + Vector3.new(0, 30, 0), Vector3.new(0, -120, 0), rayParams)
	return if res then res.Position else nil
end

-- TUNNELS 2026-11-23 (contract T1b, [update 2 tree/map-expansion/79_tunnels.lua): roads under the ground. Their edges
-- carry `under` (RoadNetwork's TUNNELS block); a car dropped onto one by `ground` (a ray from 30 over it) would land on the
-- ground or a roof above it, so the spawn helpers skip them. Off (exactly as before) in a place without Map.MXLand.Tunnels.
local function tunnelsStand(): boolean
	local map = workspace:FindFirstChild("Map")
	local land = map and map:FindFirstChild("MXLand")
	return land ~= nil and land:FindFirstChild("Tunnels") ~= nil
end
-- a node whose every road is under the ground
local function underNode(g: any, name: string): boolean
	local links = g.adj[name]
	if not links or #links == 0 then
		return false
	end
	for _, link in links do
		if not (link.edge.src and link.edge.src.under) then
			return false
		end
	end
	return true
end
local function underEdge(e: any): boolean
	return e ~= nil and e.src ~= nil and e.src.under == true
end

-- Nothing hides b from a. Trees, lamp posts and signs don't: until 2026-11-02 every trunk on the line sent a
-- cop back to its road route, so off the road they turned back again and again.
local function lineOfSight(a: Vector3, b: Vector3): boolean
	local from = a + Vector3.new(0, 2.5, 0)
	local left = b - a
	for _ = 1, 6 do
		local res = workspace:Raycast(from, left, rayParams)
		if not res then
			return true
		end
		if not PoliceOffroad.isProp(res.Instance) then
			return false
		end
		local dir = left.Unit
		left -= dir * (res.Distance + 0.5)
		if left:Dot(dir) <= 0 then
			return true
		end
		from = res.Position + dir * 0.5
	end
	return false
end

local function spinning(cop: Cop): boolean
	local u = cop.model:GetAttribute("SpinUntil")
	return type(u) == "number" and u > serverNow()
end

-- flung by a player's car and still tumbling (knockCop; CarPhysics puts it back on its wheels)
local function wrecked(cop: Cop): boolean
	return CarPhysics.isWrecked(cop.sim)
end

-- Only the player a cop chases always has it. Anyone else gets it like any other model, when near: CopView hides other
-- players' cops anyway, and a far patrol is on nobody's screen.
local function syncStreaming(cop: Cop)
	if cop.streamFor ~= cop.target then
		if cop.streamFor then
			pcall(cop.model.RemovePersistentPlayer, cop.model, cop.streamFor)
		end
		if cop.target then
			pcall(cop.model.AddPersistentPlayer, cop.model, cop.target)
		end
		cop.streamFor = cop.target
	end
end

-- Spawning -----------------------------------------------------------------------------

local function spawnCop(at: CFrame, target: Player?, mode: string): Cop?
	if not folder then
		return nil
	end
	nextId += 1
	local model = CarPhysics.makeChassis("Police_" .. nextId)
	local ch = model.PrimaryPart :: BasePart
	ch.CollisionGroup = GROUP
	model:SetAttribute("Police", true)
	model:SetAttribute("NoStick", true)
	local D, heat = profileFor(target)
	model:SetAttribute("TopSpeed", D.TopSpeed[heat])
	model:SetAttribute("Accel", D.Accel[heat])
	model:SetAttribute("Heat", heat)
	model:SetAttribute("Mode", mode)
	model:SetAttribute("TargetId", if target then target.UserId else 0)
	model:SetAttribute("ChaseOf", if target then target.UserId else 0) -- whose cop it is (Shared/CopView)
	model.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
	if target then
		model:AddPersistentPlayer(target)
	end
	local ride = model:GetAttribute("RideHeight") or CarPhysics.config.RideHeight
	model:PivotTo(at + Vector3.new(0, ride + 0.3, 0))
	model.Parent = folder
	pcall(function()
		ch:SetNetworkOwner(nil)
	end)
	local cop: Cop = {
		id = nextId,
		model = model,
		chassis = ch,
		sim = CarPhysics.offWire(CarPhysics.new(model)),
		target = target,
		streamFor = target,
		mode = mode,
		spawnedAt = os.clock(),
		flank = if nextId % 2 == 0 then 1 else -1,
		aim = nil,
		aimSpeed = 0,
		useRoute = true,
		routeTarget = nil,
		routeAt = 0,
		progressPos = ch.Position,
		progressAt = os.clock(),
		reverseUntil = 0,
		reverseSteer = 0,
		slowUntil = 0,
		dodge = 0,
		dodgeUntil = 0,
		lastTakedown = -math.huge,
		ramAt = -math.huge,
		knockAt = -math.huge,
		touchAt = -math.huge,
		leaveAt = 0,
		sees = {},
		flying = false,
		flyAim = nil,
		flySpeed = 0,
		landAt = 0,
		holding = false,
	}
	table.insert(cops, cop)
	return cop
end

-- Remove a cop. `fade`: the clients fade its body out over ~1 s first (attribute FadeOut =
-- server time; PoliceController), the chassis stops in place meanwhile (user: "after some time
-- if they cant just fade out" instead of popping away).
local FADE_SECONDS = 1.1
local FADE_NEAR = 450 -- a player this close could be looking: fade; else remove at once
PoliceService.debugRemovals = {} -- removal reason -> count (tests)
PoliceService.debugRemovalLog = {} -- the last 40 removals
local function logRemoval(text: string)
	table.insert(PoliceService.debugRemovalLog, text)
	if #PoliceService.debugRemovalLog > 40 then
		table.remove(PoliceService.debugRemovalLog, 1)
	end
end
local function despawn(cop: Cop, fade: boolean?)
	local i = table.find(cops, cop)
	if i then
		table.remove(cops, i)
	end
	if fade and cop.model.Parent and cop.chassis.Parent then
		cop.model:SetAttribute("FadeOut", workspace:GetServerTimeNow())
		cop.model:SetAttribute("Mode", "leave")
		pcall(function()
			cop.chassis.Anchored = true
		end)
		task.delay(FADE_SECONDS, function()
			cop.model:Destroy()
		end)
	else
		cop.model:Destroy()
	end
end

-- A road point `minD..maxD` from pos, preferring PoliceSpawn parts, else road nodes. `ahead` (a unit
-- direction, optional): only points in front of it (within ~75 degrees) when there are any.
local function spawnPointNear(pos: Vector3, minD: number, maxD: number, rng: Random, ahead: Vector3?): CFrame?
	local options = {}
	for _, inst in CollectionService:GetTagged("PoliceSpawn") do
		if inst:IsA("BasePart") then
			local d = (inst.Position - pos).Magnitude
			if d >= minD and d <= maxD then
				table.insert(options, inst.CFrame)
			end
		end
	end
	local g = roads()
	if #options == 0 and g then
		local tun = tunnelsStand() -- TUNNELS 2026-11-23: no spawn on a node under the ground
		for name, p in g.nodes do
			local d = (Vector3.new(p.X, pos.Y, p.Z) - pos).Magnitude
			if d >= minD and d <= maxD and #(g.adj[name] or {}) > 0 and not (tun and underNode(g, name)) then
				local q = p + Vector3.new(0, g.top, 0)
				table.insert(options, CFrame.lookAt(q, q + flat(pos - q)))
			end
		end
	end
	if #options == 0 then
		return nil
	end
	if ahead then
		local front = {}
		for _, o in options do
			if flat(o.Position - pos):Dot(ahead) > 0.25 then
				table.insert(front, o)
			end
		end
		if #front > 0 then
			options = front
		end
	end
	local cf = options[rng:NextInteger(1, #options)]
	local hit = ground(cf.Position)
	if hit then
		cf = CFrame.lookAt(hit, hit + flat(pos - hit))
	end
	return cf
end

local rng = Random.new()

-- Where an oncoming cop (Difficulty.Oncoming) starts: O.Ahead studs along the road the player is
-- driving (Traffic.ahead, straight on at junctions), in their lane (their offset from the road's
-- centre line), facing them. Only while they drive O.MinSpeed+ on the ground, on a road that runs
-- on fairly straight ahead (the cop shows up in front, not round a corner), outside safe zones.
local function oncomingPoint(player: Player, O: any): CFrame?
	local car = drivingCar(player)
	local ch = car and car.PrimaryPart
	local g = roads()
	if not ch or not g or car:GetAttribute("Flying") == true then
		return nil
	end
	local pos = ch.Position
	local v = ch.AssemblyLinearVelocity
	local hv = Vector3.new(v.X, 0, v.Z)
	if hv.Magnitude < (O.MinSpeed or 60) or not workspace:Raycast(pos, Vector3.new(0, -9, 0), rayParams) then
		return nil
	end
	local heading = hv.Unit
	local d = rng:NextNumber(O.Ahead[1], O.Ahead[2])
	local a = Traffic.ahead(g, pos, heading, d, 30)
	if not a or (underEdge(a.edge) and tunnelsStand()) then -- TUNNELS 2026-11-23: none ahead under the ground
		return nil
	end
	local to = a.point - pos
	local straight = Vector3.new(to.X, 0, to.Z)
	-- (Traffic.ahead skips edges too short for its junction clearance, so it can land well past d)
	if straight.Magnitude < d * 0.75 or straight.Magnitude > d * 1.3 or flat(straight):Dot(heading) < 0.8 or SafeZone.at(a.point) then
		return nil
	end
	-- the player's lane: their offset right of the centre line of the road they are on
	local near, e = Traffic.nearestOnRoad(g, pos)
	local side = 0
	if e then
		local dir = flat(g.nodes[e.b] - g.nodes[e.a])
		if dir:Dot(heading) < 0 then
			dir = -dir
		end
		side = math.clamp((pos - near):Dot(dir:Cross(Vector3.yAxis)), -(a.width or 20) / 2 + 4, (a.width or 20) / 2 - 4)
	end
	local fwd = if a.dir:Dot(heading) >= 0 then a.dir else -a.dir
	local p = a.point + fwd:Cross(Vector3.yAxis) * side
	local hit = ground(p)
	if not hit then
		return nil
	end
	return CFrame.lookAt(hit, hit - fwd)
end

-- Teleports (2026-10-30; the header's "teleports" and "oncoming") ------------------------------

local CAR_BOX = Vector3.new(7, 5, 15) -- a cop car with a little room round it (clearAt)
local VIEW_COS = math.cos(math.rad(75)) -- a chase camera shows about this far either side of the heading
-- studs from the player's own ground: when they are on a road / off-road (45 until 2026-11-02: with the player
-- on a hill top no ground in reach counted, so the cops kept spawning on far roads instead; 90 is about what
-- standAt looks at)
local SAME_LEVEL, SAME_HILL = 15, 90
local LAND_TRIES = 28 -- spots checked at most per teleport
local LAND_PER_TICK = 2 -- landing-spot searches per manage tick, server-wide (each 0.5 .. ~12 ms)
-- a teleported oncoming cop: { distance x, degrees off their heading } tried in turn (never under 0.9 x:
-- it comes at them at ~100 studs/s, so even 0.9 x Ahead[1] leaves ~2 s to swerve)
local TELE_TRIES = { { 1, 0 }, { 0.9, 0 }, { 1.12, 0 }, { 1, 5 }, { 1, -5 }, { 1.25, 0 } }

PoliceService.debugWarps = {} -- kind -> count (tests): catchup, catchupNone, oncomingTeleport, oncomingRoad, spawnOpen
PoliceService.debugWarpLog = {} -- the last 30 teleports
local function noteWarp(kind: string, text: string?)
	PoliceService.debugWarps[kind] = (PoliceService.debugWarps[kind] or 0) + 1
	if text then
		table.insert(PoliceService.debugWarpLog, ("%.1f %s %s"):format(os.clock(), kind, text))
		if #PoliceService.debugWarpLog > 30 then
			table.remove(PoliceService.debugWarpLog, 1)
		end
	end
end

-- Ground a car can stand on at (x, z) round height y: a road (Map.Roads) or terrain that isn't water;
-- never a roof, a prop or a building. -> the point, or nil.
local function standAt(x: number, z: number, y: number): Vector3?
	local res = workspace:Raycast(Vector3.new(x, y + 60, z), Vector3.new(0, -160, 0), rayParams)
	if not res then
		return nil
	end
	if res.Instance == workspace.Terrain then
		if res.Material == Enum.Material.Water then
			return nil
		end
		return res.Position
	end
	if roadsFolder and res.Instance:IsDescendantOf(roadsFolder) then
		return res.Position
	end
	return nil
end

-- The height of the ground under pos, and whether it is a road.
local function groundLevel(pos: Vector3): (number?, boolean)
	local res = workspace:Raycast(pos + Vector3.new(0, 2, 0), Vector3.new(0, -400, 0), rayParams)
	if not res then
		return nil, false
	end
	return res.Position.Y, roadsFolder ~= nil and res.Instance:IsDescendantOf(roadsFolder)
end

-- Police.RoadFirst (2026-11-14): should this cop, who sees its target inside DirectRange, take the roads to them instead of driving
-- straight at them? Yes while both are on a road, more than Beyond apart, and a point of the straight line between them is not road.
local function roadFirst(cop: any, player: Player, pos: Vector3, tpos: Vector3, dist: number, now: number): boolean
	local RF = P.RoadFirst
	if not RF or dist <= RF.Beyond then
		cop.roadFirst = nil
		return false
	end
	if cop.roadFirstAt and now - cop.roadFirstAt < RF.Every then
		return cop.roadFirst == true
	end
	cop.roadFirstAt = now
	local take = false
	local ty, tRoad = groundLevel(tpos)
	if tRoad and ty and tpos.Y - ty <= RF.Low and select(2, groundLevel(pos)) and not PoliceOffroad.targetOff(player) then
		local top = math.max(pos.Y, tpos.Y) + 20
		for _, k in RF.Samples do
			local p = pos:Lerp(tpos, k)
			if not select(2, groundLevel(Vector3.new(p.X, top, p.Z))) then
				take = true
				break
			end
		end
	end
	cop.roadFirst = take
	return take
end

-- Nothing standing where a cop car would be at p, facing `look`.
local function clearAt(p: Vector3, look: Vector3): boolean
	local c = p + Vector3.new(0, 3.5, 0)
	return #workspace:GetPartBoundsInBox(CFrame.lookAt(c, c + look), CAR_BOX, boxParams) == 0
end

-- No cop, player or traffic car on the spot.
local function roomAt(p: Vector3): boolean
	for _, cop in cops do
		if (cop.chassis.Position - p).Magnitude < 20 then
			return false
		end
	end
	for _, pl in Players:GetPlayers() do
		local body = bodyOf(pl)
		if body and (body.Position - p).Magnitude < 25 then
			return false
		end
	end
	local TS = svc("TrafficService")
	return not (TS and TS.query and #TS:query(p, 14) > 0)
end

-- Would the player at tpos, looking along `heading`, see a car appear at p? Their camera shows about
-- VIEW_COS either side of the heading; past that, or out of line of sight, it pops in unseen.
local function seenFrom(tpos: Vector3, heading: Vector3, p: Vector3): boolean
	local dx, dz = p.X - tpos.X, p.Z - tpos.Z
	if dx * dx + dz * dz > 1 and flat(p - tpos):Dot(heading) < VIEW_COS then
		return false
	end
	return lineOfSight(tpos, p)
end

-- The player's position, heading (where they drive, else where they face) and their ground's height
-- and kind (road / open ground: the height tolerance for spots).
local function targetFrame(player: Player): (Vector3?, Vector3, number, number)
	local body = bodyOf(player)
	if not body then
		return nil, Vector3.zero, 0, 0
	end
	local v = body.AssemblyLinearVelocity
	local hv = Vector3.new(v.X, 0, v.Z)
	local heading = if hv.Magnitude > 15 then hv.Unit else flat(body.CFrame.LookVector)
	local refY, onRoad = groundLevel(body.Position)
	if not refY then
		return nil, heading, 0, 0
	end
	return body.Position, heading, refY, if onRoad then SAME_LEVEL else SAME_HILL
end

-- Where a left-behind cop lands (Recycle.Land): lo..hi studs from the player at their level, where they
-- can't see it appear, with room for the car: along their road behind them, any junction in the band
-- (side streets), or open ground round them (off-road). Behind / beside them first; with `ahead` also in
-- front of them where something hides it (round a corner). Facing them (along its road when on one).
-- A player on a road: a road first. Off the road: open ground first, a spot with nothing solid between them
-- if there is one (2026-11-02: on the Ring, its sound wall kept a landed cop from ever getting to them).
local function landPoint(player: Player, lo: number, hi: number, ahead: boolean): CFrame?
	local tpos, heading, refY, tol = targetFrame(player)
	if not tpos or SafeZone.stopsPolice(tpos) then
		return nil -- (the landing spot itself is never in a safe zone: below)
	end
	local onRoad = tol == SAME_LEVEL
	local mid = (lo + hi) / 2
	local list = {}
	local function add(p: Vector3, dir: Vector3?, road: boolean)
		local dx, dz = p.X - tpos.X, p.Z - tpos.Z
		local dist = math.sqrt(dx * dx + dz * dz)
		local dot = flat(p - tpos):Dot(heading)
		if dist < lo * 0.85 or dist > hi * 1.15 or (dot > 0.3 and not ahead) then
			return
		end
		local side = if dot < -0.3 then (if ahead then 1 else 1.5) elseif dot <= 0.3 then 1 else 1.2
		table.insert(list, {
			p = p,
			dir = dir,
			score = (if road == onRoad then 2 else 0) + side - math.abs(dist - mid) / math.max(1, hi - lo) + rng:NextNumber() * 0.8,
		})
	end
	local g = roads()
	if g then
		for _, d in { mid, lo, hi } do
			local a = Traffic.ahead(g, tpos, -heading, d, 30)
			if a then
				add(a.point, a.dir, true)
			end
			local b = ahead and Traffic.ahead(g, tpos, heading, d, 30)
			if b then
				add(b.point, b.dir, true)
			end
		end
		for name, p in g.nodes do
			local dx, dz = p.X - tpos.X, p.Z - tpos.Z
			local dd = dx * dx + dz * dz
			local links = g.adj[name]
			if dd >= lo * lo and dd <= hi * hi and links and #links > 0 and math.abs(p.Y + g.top - refY) <= tol then
				-- the road out of it that heads most toward them
				local toP, best, bestDot = flat(tpos - p), nil, -2
				for _, link in links do
					local dir = flat(g.nodes[link.other] - p)
					if dir:Dot(toP) > bestDot then
						best, bestDot = dir, dir:Dot(toP)
					end
				end
				add(p + Vector3.new(0, g.top, 0), best, true)
			end
		end
	end
	for i = 0, 11 do
		local dir = CFrame.Angles(0, math.rad(i * 30), 0) * heading
		for _, d in { mid, (lo + mid) / 2, (mid + hi) / 2 } do
			add(tpos + dir * d, nil, false)
		end
	end
	table.sort(list, function(a, b)
		return a.score > b.score
	end)
	local behindSomething: CFrame? = nil
	for n, c in list do
		if n > LAND_TRIES then
			break
		end
		local hit = standAt(c.p.X, c.p.Z, refY)
		if hit and math.abs(hit.Y - refY) <= tol and not SafeZone.at(hit) then
			local toP = flat(tpos - hit)
			local face = c.dir or toP
			if face:Dot(toP) < 0 then
				face = -face -- (along its road, the way toward them)
			end
			if not seenFrom(tpos, heading, hit) and clearAt(hit, face) and roomAt(hit) then
				if onRoad or lineOfSight(hit, tpos) then
					return CFrame.lookAt(hit, hit + face)
				end
				behindSomething = behindSomething or CFrame.lookAt(hit, hit + face)
			end
		end
	end
	return behindSomething
end

-- Where a TELEPORTED oncoming cop appears (Oncoming.Teleport): straight ahead along the way the player is
-- driving (no road needed: off-road too), the distance they cover in T.Seconds (within T.Ahead), in
-- their path and facing them, on ground at their level with a clear line between them.
local function teleOncomingPoint(player: Player, O: any, T: any): CFrame?
	local car = drivingCar(player)
	local ch = car and car.PrimaryPart
	if not ch or car:GetAttribute("Flying") == true then
		return nil
	end
	local pos = ch.Position
	local v = ch.AssemblyLinearVelocity
	local hv = Vector3.new(v.X, 0, v.Z)
	if hv.Magnitude < (O.MinSpeed or 60) or not workspace:Raycast(pos, Vector3.new(0, -9, 0), rayParams) or SafeZone.stopsPolice(pos) then
		return nil
	end
	local _, _, refY, tol = targetFrame(player)
	if tol == 0 then
		return nil
	end
	local heading = hv.Unit
	local base = math.clamp(hv.Magnitude * (T.Seconds or 3.4), T.Ahead[1], T.Ahead[2])
	for _, try in TELE_TRIES do
		local dir = CFrame.Angles(0, math.rad(try[2]), 0) * heading
		local p = pos + dir * base * try[1]
		local hit = standAt(p.X, p.Z, refY)
		if hit and math.abs(hit.Y - refY) <= tol and not SafeZone.at(hit) and lineOfSight(pos, hit) and clearAt(hit, -dir) and roomAt(hit) then
			return CFrame.lookAt(hit, hit - dir)
		end
	end
	return nil
end

-- tests: where a left-behind cop would land now, and how long finding it took (ms)
function PoliceService.debugLand(player: Player, lo: number, hi: number, ahead: boolean?): (CFrame?, number)
	local t0 = os.clock()
	local cf = landPoint(player, lo, hi, ahead == true)
	return cf, (os.clock() - t0) * 1000
end

-- A teleported cop is already on the move: `speed` studs/s along its heading (CarPhysics keeps its own
-- speed, and a chassis slower than it would count as a hit).
local function launch(cop: Cop, speed: number)
	if speed <= 1 then
		return
	end
	local look = flat(cop.chassis.CFrame.LookVector)
	cop.sim.speed = speed
	cop.sim.lastSpeed = speed
	cop.sim.heading = look
	cop.chassis.AssemblyLinearVelocity = look * speed
end

-- Teleport a left-behind pursuer closer (Recycle.Land): a fresh cop at landPoint, behind / beside them
-- already driving toward the player at about their speed (its own top speed at most; slower while its
-- road still turns toward them), in front of them (round a corner, Recycle.Ahead) from a standstill like
-- a new cop (no surprise head-on: that is the oncoming cops' job); the old one gone (faded only where
-- the player could see it). -> true when it moved.
local function warp(cop: Cop, R: any): boolean
	local player = cop.target
	local body = player and bodyOf(player)
	if not player or not body then
		return false
	end
	local cf = landPoint(player, R.Land[1], R.Land[2], R.Ahead == true and not stockOf(player).Gentle) -- (never in front in a first ever chase's first minute)
	if not cf then
		noteWarp("catchupNone")
		return false
	end
	local new = spawnCop(cf, player, "pursuit")
	if not new then
		return false
	end
	local tpos, heading = targetFrame(player)
	local tv = body.AssemblyLinearVelocity
	local top = new.model:GetAttribute("TopSpeed") or 100
	local aim = flat(body.Position - cf.Position):Dot(cf.LookVector)
	local inFront = tpos ~= nil and flat(cf.Position - tpos):Dot(heading) > 0.3
	if not inFront then
		launch(new, math.min(top, Vector3.new(tv.X, 0, tv.Z).Magnitude) * 0.9 * math.clamp(aim, 0.35, 1))
	end
	-- radioed in, like a RadioPing: cops that can't see them head for where they are now, not for an
	-- old sighting behind them
	local CS = svc("ChaseService")
	if CS and CS.setSeen then
		CS:setSeen(player, body.Position)
	end
	local from = (cop.chassis.Position - body.Position).Magnitude
	local _, onRoad = groundLevel(cf.Position + Vector3.new(0, 3, 0))
	noteWarp("catchup", ("%.0f -> %.0f studs, %s, %s, at %.0f studs/s"):format(from, (cf.Position - body.Position).Magnitude,
		if tpos then ("%.0f deg off their heading"):format(math.deg(math.acos(math.clamp(flat(cf.Position - tpos):Dot(heading), -1, 1)))) else "?",
		if onRoad then "road" else "open ground", new.sim.speed))
	despawn(cop, tpos ~= nil and from < FADE_NEAR and seenFrom(tpos, heading, cop.chassis.Position))
	return true
end

-- Spin-outs and takedowns -----------------------------------------------------------------

local function spinOut(cop: Cop, seconds: number, credit: Player?)
	local model = cop.model
	local t = serverNow()
	local untilT = model:GetAttribute("SpinUntil")
	if type(untilT) == "number" and untilT > t + 0.3 then
		return false -- already spinning
	end
	model:SetAttribute("SpinUntil", t + seconds)
	model:SetAttribute("SpinDir", if rng:NextNumber() < 0.5 then -1 else 1)
	pcall(CarPhysics.crash, cop.sim, Vector3.zero, seconds)
	if credit and os.clock() - cop.lastTakedown >= P.TakedownCooldownPerCop then
		local body = bodyOf(credit)
		if body and (body.Position - cop.chassis.Position).Magnitude <= P.TakedownCreditRange then
			cop.lastTakedown = os.clock()
			local CS = svc("ChaseService")
			if CS and CS:isChased(credit) then
				CS:takedown(credit, model)
			end
		end
	end
	return true
end

function PoliceService:trafficHit(cop: Cop, speed: number)
	if spinning(cop) then
		return
	end
	-- a slow / stopped cop is passed through (the clients do not knock traffic for it either):
	-- spinning it out on every hit kept a stuck cop on the lane, piling up wrecks
	local v = cop.chassis.AssemblyLinearVelocity
	if Vector3.new(v.X, 0, v.Z).Magnitude < (CC.Traffic.PoliceKnockSpeed or 0) then
		return
	end
	if speed >= P.TrafficCrashSpeed then
		spinOut(cop, P.SpinOutTraffic, cop.target)
		Net.fireAll("Event", { type = "Fx", kind = "CopCrash", pos = cop.chassis.Position })
	else
		cop.slowUntil = os.clock() + 0.6
	end
end

-- A player's car rams a cop (2026-10-25, user: "make it so cop cars fly like regular cars when hit.
-- They just eventually get up and keep chasing you if hit"). The hitting client reports it (RamCop:
-- the cop model, its car's velocity) a moment before contact, so its own car isn't stopped dead by
-- the server-owned cop. CarPhysics.wreck lets go of the controller, then the cop is flung like a
-- knocked traffic car (TrafficController.knock's hop / roll / barrel numbers); CarPhysics puts it
-- back on its wheels once it settles (DriveConfig.Crash MinSeconds .. MaxSeconds) and the chase
-- carries on. Slower hits (under Police.KnockSpeed) stay a plain bump; the ram escalation in
-- contacts() is unchanged. Since 2026-10-29 a cop that isn't chasing the player (a patrol, one
-- driving off after its chase) flies only from a full-speed BOOST ram (Police.KnockTopShare); any
-- other ram leaves it driving (passCop below; the client slows its own car and passes through it).
-- A cop chasing the player flies from any ram, as before (user: "for police cars in chase, we can make
-- interaction and hits the way they were before. The current one is good though for police just like
-- roadming street not chasing you"), except in front of the player's car (Police.BlockAngle, not coming
-- at it head-on): there it blocks the car, solid and not flung (user: "cops - especially 4-5 star when
-- they drive in front of you should be able to block you without knockblack really causing a reset in
-- the handcuffing or letting you go through the cop car"). Every ram on a chasing cop gives the arrest
-- timers ChaseService's bump grace.
local function knockCop(cop: Cop, rel: Vector3, away: Vector3)
	local ch = cop.chassis
	local cv = ch.AssemblyLinearVelocity
	CarPhysics.wreck(cop.sim, Vector3.zero, P.KnockSpeed)
	if not CarPhysics.isWrecked(cop.sim) then
		return -- anchored (fading out): stays put
	end
	local push = cv + Vector3.new(rel.X, 0, rel.Z) * 0.55 + away * 6
	local sp = push.Magnitude
	local cf = ch.CFrame
	local fp = Vector3.new(push.X, 0, push.Z)
	local dir = if fp.Magnitude > 1 then fp.Unit else cf.RightVector
	local roll = Vector3.yAxis:Cross(dir) * math.clamp(2 + sp * 0.09, 3, 11) * (0.75 + 0.5 * rng:NextNumber())
	local rightDot = dir:Dot(cf.RightVector)
	local side = if rightDot > 0.2 then 1 elseif rightDot < -0.2 then -1 elseif rng:NextNumber() < 0.5 then -1 else 1
	local barrel = cf.LookVector * side * math.clamp(5 + sp * 0.06, 6, 11) * (0.35 + 0.65 * (1 - math.abs(rightDot))) * (0.75 + 0.5 * rng:NextNumber())
	local wobble = Vector3.new(0, (rng:NextNumber() - 0.5) * 5, 0)
	ch.AssemblyLinearVelocity = push + Vector3.new(0, 32 + math.min(22, sp * 0.22), 0)
	ch.AssemblyAngularVelocity = roll + barrel + wobble
	Net.fireAll("Event", { type = "Fx", kind = "CopCrash", pos = ch.Position })
end

-- A ram that doesn't fling the cop: the car passes through it here too, as on its client
-- (PoliceController ramCheck: those NoCollisionConstraints are the client's own; in the first test
-- the car's replicated parts shoved a parked cop to 45 studs/s and pushed it along inside the car), from
-- RAM_PASS s on until the two are apart, at most RAM_PASS_MAX. The cop drives on.
local RAM_PASS, RAM_PASS_MAX = 0.8, 3
local BLOCK_SLACK = 5 -- degrees / studs/s (ramCop's block call)
local function passCop(cop: Cop, car: Model)
	local ch = cop.chassis
	local body = car.PrimaryPart :: BasePart
	local cons = {}
	for _, part in car:GetDescendants() do
		if part:IsA("BasePart") and part.CanCollide and part.CollisionGroup ~= "CarWheels" then
			local c = Instance.new("NoCollisionConstraint")
			c.Part0, c.Part1 = part, ch
			c.Parent = part
			table.insert(cons, c)
		end
	end
	task.spawn(function()
		local t0 = os.clock()
		task.wait(RAM_PASS)
		while os.clock() - t0 < RAM_PASS_MAX and ch.Parent and body.Parent and Traffic.overlap(body.CFrame, BUMP_ME, ch.CFrame, BUMP_COP) do
			task.wait(0.1)
		end
		for _, c in cons do
			c:Destroy()
		end
	end)
end

local function ramCop(player: Player, model: Instance, vel: Vector3)
	if vel.Magnitude > 400 then
		return
	end
	local cop: Cop? = nil
	for _, c in cops do
		if c.model == model then
			cop = c
			break
		end
	end
	local car = drivingCar(player)
	if not cop or not car or not cop.model.Parent or wrecked(cop) then
		return
	end
	if cop.target ~= nil and cop.target ~= player then
		return -- another player's cop: this player's car passes through it (Shared/CopView)
	end
	local body = car.PrimaryPart :: BasePart
	local ch = cop.chassis
	local d = ch.Position - body.Position
	local now = os.clock()
	if d.Magnitude > P.KnockRange or now - cop.knockAt < P.KnockCooldown then
		return
	end
	local away = flat(d)
	local rel = vel - ch.AssemblyLinearVelocity
	-- the player's car must be the one doing the hitting (its own speed toward the cop), not a cop
	-- ramming a slow car; a little slack: the client saw it a frame or two before the server
	if vel:Dot(away) < P.KnockSpeed * 0.8 or rel:Dot(away) < P.KnockSpeed * 0.8 then
		return
	end
	cop.knockAt = now
	-- flat out with BOOST on (Police.KnockTopShare): any cop is flung (the client sends
	-- Ability("Boost", false) after this report, so BoostActive still holds for the ram that cut it)
	local top = tonumber(car:GetAttribute("TopSpeed"))
	local fullBoost = car:GetAttribute("BoostActive") == true and top ~= nil and Vector3.new(vel.X, 0, vel.Z).Magnitude >= top * P.KnockTopShare
	if cop.target == player then
		-- a cop chasing this player: the shove doesn't run the arrest timers down (ChaseService
		-- copBump); in front of the car it blocks it (Police.BlockAngle: solid, not flung; the client
		-- stopped its car against it) unless it came at the car head-on or the ram was a full-speed BOOST
		-- one; any other one is flung, as ever
		local CS = svc("ChaseService")
		if CS and CS.copBump then
			CS:copBump(player)
		end
		-- (5 narrower than the client's call, BLOCK_SLACK: a cop its client passed through is never left
		-- solid here, where the car's parts would shove it along)
		local ahead = flat(body.CFrame.LookVector):Dot(away) >= math.cos(math.rad((P.BlockAngle or 40) - BLOCK_SLACK))
		local oncoming = -ch.AssemblyLinearVelocity:Dot(away) >= (P.BlockOncoming or 20) - BLOCK_SLACK
		-- fast (Police.BlockBelow+ studs/s of the car's own) it crashes through any of them, flinging it (2026-11-06, user: "make it so you can
		-- crash into cop cars at fast speeds and go past them")
		local fast = Vector3.new(vel.X, 0, vel.Z).Magnitude >= (P.BlockBelow or math.huge)
		-- (EXTREME, INSANE: Difficulty.NoRamThrough, no crash or BOOST ram through one in front, 2026-11-06)
		if (profileFor(player)).NoRamThrough then
			fast, fullBoost = false, false
		end
		-- (HARD, a car with an upgrade track under 3: an oncoming cop marked NoPass stops it at any speed unless BOOST is on, 2026-11-06: Difficulty.NoPass)
		if cop.model:GetAttribute("NoPass") == true and car:GetAttribute("BoostActive") ~= true then
			fast = false
		end
		if fullBoost or not ahead or oncoming or fast then
			knockCop(cop, rel, away)
			-- a takedown for the quests (2026-11-01; until then only a cop that hit traffic counted)
			if CS and os.clock() - cop.lastTakedown >= P.TakedownCooldownPerCop then
				cop.lastTakedown = os.clock()
				CS:takedown(player, cop.model)
			end
		end
		return
	end
	-- a roaming cop: flung only by a full-speed BOOST ram; any other ram: passed
	if fullBoost then
		knockCop(cop, rel, away)
	else
		passCop(cop, car)
	end
end

-- EXTREME's air pass (Difficulty.AirPass, 2026-11-06, user: "if your car is maxed then when flying up you can have ability like %50, and at 3 of all
-- upgrades it starts at %5 chance when flying up to hit and go through the police car on top of you"): the client found a flying cop of theirs about
-- to knock their car down in the air (PoliceController airHit) with its roll (ChaseConfig.passRoll) under their chance (player attribute AirPass,
-- ChaseService): their car goes through it and it is flung like a rammed one. Checked here: their own flying cop, near, not just knocked, and the
-- roll for this slot or the one before under the chance.
local function airPassCop(player: Player, model: Instance)
	local cop: Cop? = nil
	for _, c in cops do
		if c.model == model then
			cop = c
			break
		end
	end
	local car = drivingCar(player)
	if not cop or not car or not cop.model.Parent or wrecked(cop) or cop.target ~= player or not cop.flying then
		return
	end
	local chance = player:GetAttribute("AirPass")
	if type(chance) ~= "number" or chance <= 0 or not (profileFor(player)).AirHit then
		return
	end
	local body = car.PrimaryPart :: BasePart
	local ch = cop.chassis
	local d = ch.Position - body.Position
	local now = os.clock()
	if d.Magnitude > P.KnockRange or now - cop.knockAt < P.KnockCooldown then
		return
	end
	local t = serverNow()
	if CC.passRoll(cop.id, t) >= chance and CC.passRoll(cop.id, t, 1) >= chance then
		return
	end
	cop.knockAt = now
	local CS = svc("ChaseService")
	if CS and CS.copBump then
		CS:copBump(player)
	end
	local away = if Vector3.new(d.X, 0, d.Z).Magnitude > 0.5 then flat(d) else flat(body.CFrame.LookVector)
	knockCop(cop, body.AssemblyLinearVelocity - ch.AssemblyLinearVelocity, away)
	if CS and now - cop.lastTakedown >= P.TakedownCooldownPerCop then
		cop.lastTakedown = now
		CS:takedown(player, cop.model)
	end
end
PoliceService.debugAirPass = airPassCop -- (tests: police_sim stocksteps)

function PoliceService:cops(): { Cop }
	return cops
end

-- The nearest working (not spinning) cop to pos within maxDist.
function PoliceService:nearestCop(pos: Vector3, maxDist: number, player: Player?, level: number?): Cop?
	local best, bestD = nil, maxDist
	for _, cop in cops do
		if cop.model.Parent and not spinning(cop) and not wrecked(cop) and (player == nil or cop.target == player)
			and (level == nil or math.abs(cop.chassis.Position.Y - pos.Y) <= level) then
			local d = (cop.chassis.Position - pos).Magnitude
			if d < bestD then
				best, bestD = cop, d
			end
		end
	end
	return best
end

-- ArrestService: this cop stops (and stays) while its officer is out of the car.
function PoliceService:holdCop(cop: Cop, on: boolean)
	cop.holding = on
	cop.model:SetAttribute("Holding", on)
end

-- Hold (stop in place) or let go every cop after `player` (an arrest), except `keep`.
function PoliceService:holdTarget(player: Player, on: boolean, keep: any?)
	for _, cop in cops do
		if cop.target == player and cop ~= keep then
			cop.holding = on
			cop.model:SetAttribute("Holding", on)
		end
	end
end

-- During an arrest (ArrestService, every step): the cops around the scene wait, lights and sirens on; the rest keep coming, and one the
-- player gets away from comes on again (until 2026-11-04 every cop stopped where it was, for as long as an officer ran after someone).
function PoliceService:holdAround(player: Player, keep: any?, pos: Vector3)
	local near = CC.Chase.HoldNear
	for _, cop in cops do
		if cop.target == player and cop ~= keep then
			local on = (cop.chassis.Position - pos).Magnitude <= (if cop.holding then near + 12 else near)
			if on ~= cop.holding then
				cop.holding = on
				cop.model:SetAttribute("Holding", on)
			end
		end
	end
end

function PoliceService:release(player: Player)
	for _, cop in cops do
		if cop.target == player then
			cop.target = nil
			cop.mode = "leave"
			cop.leaveAt = os.clock()
			cop.model:SetAttribute("Mode", "leave")
			cop.model:SetAttribute("TargetId", 0)
		end
	end
	for i = #roadblocks, 1, -1 do
		local rb = roadblocks[i]
		if rb.owner == player then
			local strip = rb.model:FindFirstChild("SpikeStrip")
			if strip then
				spikeHits[strip] = nil
			end
			rb.model:Destroy()
			table.remove(roadblocks, i)
		end
	end
	lastSpawn[player] = nil
	lastOncoming[player] = nil
	lastWarp[player] = nil
end

-- What the police know about a player right now: seen by any active cop with line of sight
-- within SightRange, and the distance to the nearest active (not spinning) cop of theirs (2026-10-29:
-- another player's cops and patrols neither pull them over nor count for the pot's range).
function PoliceService:observe(player: Player, pos: Vector3): (boolean, number, number)
	local level = ChaseConfig.Chase.ArrestLevel
	local seen, nearest, nearLevel = false, math.huge, math.huge -- nearLevel: on the player's own level (the pull-over)
	for _, cop in cops do
		if cop.target == player and not spinning(cop) then
			local d = (cop.chassis.Position - pos).Magnitude
			if d < nearest then
				nearest = d
			end
			if d < nearLevel and math.abs(cop.chassis.Position.Y - pos.Y) <= level then
				nearLevel = d
			end
			if cop.sees[player] then
				seen = true
			end
		end
	end
	-- an officer who came down a helicopter's rope (HeliService, 2026-11-14) is a cop at his place
	local HS = svc("HeliService")
	if HS and HS.officerDist then
		local d = HS:officerDist(player, pos, level)
		if d then
			nearest = math.min(nearest, d)
			nearLevel = math.min(nearLevel, d)
		end
	end
	return seen, nearest, nearLevel
end

-- Roadblocks ------------------------------------------------------------------------------

local function makeRoadblock(player: Player, pos: Vector3, heading: Vector3)
	local g = roads()
	if not g then
		return
	end
	local R = CC.Roadblock
	local ahead = Traffic.ahead(g, pos, heading, R.Ahead, R.MinNodeClearance)
	if not ahead or (underEdge(ahead.edge) and tunnelsStand()) then -- TUNNELS 2026-11-23: no roadblock under the ground
		return
	end
	local dist = (ahead.point - pos).Magnitude
	if dist < R.MinAhead then
		return
	end
	local D = ahead.dir -- travel direction of the walk along the road
	local right = D:Cross(Vector3.yAxis).Unit
	local W = ahead.width
	local side = if rng:NextNumber() < 0.5 then -1 else 1 -- side left open
	local blockedEdge = -side * W / 2
	local cover = R.CoverFraction * W
	local model = Instance.new("Model")
	model.Name = "Roadblock"
	model:SetAttribute("Owner", player.UserId)
	model:SetAttribute("Expires", serverNow() + R.Lifetime)
	local function partAt(name: string, size: Vector3, cf: CFrame, collide: boolean): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Anchored = true
		p.CanCollide = collide
		p.CanQuery = collide
		p.CanTouch = false
		p.Transparency = 1
		p.CastShadow = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = model
		return p
	end
	-- cruisers angled across the blocked side
	-- as many cruisers as fit inside the covered share (never into the open lane)
	local across = 15.5 * math.sin(math.rad(70)) + 7 * math.cos(math.rad(70))
	local n = math.max(1, math.floor(cover / across + 0.5))
	for i = 1, n do
		local x = blockedEdge + side * (cover * (i - 0.5) / n)
		local p = ahead.point + right * x
		local gp = ground(p) or p
		local look = (CFrame.fromAxisAngle(Vector3.yAxis, math.rad(70) * side) * D)
		local cf = CFrame.lookAt(gp, gp + look) * CFrame.new(0, 2.6, 0)
		local c = partAt("Cruiser", Vector3.new(7, 5, 15.5), cf, true)
		c:SetAttribute("Ride", 2.6)
	end
	-- spike strip from the cruisers to SpikeGap short of the open curb (none since 2026-10-30: Roadblock.Spikes)
	local x0 = blockedEdge + side * cover
	local x1 = side * (W / 2 - R.SpikeGap)
	if R.Spikes ~= false and (x1 - x0) * side > 2 then
		local mid = ahead.point + right * ((x0 + x1) / 2) - D * 6
		local gp = ground(mid) or mid
		local len = math.abs(x1 - x0)
		local strip = partAt("SpikeStrip", Vector3.new(len, 0.4, R.SpikeDepth), CFrame.lookAt(gp, gp + D) * CFrame.new(0, 0.2, 0), false)
		strip:SetAttribute("Spikes", true)
	end
	model.Parent = fxFolder
	table.insert(roadblocks, { model = model, owner = player, pos = ahead.point, dir = D, expires = os.clock() + R.Lifetime, reached = false })
	lastRoadblock[player] = os.clock()
end

local function segHitsBox(a: Vector3, b: Vector3, part: BasePart, pad: Vector3): boolean
	local cf = part.CFrame
	local h = part.Size / 2 + pad
	local la, lb = cf:PointToObjectSpace(a), cf:PointToObjectSpace(b)
	local steps = math.max(1, math.ceil((lb - la).Magnitude / 1.5))
	for i = 0, steps do
		local q = la:Lerp(lb, i / steps)
		if math.abs(q.X) <= h.X and math.abs(q.Y) <= h.Y and math.abs(q.Z) <= h.Z then
			return true
		end
	end
	return false
end

local function segNearPoint(a: Vector3, b: Vector3, c: Vector3, r: number): boolean
	local ab = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	local ac = Vector3.new(c.X - a.X, 0, c.Z - a.Z)
	local len2 = ab:Dot(ab)
	local t = if len2 > 1e-6 then math.clamp(ac:Dot(ab) / len2, 0, 1) else 0
	local q = ab * t
	return (ac - q).Magnitude <= r and math.abs(a.Y - c.Y) < 6
end

-- Tests and scripted events: put a roadblock ahead of the player now.
function PoliceService:forceRoadblock(player: Player): boolean
	local car = carOf(player)
	if not car then
		return false
	end
	local ch = car.PrimaryPart :: BasePart
	local v = ch.AssemblyLinearVelocity
	local heading = if Vector3.new(v.X, 0, v.Z).Magnitude > 5 then flat(v) else flat(ch.CFrame.LookVector)
	local before = #roadblocks
	makeRoadblock(player, ch.Position, heading)
	return #roadblocks > before
end

-- AI ---------------------------------------------------------------------------------------

local FLY_HEIGHT = 18 -- a target this high above the ground is flying, whatever the attribute says

-- Stunt features: Stick surfaces (loops, wall rides, bowls) and ramps, tagged on the part or
-- on its model.
local function isStunt(inst: Instance): boolean
	if CollectionService:HasTag(inst, "Stick") or CollectionService:HasTag(inst, "Ramp") then
		return true
	end
	local p = inst.Parent
	return p ~= nil and p ~= workspace and (CollectionService:HasTag(p, "Stick") or CollectionService:HasTag(p, "Ramp"))
end

local nearParams = OverlapParams.new()
nearParams.FilterType = Enum.RaycastFilterType.Exclude
nearParams.RespectCanCollide = true
nearParams.MaxParts = 24
local function nearStunt(pos: Vector3): boolean
	nearParams.FilterDescendantsInstances = rayParams.FilterDescendantsInstances
	for _, part in workspace:GetPartBoundsInRadius(pos, 7, nearParams) do
		if isStunt(part) then
			return true
		end
	end
	return false
end
-- Parked (2026-11-05 audit): wheels down (ground within 9 under it) and slower than PARKED_BELOW. Then nothing round the player counts as a stunt:
-- the cops come and the pull-over runs. Parked by a ramp or a wall ride's foot, the cops waited on the road and nobody was caught, for good.
local function parkedAt(body: BasePart, res: RaycastResult?): boolean
	local v = body.AssemblyLinearVelocity
	return res ~= nil and Vector3.new(v.X, 0, v.Z).Magnitude < PARKED_BELOW
end
-- ChaseService: a stunt piece here (no pot, no pull-over); with `body`, never while that player is parked
PoliceService.isStuntAt = function(_self: any, pos: Vector3, body: BasePart?): boolean
	if body and parkedAt(body, workspace:Raycast(pos, Vector3.new(0, -9, 0), rayParams)) then
		return false
	end
	return nearStunt(pos)
end
-- -> position, velocity, stunt (airborne or on / beside a stunt feature), flying, feature (the feature itself)
local function targetInfo(player: Player): (Vector3?, Vector3, boolean, boolean, boolean)
	local body = bodyOf(player)
	if not body then
		return nil, Vector3.zero, false, false, false
	end
	local pos = body.Position
	-- airborne or on a stunt surface: nothing solid within reach below
	local res = workspace:Raycast(pos, Vector3.new(0, -9, 0), rayParams)
	local parked = parkedAt(body, res) -- (then nothing is a stunt: the cops come)
	local feature = not parked and res ~= nil and isStunt(res.Instance)
	if not feature and not parked then
		-- on a wall ride / loop / bowl the ground is along the car's own down, not world down;
		-- and right beside a stunt feature cops must not steer into it (they flip and block
		-- the lane): regroup on the nearest lane instead
		local side = workspace:Raycast(pos, -body.CFrame.UpVector * 9, rayParams)
		feature = side ~= nil and isStunt(side.Instance) or nearStunt(pos)
	end
	local stunt = res == nil or feature
	local flying = false
	local car = drivingCar(player)
	if car and car:GetAttribute("Flying") == true then
		flying = true
	elseif res == nil then
		local far = workspace:Raycast(pos, Vector3.new(0, -FLY_HEIGHT, 0), rayParams)
		flying = far == nil
	end
	return pos, body.AssemblyLinearVelocity, stunt, flying, feature
end

local function setFlying(cop: Cop, on: boolean)
	if cop.flying == on then
		return
	end
	cop.flying = on
	cop.model:SetAttribute("Flying", on)
	if not on then
		cop.flyAim = nil
		cop.progressAt = os.clock()
	end
end

local function setRoute(cop: Cop, target: Vector3, speed: number)
	local model = cop.model
	local now = os.clock()
	if not cop.routeTarget or (cop.routeTarget - target).Magnitude > 40 or now - cop.routeAt > P.RouteReplan * 4 then
		cop.routeTarget = target
		cop.routeAt = now
		model:SetAttribute("AutopilotTarget", target)
	end
	model:SetAttribute("AutopilotSpeed", speed)
	cop.useRoute = true
end

-- A patrol (no one to chase) drives like traffic in its lane (CarPhysics: AutopilotKeepLane;
-- user 2026-10-27: "make poliece when driving on street drive on right side and within lines,
-- obviously if there are not chasing you or someone"): it follows the traffic car ahead in its
-- lane, waits at a red light (the lights' own timing, ChaseConfig.Traffic.Signal) and rolls
-- slowly over a stop sign's line. Traffic doesn't see cops, so a patrol keeping to a traffic lane
-- must keep out of its way like this.
local SIG = CC.Traffic.Signal
local SIG_HALF = SIG.Green + SIG.Amber + SIG.AllRed
local PATROL_LOOK = 70 -- studs looked ahead in the lane
local function patrolSpeed(cop: Cop): number
	local speed = P.PatrolSpeed
	local cf = cop.chassis.CFrame
	local pos = cf.Position
	local fwd = flat(cf.LookVector)
	local right = fwd:Cross(Vector3.yAxis)
	-- the road under me: { node a, node b, edge }
	local g = roads()
	local RN = g and g.RN
	local near: { any }? = nil
	if RN and RN.nearestOnRoad then
		local ok, _, a, b, e = pcall(RN.nearestOnRoad, pos)
		if ok and a and b and RN.Nodes[a] and RN.Nodes[b] then
			near = { a, b, e }
		end
	end
	-- a highway: AI traffic drives all three lanes at its cruise speed and never sees a cop
	-- (2026-10-27, the traffic bands), so a slower patrol would be run into from behind; it
	-- cruises a little over that speed (and still keeps behind the traffic car ahead, below)
	local e = near and near[3]
	if type(e) == "table" and e.kind == "highway" then
		speed = math.max(speed, math.max(CC.Traffic.MinSpeed, (e.speed or 95) * CC.Traffic.SpeedFactor) + 3)
	end
	-- the traffic car ahead in my lane: keep behind it at its speed
	local TS = svc("TrafficService")
	if TS and TS.query then
		for _, hit in TS:query(pos + fwd * (PATROL_LOOK / 2), PATROL_LOOK / 2 + 10) do
			local rel = hit.cf.Position - pos
			local along, side = rel:Dot(fwd), rel:Dot(right)
			if along > 0 and math.abs(side) < 4.5 and hit.cf.LookVector:Dot(fwd) > 0.6 then
				local gap = along - (8 + hit.car.length / 2)
				speed = math.min(speed, if gap < 6 then 0 else math.max(0, hit.speed + (gap - 18) * 0.8))
			end
		end
	end
	-- the junction ahead: a red light = stop at its line, a stop sign = roll over it slowly
	if RN and RN.approachControl and near then
		local a, b = near[1], near[2]
		local ahead, from = b, a
		if (RN.Nodes[b] - RN.Nodes[a]):Dot(fwd) < 0 then
			ahead, from = a, b
		end
		local ctl = RN.approachControl(ahead, from)
		if ctl then
			local hw = 0
			for _, l in RN.Adjacency[ahead] or {} do
				hw = math.max(hw, l.edge.width / 2)
			end
			local d = (RN.Nodes[ahead] - pos):Dot(fwd) - (hw + 14) -- (my front at its line: hw + 6, half my length 8)
			if d > -2 and d < 60 then
				local hold = ctl == "stop"
				if ctl == "signal" then
					local u = (serverNow() + (RN.signalOffset(ahead) or 0) - RN.signalPhase(ahead, from) * SIG_HALF) % (SIG_HALF * 2)
					hold = u >= SIG.Green
				end
				if hold then
					speed = math.min(speed, math.max(if ctl == "stop" then 8 else 0, d * 1.2))
				end
			end
		end
	end
	return speed
end

local function think(cop: Cop, dt: number)
	local now = os.clock()
	local model = cop.model
	local pos = cop.chassis.Position
	local D, heat = profileFor(cop.target)
	-- the chase's time ramp (Difficulty.Ramp): faster, quicker cops the longer it lasts
	local CSr = cop.target and svc("ChaseService")
	local rampK = 1 + (if CSr and CSr.ramp then CSr:ramp(cop.target) else 0)
	local top = D.TopSpeed[heat] * rampK
	-- (rounded: the ramp moves these a hair every think, and each new value is sent to every client holding the cop)
	model:SetAttribute("TopSpeed", math.round(top))
	model:SetAttribute("Accel", math.round(D.Accel[heat] * rampK * 2) / 2)
	table.clear(cop.sees)
	-- only a patrol keeps to its lane (CarPhysics.autopilot)
	local keepLane = if cop.mode == "patrol" then true else nil
	if model:GetAttribute("AutopilotKeepLane") ~= keepLane then
		model:SetAttribute("AutopilotKeepLane", keepLane)
	end
	if wrecked(cop) then
		-- flung by a player's car (knockCop): nothing to decide until it is back on its wheels
		cop.aim = nil
		cop.useRoute = false
		cop.progressAt = now
		return
	end
	if cop.holding then
		-- stopped beside the player while its officer makes the arrest (one still in a roof
		-- flight finishes it first, or keeps hovering: never dropped from the air)
		if PoliceRoof.holdInAir(cop) then
			return
		end
		setFlying(cop, false)
		cop.aim = nil
		cop.useRoute = false
		cop.progressAt = now
		return
	end
	if cop.mode == "leave" and SafeZone.at(pos) then
		-- a cruiser that followed a player into a safe zone (the spawn lot) never drives on
		-- through it: it fades away here
		PoliceService.debugRemovals["safe zone"] = (PoliceService.debugRemovals["safe zone"] or 0) + 1
		logRemoval(("%.0f safe zone leave age %.0f fade"):format(now, now - cop.spawnedAt))
		despawn(cop, true)
		return
	end
	if spinning(cop) then
		cop.aim = nil
		cop.useRoute = false
		cop.progressAt = now
		return
	end
	-- roofs (Lib/PoliceRoof): flying up to / down from a roof, chasing on it, waiting below
	if PoliceRoof.think(cop) then
		return
	end
	-- stuck: back up, then carry on (a patrol told to wait, at a red light or behind traffic, is
	-- not stuck; nor is a cop at the car it chases, pressed against it or pulling up to it: backing
	-- off and ramming it again "humped" it, and every ram knocked the arrest back (2026-10-29, user:
	-- "when it hits me stop making it hump me. like make it continuously drive straight"))
	local moved = (pos - cop.progressPos).Magnitude
	local chased = cop.touchCar
	local pressing = cop.mode == "pursuit" and chased ~= nil and chased.PrimaryPart ~= nil
		and (chased.PrimaryPart.Position - pos).Magnitude < P.BumpRadius + 20
	if moved > 12 or pressing or (cop.mode == "patrol" and (model:GetAttribute("AutopilotSpeed") or P.PatrolSpeed) <= 3) then
		cop.progressPos = pos
		cop.progressAt = now
	elseif now - cop.progressAt > P.StuckSeconds and now > cop.reverseUntil + 0.5 then
		cop.reverseUntil = now + P.ReverseSeconds
		cop.reverseSteer = if (cop.sim.steer or 0) > 0 then -1 else 1
		cop.progressAt = now
		if cop.waySide then
			cop.waySide = -cop.waySide -- (off the road: the other way round it)
		end
	end
	if cop.mode == "pursuit" and not pressing and now - cop.progressAt > P.OffRoad.PropAfter then
		PoliceOffroad.clearProps(cop)
	end
	-- stuck for good (2026-11-05 audit): shuttling forward and back against a kerb, a median or a wall, the stuck timer above starts over
	-- on every back-up (and on the backing up itself), so manage's RespawnStuck never fired and the pack stayed one short for as long as the
	-- player stayed within Recycle.Far. No STUCK_GROUND studs covered in STUCK_OUT s while after a moving player more than 120 away:
	-- stuckOut, and manage moves it closer like a trapped one. (Not flying, on roofs, oncoming, pressing a car, or waiting under a stunt.)
	if cop.mode == "pursuit" and not cop.flying and not cop.air and not cop.onRoof and not cop.oncoming and not pressing and now - (cop.regroupAt or -math.huge) > 2 then
		if not cop.anchorPos or (pos - (cop.anchorPos :: Vector3)).Magnitude > STUCK_GROUND then
			cop.anchorPos, cop.anchorAt, cop.stuckOut = pos, now, nil
		elseif now - (cop.anchorAt :: number) > STUCK_OUT and not cop.stuckOut then
			local body = cop.target and bodyOf(cop.target)
			local v = body and body.AssemblyLinearVelocity
			if body and v and Vector3.new(v.X, 0, v.Z).Magnitude > 15 and (body.Position - pos).Magnitude > 120 then
				cop.stuckOut = true
			end
		end
	else
		cop.anchorPos, cop.anchorAt = pos, now
	end

	if cop.mode == "pursuit" and cop.target then
		local player = cop.target :: Player
		-- a stock car's steps now (Difficulty.StockSteps: better aim, flying after them)
		local S = stockOf(player)
		-- a lazy difficulty (the eased first NORMAL chase) re-aims only every ThinkInterval s
		cop.gentle = D.FollowGap ~= nil or S.Gentle -- (S.Gentle: the first ever chase's first minute, ChaseConfig.FirstChase: no full-throttle ram)
		local react = if D.ThinkInterval then D.ThinkInterval * (1 - math.min(1, sharpen(D, heat) + S.Sharpen)) else nil
		if react and react > 0 then
			if now < (cop.nextThink or 0) then
				return
			end
			cop.nextThink = now + react
		end
		local tpos, tvel, stunt, flying, feature = targetInfo(player)
		if not tpos then
			setFlying(cop, false)
			return
		end
		local zone = SafeZone.stopsPolice(tpos)
		if zone and SafeZone.Config.ChaseInZone == "Wait" then
			-- the target is in a safe zone: wait EdgeMargin outside its edge (with "End" the chase
			-- simply ends and release() sends the cops away)
			setFlying(cop, false)
			local edge = SafeZone.edgePoint(zone, pos) or pos
			if flat(edge - pos).Magnitude < 12 then
				cop.aim = nil
				cop.useRoute = false
				cop.progressAt = now
			else
				setRoute(cop, edge, P.PatrolSpeed)
			end
			return
		end
		local dist = (tpos - pos).Magnitude
		-- the car it chases while close (drive: a touching cop doesn't ram on, one pulling up to a car
		-- standing still slows down from here: braking from 100 studs/s takes ~60 studs)
		cop.touchCar = if dist <= D.RamRange + 60 then carOf(player) else nil
		local sees = dist <= P.SightRange and lineOfSight(pos, tpos)
		if sees then
			cop.sees[player] = true
		end
		local CS = svc("ChaseService")
		-- a flying target: take off after it on the jets; land once it has been down a moment
		-- (2026-11-07, user: "fix it so cops dont hover just slightly above the ground and sit on you so you get caught": a target within
		-- PoliceFlightConfig.Clear.Down of the ground under it is down here too, and a cop never comes down at them. That moment after they
		-- land it flies to clear ground beside them instead (PoliceRoof.besideThem) and comes down only with no car or anyone under it;
		-- over one after Clear.DropWait, a landing flight beside them (PoliceRoof.settle). Before, it flew on at the car itself and came down
		-- on its roof, the bar filling.)
		if flying and PoliceRoof.isDown(tpos) then
			flying = false
		end
		if flying then
			cop.landAt = now + 1.2
		end
		if not (D.Fly or S.Fly) then
			flying = false -- this difficulty's cops stay on the road (HARD's fly after a stock car from 3:00: StockSteps)
		end
		if not flying and cop.flying then
			local aim, there = PoliceRoof.besideThem(cop, tpos)
			if (there or now >= cop.landAt) and not PoliceRoof.carBelow(cop) then
				setFlying(cop, false) -- (at its spot beside them, or wherever it is once they have been down a moment: nothing under it)
			elseif now >= cop.landAt + PoliceFlightConfig.Clear.DropWait and PoliceRoof.settle(cop, player) then
				return -- (a landing flight beside them: PoliceRoof.think from the next tick)
			else
				cop.flyAim = aim
				cop.flySpeed = top * (D.FlySpeed or 1)
				cop.useRoute = false
				cop.aim = nil
				cop.progressAt = now
				return
			end
		end
		if flying then
			setFlying(cop, true)
			local lead = math.clamp(dist / math.max(40, top), 0, 1.5)
			local aim = if dist <= D.RamRange then tpos + tvel * 0.15 else tpos + tvel * lead
			local speed = top * D.FlySpeed * (if dist > P.CatchUpRange then D.CatchUpBoost else 1)
			if D.AirHit then
				-- it comes to hit them (Police.AirHit): CarPhysics.fly slows to 1.4 x the distance left, which kept a flying cop about 100 studs
				-- behind a car doing 150, too far to fill the bar or touch it. So the aim stays far enough ahead, closing at Close+ studs/s
				speed = math.min(speed, Vector3.new(tvel.X, 0, tvel.Z).Magnitude + math.max(P.AirHit.Close, dist))
				local to = Vector3.new(aim.X - pos.X, 0, aim.Z - pos.Z)
				if to.Magnitude > 0.5 then
					aim += to.Unit * math.max(0, speed / 1.4 + 2 - to.Magnitude)
				end
			end
			cop.flyAim = aim
			cop.flySpeed = speed
			cop.useRoute = false
			cop.aim = nil
			cop.progressAt = now
			return
		end
		setFlying(cop, false)
		-- across open ground rather than by road (Lib/PoliceOffroad)
		local cross = PoliceOffroad.crossing(cop, player)
		if stunt then
			-- regroup on the road ahead of where they will come down; over open ground, or at a stunt
			-- piece far from any road, on the ground under them
			cop.regroupAt = now
			local g = roads()
			local landing = tpos + Vector3.new(tvel.X, 0, tvel.Z) * 1.2
			local q = if g then (Traffic.nearestOnRoad(g, landing)) else landing
			local dq = Vector3.new(q.X - landing.X, 0, q.Z - landing.Z).Magnitude
			-- a landing off the road is driven to across the ground (2026-11-06, user: "make it so that they dont auto go back to road when the player
			-- veers off the road": a car leaving the road is often in the air for a moment, off a kerb or a bump, and until the player counted as off
			-- the road that sent them to the nearest road), unless only the road gets there (that ground over OffRoad.Level from a cop up on a bridge)
			local landOff = false
			if not feature and not cross and dq > P.OffRoad.LandingRoad then
				local gy = groundLevel(landing)
				landOff = gy ~= nil and math.abs(gy - pos.Y) <= P.OffRoad.Level
			end
			if if feature then dq > P.OffRoad.FeatureRoad else (cross or landOff) then
				PoliceOffroad.drive(cop, landing, top * P.RegroupSpeed, dist)
			else
				setRoute(cop, q, top * P.RegroupSpeed)
			end
			return
		end
		if cop.oncoming then
			-- an oncoming cop (Difficulty.Oncoming): down the road toward them while out of sight,
			-- then straight at where we meet, head-on at full speed; inside Commit studs it keeps
			-- its last aim, so a late swerve gets past. Once past them (or they slow right down) it
			-- is an ordinary pursuer (manage sends it off if the pack is already full).
			local O = D.Oncoming or {}
			local commit = O.Commit or 70
			local hv = Vector3.new(tvel.X, 0, tvel.Z)
			local tspeed = hv.Magnitude
			local fwd = if tspeed > 1 then hv.Unit else -flat(cop.chassis.CFrame.LookVector)
			if (pos - tpos):Dot(fwd) < -6 or tspeed < (O.MinSpeed or 60) * 0.5 then
				cop.oncoming = nil
				cop.passedAt = now
				model:SetAttribute("Oncoming", nil)
				model:SetAttribute("NoPass", nil) -- (an ordinary cop again: Difficulty.NoPass)
			elseif not sees and dist > commit * 3 then
				if cross then
					PoliceOffroad.drive(cop, tpos, top, dist)
				else
					setRoute(cop, tpos, top)
				end
				return
			else
				if dist > commit or not cop.aim then
					local closing = math.max(40, tspeed + math.max(0, cop.sim.speed))
					cop.aim = tpos + hv * math.clamp(dist / closing, 0, 2.5)
				end
				cop.aimSpeed = top
				cop.useRoute = false
				return
			end
		end
		if sees and dist <= D.DirectRange and not cross and roadFirst(cop, player, pos, tpos, dist, now) then
			-- (Police.RoadFirst: open ground between us and they are on a road: by the roads, at full speed)
			setRoute(cop, tpos, top)
			return
		end
		if sees and dist <= D.DirectRange then
			local Pr = D.Precise -- HARD: precise driving
			local lead = math.clamp(dist / math.max(30, cop.sim.speed), 0, 1.2) * lazyToward(D.LeadScale, D, heat, S.Sharpen)
			if Pr then
				-- intercept: where they will be when I get there at my top speed (two passes)
				local t = dist / math.max(40, top)
				for _ = 1, 2 do
					t = math.clamp((tpos + tvel * t - pos).Magnitude / math.max(40, top), 0, 1.5)
				end
				lead = t
			end
			local aim = tpos + tvel * lead
			local aimSpeed = top
			if dist <= D.RamRange then
				aim = tpos + tvel * 0.2
				if Pr then
					-- PIT: the rear quarter on my side of them
					local h = flat(tvel)
					if h.Magnitude > 0.5 then
						local r = h:Cross(Vector3.yAxis)
						local side = if (pos - tpos):Dot(r) >= 0 then 1 else -1
						aim = tpos + tvel * 0.12 - h * Pr.PitOffset + r * side * 2
					end
				end
			elseif dist < (if Pr then Pr.Flank or 140 else 140) then
				local h = flat(tvel)
				local r = h:Cross(Vector3.yAxis)
				local bs = lazyToward(D.BlockScale, D, heat, S.Sharpen)
				if cop.flank > 0 and dist < (if Pr then Pr.CutIn or 90 else 90) then
					aim += h * P.BlockAhead * (if Pr then Pr.BlockAhead else 1) * bs -- cut in ahead
				else
					aim += r * P.FlankOffset * cop.flank * bs
				end
			end
			if Pr then
				local tspeed = tvel.Magnitude
				local look = flat(cop.chassis.CFrame.LookVector)
				local to = tpos - pos
				if dist < Pr.Overshoot and look:Dot(to) < 0 and cop.sim.speed > tspeed + 10 then
					-- went past them: brake and turn back instead of sliding on
					aimSpeed = math.max(25, tspeed * 0.6)
				elseif dist < Pr.ApproachRange and dist > D.RamRange then
					-- closing in: match their speed (plus a margin) so we don't overshoot
					aimSpeed = math.min(top, tspeed + Pr.ApproachMargin + dist * 0.3)
				end
			end
			if D.FollowGap and dist < D.FollowGap and dist > D.RamRange then
				-- lazy: hang back at their speed + a margin instead of a ramming run-up
				aimSpeed = math.min(aimSpeed, tvel.Magnitude + (D.FollowMargin or 8))
			end
			-- the first ever chase's first minute (ChaseConfig.FirstChase, 2026-11-06, user: "the cop car will not hit you it will chase you and get
			-- close"): the spot KeepGap studs behind them (every other cop a little to the side; one in front goes round them), at their speed, slower
			-- the closer it is: never onto the car
			if S.Gentle then
				local FC = CC.FirstChase
				local tspeed = Vector3.new(tvel.X, 0, tvel.Z).Magnitude
				local h = flat(tvel)
				if tspeed < 3 then
					local tb = bodyOf(player)
					h = if tb then flat(tb.CFrame.LookVector) else flat(tpos - pos)
				end
				local r = h:Cross(Vector3.yAxis)
				local side = if (pos - tpos):Dot(r) >= 0 then 1 else -1
				local gap = S.GentleGap or FC.KeepGap -- (Admin Abuse's run: its own gap, far then close; ChaseService:stock)
				aim = tpos - h * gap + r * (if cop.flank > 0 then 0 else 6)
				if (pos - tpos):Dot(h) > -gap * 0.5 then
					aim += r * side * 12 -- (beside or in front of them: round them, not through them)
				end
				aimSpeed = math.clamp(tspeed + (dist - gap) * 0.8, 0, top)
			end
			if now < cop.dodgeUntil then
				aim += flat(cop.chassis.CFrame.RightVector) * 9 * cop.dodge
			end
			if cross and dist > D.RamRange then
				-- (seeing them is no way there: water, a ravine, a gap too narrow for the car)
				aim, aimSpeed = PoliceOffroad.way(cop, aim, aimSpeed, dist)
			end
			cop.aim = aim
			cop.aimSpeed = aimSpeed
			cop.useRoute = false
		else
			-- unseen: last known position, or the radio's
			local lastPos = CS and select(1, CS:lastSeen(player)) or nil
			local goal: Vector3 = lastPos or tpos
			local ping = D.RadioPing[heat]
			if ping > 0 and now - (lastPing[player] or 0) >= ping then
				lastPing[player] = now
				if CS and CS.setSeen then
					CS:setSeen(player, tpos)
				end
				goal = tpos
			end
			-- (flat: a sighting up on a bridge counts as reached from the road under it, where the autopilot stops)
			if lastPos and Vector3.new(pos.X - lastPos.X, 0, pos.Z - lastPos.Z).Magnitude < 45 then
				cop.seenReached = lastPos
			end
			-- once there it keeps heading for them until there is a new sighting, on a road too (2026-11-05 audit: on a road it turned back to
			-- the sighting once 45 studs past it, and went back and forth there until the next radio ping)
			if lastPos and cop.seenReached == lastPos then
				-- reached the last sighting: search toward them, slowly (Difficulty.SearchSpeed, HARD and
				-- up: x their top speed instead of patrol speed)
				goal = tpos
				local search = if D.SearchSpeed then top * D.SearchSpeed else P.PatrolSpeed
				if cross then
					PoliceOffroad.drive(cop, goal, search, dist)
				else
					setRoute(cop, goal, search)
				end
				return
			end
			local speed = top
			if dist > P.CatchUpRange then
				speed *= D.CatchUpBoost
				model:SetAttribute("TopSpeed", math.round(top * D.CatchUpBoost))
			end
			if cross then
				PoliceOffroad.drive(cop, goal, speed, dist)
			else
				setRoute(cop, goal, speed)
			end
		end
	elseif cop.mode == "patrol" then
		setFlying(cop, false)
		if not cop.routeTarget or (pos - cop.routeTarget).Magnitude < 40 or now - cop.routeAt > 40 then
			local g = roads()
			if g then
				local names = {}
				for name in g.nodes do
					table.insert(names, name)
				end
				table.sort(names)
				local pick = g.nodes[names[rng:NextInteger(1, #names)]]
				cop.routeTarget = nil
				setRoute(cop, pick + Vector3.new(0, g.top, 0), patrolSpeed(cop))
			end
		else
			model:SetAttribute("AutopilotSpeed", patrolSpeed(cop))
			cop.useRoute = true
		end
		-- (patrols never start a chase: the player chooses to start one, 2026-10-20)
	elseif cop.mode == "leave" then
		setFlying(cop, false)
		-- speed off hard (user: "the cops shouldd just like speed off"), lights and siren off
		if not cop.routeTarget or now - cop.routeAt > 20 then
			local cf = spawnPointNear(pos, 400, 1000, rng)
			local away = if cf then cf.Position else pos + flat(cop.chassis.CFrame.LookVector) * 600
			cop.routeTarget = nil
			setRoute(cop, away, P.LeaveSpeed or 105)
		end
	end
end

-- Traffic avoidance: a pursuing cop sees a traffic car right ahead and, with
-- TrafficAwareness chance, swerves around it.
local function dodgeTraffic(cop: Cop)
	local TS = svc("TrafficService")
	if not TS or not TS.query or cop.mode ~= "pursuit" or spinning(cop) then
		return
	end
	local cf = cop.chassis.CFrame
	local look = flat(cf.LookVector)
	-- traffic wrecks (reported by the client that knocked them) are always steered around
	if TS.wrecksNear then
		for _, w in TS:wrecksNear(cf.Position + look * 25, 32) do
			local rel = w.cf.Position - cf.Position
			local ahead = rel:Dot(look)
			local side = rel:Dot(look:Cross(Vector3.yAxis))
			if ahead > 0 and ahead < 50 and math.abs(side) < 9 then
				cop.dodge = if side > 0 then -1 else 1
				cop.dodgeUntil = os.clock() + 0.9
				return
			end
		end
	end
	local D, heat = profileFor(cop.target)
	if rng:NextNumber() > D.TrafficAwareness[heat] then
		return
	end
	for _, hit in TS:query(cf.Position + look * 25, 26) do
		local rel = hit.cf.Position - cf.Position
		local ahead = rel:Dot(look)
		local side = rel:Dot(look:Cross(Vector3.yAxis))
		if ahead > 0 and ahead < 45 and math.abs(side) < 7 then
			cop.dodge = if side > 0 then -1 else 1
			cop.dodgeUntil = os.clock() + 0.8
			return
		end
	end
end

local function drive(cop: Cop, dt: number)
	local sim = cop.sim
	local now = os.clock()
	local throttle, steer = 0, 0
	if CarPhysics.isWrecked(sim) then
		CarPhysics.step(sim, dt, 0, 0) -- the tumble, then back on its wheels (also mid-flight / held)
		return
	end
	if cop.holding and not cop.flying then
		CarPhysics.step(sim, dt, if sim.speed > 1 then -1 elseif sim.speed < -1 then 1 else 0, 0)
		return
	end
	if cop.flying and cop.flyAim and not spinning(cop) then
		CarPhysics.fly(sim, dt, cop.flyAim :: Vector3, cop.flySpeed)
		return
	end
	if spinning(cop) then
		throttle, steer = 0, 0
	elseif now < cop.reverseUntil then
		throttle, steer = -1, cop.reverseSteer
	elseif cop.useRoute then
		throttle, steer = CarPhysics.autopilot(sim)
	elseif cop.aim then
		-- touching the car it chases (BUMP boxes; the car cached by think): no faster along its own
		-- heading than that car goes, no ramming on. Pushing on at full throttle bumped into it again and
		-- again, "humping" it from behind (2026-10-29, user: "when it hits me stop making it hump me. like
		-- make it continuously drive straight", "it looks like the cop car is humping me from behind not
		-- sure how appropriate that is for kids"): behind a stopped car it stops, behind a moving one it
		-- follows at its speed
		-- A car standing still (Police.CalmBelow, pulled over) is pulled up to, not rammed (a ram at full
		-- speed launched it and held off the cuffs), and for Police.TouchCalm s after touching the car a
		-- cop doesn't ram it again: at most a little faster than it, slower the closer it is
		local aimSpeed = cop.aimSpeed
		local tb = if cop.touchCar and cop.mode == "pursuit" then cop.touchCar.PrimaryPart else nil
		local touching, calm = false, false
		if tb then
			local look = flat(cop.chassis.CFrame.LookVector)
			local along = math.max(0, tb.AssemblyLinearVelocity:Dot(look))
			touching = Traffic.overlap(tb.CFrame, BUMP_ME, cop.chassis.CFrame, BUMP_COP)
			if touching then
				cop.touchAt = now
			end
			local tv = tb.AssemblyLinearVelocity
			if touching or now - cop.touchAt < P.TouchCalm or Vector3.new(tv.X, 0, tv.Z).Magnitude < P.CalmBelow then
				calm = true
				local gap = (tb.Position - cop.chassis.Position).Magnitude - 15 -- (about bumper to bumper)
				aimSpeed = math.min(aimSpeed, along + (if touching then 0 else math.clamp(gap * 0.5, 8, 20)))
			end
		end
		throttle, steer = CarPhysics.steerToward(sim, cop.aim, aimSpeed)
		if touching and sim.speed > aimSpeed then
			throttle = -0.7 -- never push the car along
		end
		-- full commitment when ramming (not on a roof: there it brakes at the edges), unless calm
		if throttle >= 0 and cop.target and not cop.roofCareful and not cop.gentle and not calm then
			throttle = 1
		end
	end
	if now < cop.slowUntil then
		local cap = P.TrafficSlowSpeed
		if sim.speed > cap then
			throttle = -0.6
		end
	end
	CarPhysics.step(sim, dt, throttle, steer)
end

-- Management (1 Hz) -------------------------------------------------------------------------

-- How many of the server's cops each chased player may have: what they want (Units + oncoming), as far as the cap goes round evenly
-- (2026-11-04, user: "the cops just stopped chasing someone": first come, first served, one INSANE and one HARD chase filled the
-- cap and any other chased player had no cops at all, or lost theirs one by one).
local function fairShares(chased: { [Player]: number }, cap: number): { [Player]: number }
	local list = {}
	for player, heat in chased do
		local D = profileFor(player)
		local O = D.Oncoming
		local xu, xo = overtimeOf(player)
		local S = stockOf(player) -- (NORMAL's first 1:30: one cop, EarlyUnits; a first ever chase's first minute: no oncoming, FirstChase)
		table.insert(list, { player = player, want = math.min(D.Units[heat] + xu, S.UnitsCap) + (if O and not S.Gentle then (O.Count[heat] or 0) + xo else 0) })
	end
	table.sort(list, function(a, b)
		if a.want ~= b.want then
			return a.want < b.want
		end
		return a.player.UserId < b.player.UserId
	end)
	local out, left = {}, cap
	for i, e in list do
		local give = math.min(e.want, math.ceil(left / (#list - i + 1)))
		out[e.player] = give
		left -= give
	end
	return out
end

local function manage()
	local CS = svc("ChaseService")
	if not CS or not folder then
		return
	end
	refreshRayFilter()
	local chased = CS:chased()
	local now = os.clock()
	local landBudget = LAND_PER_TICK -- (a full server's teleports are spread over the ticks)
	-- patrols near a newly chased player join in, while that player's pack has room (2026-11-06: every patrol within 600 joined until then, so a
	-- NORMAL chase could start with 3-5 cops; its first 1:30 is one cop now, Difficulty.EarlyUnits)
	for player, heat in chased do
		local body = bodyOf(player)
		if body then
			local p = body.Position
			local D = profileFor(player)
			local xu = overtimeOf(player)
			local room = math.min(D.Units[heat] + xu, stockOf(player).UnitsCap)
			for _, cop in cops do
				if cop.target == player and not cop.oncoming then
					room -= 1
				end
			end
			for _, cop in cops do
				if room <= 0 then
					break
				end
				if cop.mode == "patrol" and (cop.chassis.Position - p).Magnitude < 600 then
					cop.mode = "pursuit"
					cop.target = player
					cop.model:SetAttribute("Mode", "pursuit")
					cop.model:SetAttribute("TargetId", player.UserId)
					cop.model:SetAttribute("ChaseOf", player.UserId)
					room -= 1
				end
			end
		end
	end
	-- despawn: lost targets, too far, stuck, leavers
	for i = #cops, 1, -1 do
		local cop = cops[i]
		local pos = cop.chassis.Position
		local remove = false
		local reason = ""
		-- a cop held for an arrest that isn't going on any more lets go after HOLD_LIMIT s (2026-11-05 audit: a player leaving mid-arrest left
		-- the cops round them held for good, never moved, recycled or removed, each one a slot of the server's cap gone until it restarted)
		if cop.holding then
			cop.heldSince = cop.heldSince or now
			local AS = svc("ArrestService")
			local busy = cop.target ~= nil and AS ~= nil and AS.isArresting ~= nil and AS:isArresting(cop.target)
			if not busy and now - (cop.heldSince :: number) > HOLD_LIMIT then
				cop.holding = false
				cop.model:SetAttribute("Holding", false)
				cop.heldSince = nil
				PoliceService.debugRemovals["hold let go"] = (PoliceService.debugRemovals["hold let go"] or 0) + 1
			end
		else
			cop.heldSince = nil
		end
		if cop.mode == "pursuit" then
			if not cop.target or not chased[cop.target] then
				cop.mode = "leave"
				cop.leaveAt = now
				cop.target = nil
				cop.model:SetAttribute("Mode", "leave")
				cop.model:SetAttribute("TargetId", 0)
			else
				local body = bodyOf(cop.target :: Player)
				if not body then
					remove, reason = true, "no target body"
				else
					local d = (body.Position - pos).Magnitude
					local R = recycleOf(cop.target, (profileFor(cop.target)).Recycle) -- (thinned with no helicopter over them)
					-- (left behind: flat while a high-roof chase's player is up on a roof, PoliceRoof.recycleDistance / PoliceFlightConfig.HighRoofs)
					local behind = PoliceRoof.recycleDistance(cop, body.Position, d)
					if d > P.DespawnFar then
						remove, reason = true, "too far"
					elseif now - cop.progressAt > P.RespawnStuck and d > 200 then
						remove, reason = true, "stuck"
					elseif R and (behind > R.Far or cop.trapped or cop.stuckOut) and not cop.oncoming and not cop.holding then
						-- left behind (outrun, or a long way round): after R.After s it is teleported closer
						-- (R.Land: warp, one per R.Every s per chase; 2026-10-30, user: "if the player goes
						-- too far from the police then the police teleport a little closer rather than having
						-- to catch up by driving all the way"), or, without Land or a spot for it, replaced by
						-- a fresh cop near the target (the spawn loop below; ahead of them with R.Ahead), so a
						-- chase never goes quiet while the pack drives back (2026-10-28, user: "when you run
						-- away and they already spawned, they take a long time to get to you")
						-- Trapped off the road (Lib/PoliceOffroad: behind the Ring's sound wall ...): the same, at once
						cop.farSince = cop.farSince or now
						local far = now - (cop.farSince :: number)
						if far >= R.After or cop.trapped or cop.stuckOut then
							local player = cop.target :: Player
							if R.Land and not cop.flying and not cop.air and not cop.onRoof then
								-- (spun out or tumbling is fine: it comes back fresh. The others wait their turn)
								if now - (lastWarp[player] or -math.huge) >= (R.Every or 2) and landBudget > 0 then
									landBudget -= 1
									lastWarp[player] = now
									if warp(cop, R) then
										continue
									end
									cop.noSpot = true
								end
								if cop.noSpot and far >= R.After + 4 then
									remove, reason = true, "recycled (no spot)"
								end
							else
								remove, reason = true, "recycled"
							end
						end
					else
						cop.farSince = nil
					end
				end
			end
		end
		if cop.mode == "leave" then
			local nearPlayer = false
			for _, pl in Players:GetPlayers() do
				local body = bodyOf(pl)
				local char = pl.Character
				local root = char and char:FindFirstChild("HumanoidRootPart")
				if (body and (body.Position - pos).Magnitude < 350) or (root and root:IsA("BasePart") and (root.Position - pos).Magnitude < 350) then
					nearPlayer = true
				end
			end
			if cop.holding then
				cop.leaveAt = now -- still waiting for its officer: the leave clock starts after
			end
			-- gone from around the players, or still here after LeaveFade s (stuck, blocked, no
			-- route): fade out
			if not cop.holding and (not nearPlayer or now - cop.leaveAt > (P.LeaveFade or 7)) then
				remove, reason = true, if nearPlayer then "leave timeout" else "left"
			end
		elseif cop.mode == "patrol" then
			-- a patrol stays while any player (driving or on foot) is within 1100 studs; one
			-- left behind is removed after DespawnIdle (instantly, out of sight) and respawns ahead
			local nearPlayer = false
			for _, pl in Players:GetPlayers() do
				local body = bodyOf(pl)
				local root = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
				local at = (body and body.Position) or (root and root:IsA("BasePart") and root.Position)
				if at and (at - pos).Magnitude < 1100 then
					nearPlayer = true
				end
			end
			if not nearPlayer and now - cop.spawnedAt > P.DespawnIdle then
				remove, reason = true, "patrol idle"
			end
		end
		-- a cop on its side or roof (a crash, a curved wall base) never blocks a lane for long; one
		-- still tumbling from a ram gets back up by itself (CarPhysics)
		if cop.chassis.CFrame.UpVector.Y < 0.35 and not cop.flying and not wrecked(cop) then
			cop.flippedSince = cop.flippedSince or now
			if now - (cop.flippedSince :: number) > 2.5 then
				remove, reason = true, "flipped"
			end
		else
			cop.flippedSince = nil
		end
		if pos.Y < workspace.FallenPartsDestroyHeight + 50 or not cop.model.Parent then
			remove, reason = true, "void"
		end
		if remove then
			-- fade out only where a player could be looking (one within FADE_NEAR studs); off
			-- in the distance, fallen out of the world or already gone: remove at once
			local seen = false
			if reason ~= "void" and cop.model.Parent then
				for _, pl in Players:GetPlayers() do
					local body = bodyOf(pl)
					local root = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
					local at = (body and body.Position) or (root and root:IsA("BasePart") and root.Position)
					if at and (at - pos).Magnitude < FADE_NEAR then
						seen = true
						break
					end
				end
			end
			PoliceService.debugRemovals[reason] = (PoliceService.debugRemovals[reason] or 0) + 1
			logRemoval(("%.0f %s %s age %.0f %s"):format(now, reason, cop.mode, now - cop.spawnedAt, if seen then "fade" else "instant"))
			despawn(cop, seen)
		end
	end
	-- spawn pursuers per chased player, within the global cap (oncoming cops are counted apart:
	-- they come on top of Units)
	local per: { [Player]: number } = {}
	local onc: { [Player]: number } = {}
	for _, cop in cops do
		if cop.target then
			local count = if cop.oncoming then onc else per
			count[cop.target] = (count[cop.target] or 0) + 1
		end
	end
	local cap = CC.Chase.GlobalPoliceCap
	local fair = fairShares(chased, cap)
	for player, heat in chased do
		local D = profileFor(player)
		local share = fair[player]
		local xu, xo = overtimeOf(player)
		local want = math.min(D.Units[heat] + xu, stockOf(player).UnitsCap, share) -- (UnitsCap: NORMAL's first 1:30 one cop, EarlyUnits)
		-- oncoming cops that got past their target join the pack while it has room; the others
		-- drive off (so the next one can come at them from the front)
		if (per[player] or 0) > want then
			for _, cop in cops do
				if (per[player] or 0) <= want then
					break
				end
				if cop.target == player and cop.passedAt and not cop.oncoming and not cop.holding then
					cop.mode = "leave"
					cop.leaveAt = now
					cop.target = nil
					cop.model:SetAttribute("Mode", "leave")
					cop.model:SetAttribute("TargetId", 0)
					per[player] -= 1
				end
			end
		end
		local O = D.Oncoming
		local wantOncoming = if O and not stockOf(player).Gentle then (O.Count[heat] or 0) + xo else 0 -- (none in a first ever chase's first minute)
		if wantOncoming > (onc[player] or 0) and #cops < cap and (per[player] or 0) + (onc[player] or 0) < share and now - (lastOncoming[player] or 0) >= O.Every * stockOf(player).OncomingEvery then
			-- Teleport.Share of them teleported into their path (teleOncomingPoint), the rest driving down
			-- their road (oncomingPoint); off-road every one is teleported (the road kind would start on
			-- some road beside them and never reach them); when one kind finds no spot the other is tried
			-- (2026-10-30, user: "sometimes make it teleport rather than drive based. Since sometimes people
			-- run outside of roads too")
			local T = O.Teleport
			local car = drivingCar(player)
			local ch = car and car.PrimaryPart
			local offRoad = ch ~= nil and not select(2, groundLevel(ch.Position))
			local tele = T ~= nil and (offRoad or rng:NextNumber() < (T.Share or 0) * (if heliThins(player) then HeliConfig.Teleports.OncomingShare else 1))
			local cf = if tele then teleOncomingPoint(player, O, T) else oncomingPoint(player, O)
			if not cf and T then
				tele = not tele
				cf = if tele then teleOncomingPoint(player, O, T) else oncomingPoint(player, O)
			end
			if cf then
				lastOncoming[player] = now
				local cop = spawnCop(cf, player, "pursuit")
				if cop then
					cop.oncoming = true
					cop.useRoute = false
					cop.model:SetAttribute("Oncoming", true) -- (tests; cleared once past the target)
					-- NoPass (HARD, a car with an upgrade track under 3, from 1:00; Difficulty.NoPass, 2026-11-06): it can't be crashed through
					local noPass = stockOf(player).NoPass
					if noPass > 0 and rng:NextNumber() < noPass then
						cop.model:SetAttribute("NoPass", true)
					end
					if tele then
						cop.model:SetAttribute("Teleported", true) -- (tests)
						launch(cop, (cop.model:GetAttribute("TopSpeed") or 100) * (T.Speed or 0.55))
					end
					noteWarp(if tele then "oncomingTeleport" else "oncomingRoad")
				end
			end
		end
		local have = per[player] or 0
		if have < want and #cops < cap and now - (lastSpawn[player] or 0) >= D.SpawnInterval then
			-- free a patrol slot when at the cap
			local body = bodyOf(player)
			if body then
				local p = body.Position
				-- (Recycle.Ahead: in front of a moving target, so new cops meet them instead of trailing)
				local v = body.AssemblyLinearVelocity
				local hv = Vector3.new(v.X, 0, v.Z)
				local ahead = if D.Recycle and D.Recycle.Ahead and hv.Magnitude > 30 and not stockOf(player).Gentle then hv.Unit else nil
				local R = D.Recycle
				local cf: CFrame? = nil
				if R and R.Land and landBudget > 0 and PoliceOffroad.targetOff(player) then
					-- off the road: open ground near them, not a road that may have no way off it near them
					landBudget -= 1
					cf = landPoint(player, R.Land[1], R.Land[2] * 1.5, ahead ~= nil)
					if cf then
						noteWarp("spawnOpen")
					end
				end
				cf = cf or spawnPointNear(p, P.SpawnMin, P.SpawnMax, rng, ahead)
				if not cf and R and R.Land and landBudget > 0 then
					-- no road within reach (far off-road): open ground near them, out of their sight
					landBudget -= 1
					cf = landPoint(player, R.Land[1], R.Land[2] * 1.5, ahead ~= nil)
					if cf then
						noteWarp("spawnOpen")
					end
				end
				if cf then
					lastSpawn[player] = now
					spawnCop(cf, player, "pursuit")
				end
			end
		elseif have < want and #cops >= cap then
			-- full: a patrol or a cop driving off makes room, else one of whoever has more than their share drives off (fairShares)
			local give: Cop? = nil
			for _, cop in cops do
				if cop.mode ~= "pursuit" and not cop.holding then
					give = cop
					break
				end
			end
			if give then
				despawn(give, true)
			else
				local most, far = 0, -1
				for _, cop in cops do
					local t = cop.target
					if t and t ~= player and not cop.holding and not cop.air and not cop.onRoof then
						local over = (per[t] or 0) + (onc[t] or 0) - (fair[t] or 0)
						local body = bodyOf(t)
						local d = if body then (body.Position - cop.chassis.Position).Magnitude else math.huge
						if over > 0 and (over > most or (over == most and d > far)) then
							give, most, far = cop, over, d
						end
					end
				end
				if give then
					local t = give.target :: Player
					if give.oncoming then
						onc[t] -= 1
					else
						per[t] -= 1
					end
					give.mode = "leave"
					give.leaveAt = now
					give.target = nil
					give.model:SetAttribute("Mode", "leave")
					give.model:SetAttribute("TargetId", 0)
				end
			end
		end
	end
	-- patrols in free roam
	local patrols = 0
	for _, cop in cops do
		if cop.mode == "patrol" then
			patrols += 1
		end
	end
	local players = Players:GetPlayers()
	if patrols < P.PatrolCount and #cops < cap - 2 and #players > 0 then
		local pl = players[rng:NextInteger(1, #players)]
		local body = bodyOf(pl)
		if body and not chased[pl] then
			local cf = spawnPointNear(body.Position, 350, 900, rng)
			if cf then
				spawnCop(cf, nil, "patrol")
			end
		end
	end
	-- roadblocks
	for player, heat in chased do
		local D = profileFor(player)
		if heat >= D.Roadblocks.FromLevel and not stockOf(player).Gentle then -- (none in a first ever chase's first minute)
			local active = false
			for _, rb in roadblocks do
				if rb.owner == player then
					active = true
				end
			end
			local interval = D.Roadblocks.Interval[heat]
			if not active and now - (lastRoadblock[player] or 0) >= interval then
				local car = drivingCar(player)
				if car then
					local ch = car.PrimaryPart :: BasePart
					local v = ch.AssemblyLinearVelocity
					if Vector3.new(v.X, 0, v.Z).Magnitude > 30 then
						lastRoadblock[player] = now
						makeRoadblock(player, ch.Position, flat(v))
					end
				end
			end
		end
	end
	for i = #roadblocks, 1, -1 do
		local rb = roadblocks[i]
		local body = rb.owner.Parent and bodyOf(rb.owner)
		local passed = false
		if body then
			local d = (body.Position - rb.pos).Magnitude
			if d < 60 then
				rb.reached = true
			end
			passed = rb.reached and d > CC.Roadblock.PassedDistance
		end
		-- (this read `not car`, a name left over from before the loop used `body`: a nil global, so every
		-- roadblock was gone on the next tick, a second after it appeared; fixed 2026-10-30, user: "Yes, fix
		-- roadblocks")
		if now > rb.expires or passed or not body then
			local strip = rb.model:FindFirstChild("SpikeStrip")
			if strip then
				spikeHits[strip] = nil
			end
			rb.model:Destroy()
			table.remove(roadblocks, i)
		end
	end
end

-- Contacts (10 Hz): spikes on players, players ramming cops, cops hitting players' cars ------

local function contacts()
	local CS = svc("ChaseService")
	local VS = svc("VehicleService")
	for _, player in Players:GetPlayers() do
		local car = drivingCar(player)
		if car then
			local ch = car.PrimaryPart :: BasePart
			local pos = ch.Position
			local prev = carPrev[player] or pos
			carPrev[player] = pos
			-- spike strips (only their own roadblock's: other players don't see it, Shared/CopView)
			for _, rb in roadblocks do
				local strip = rb.owner == player and rb.model:FindFirstChild("SpikeStrip")
				if strip and strip:IsA("BasePart") then
					local hits = spikeHits[strip] or {}
					spikeHits[strip] = hits
					if not hits[player] and segHitsBox(prev, pos, strip, Vector3.new(3, 3.5, 6)) then
						hits[player] = true
						if VS and VS.setSpiked then
							pcall(VS.setSpiked, VS, player, CC.Roadblock.SpikeSeconds)
						end
						Net.fire(player, "Event", { type = "Spiked" })
						Net.fireAll("Event", { type = "Fx", kind = "Spike", pos = pos })
					end
				end
			end
			-- ramming a cop; and a cop hitting this car (2026-10-29, user: "i also kept getting bumped by
			-- the police and getting bumped so hard it was resetting the arrest bar"): ChaseService:copBump,
			-- so the shove doesn't count as driving off (the pull-over bar, a running officer)
			if CS then
				local v = ch.AssemblyLinearVelocity
				local kick = (v - (velPrev[player] or v)).Magnitude
				velPrev[player] = v
				local bumped = false
				for _, cop in cops do
					if cop.target ~= player then
						continue -- (their own cops only: others' pass through their car, Shared/CopView)
					end
					local cp = cop.chassis.Position
					local d = (cp - pos).Magnitude
					if d <= P.RamRadius then
						local toCop = (cp - pos).Unit
						local closing = (v - cop.chassis.AssemblyLinearVelocity):Dot(toCop)
						-- (their own car must be the one moving into it: a cop catching them up from behind closed just as fast and counted as their
						-- ram, so with NORMAL's cops on their tail the chase clock ran minutes ahead, 2026-11-06, user: "on normal i had so many cops
						-- after 2 minutes it was like 10")
						if closing >= P.RamSpeed and v:Dot(toCop) >= P.RamSpeed and CS:isChased(player) and os.clock() - cop.ramAt > 3 then
							-- ramming a cop escalates the chase
							cop.ramAt = os.clock()
							CS:addProgress(player, P.RamCopProgress, "RamCop")
						end
					end
					if not bumped and d <= P.BumpRadius then
						local cv = cop.chassis.AssemblyLinearVelocity
						local n = flat(cp - pos) -- toward the cop
						local closing = (v - cv):Dot(n)
						if kick >= P.BumpKick then
							bumped = true -- the shove itself (the server sees the car's new speed a moment later)
						elseif -cv:Dot(n) >= P.BumpSpeed and closing >= P.BumpSpeed then
							-- driving into the car: touching by the next check (the cop's box a step ahead)
							bumped = Traffic.overlap(ch.CFrame, BUMP_ME, cop.chassis.CFrame - n * math.min(closing * 0.12, 8), BUMP_COP)
						end
					end
				end
				if bumped and CS.copBump then
					CS:copBump(player)
				end
			end
		else
			carPrev[player] = nil
			velPrev[player] = nil
		end
	end
	for strip in spikeHits do
		if not strip.Parent then
			spikeHits[strip] = nil
		end
	end
end

function PoliceService:Init()
	pcall(function()
		PhysicsService:RegisterCollisionGroup(GROUP)
	end)
	local fx = workspace:FindFirstChild("ChaseFx")
	if not fx then
		fx = Instance.new("Folder")
		fx.Name = "ChaseFx"
		fx.Parent = workspace
	end
	fxFolder = fx :: Folder
	refreshRayFilter()
	Net.on("RamCop", ramCop)
	Net.on("AirPassCop", airPassCop)
	Players.PlayerRemoving:Connect(function(p)
		PoliceService:holdTarget(p, false) -- (mid-arrest: release() alone left them held for good)
		PoliceService:release(p)
		lastRoadblock[p] = nil
		lastPing[p] = nil
		carPrev[p] = nil
		velPrev[p] = nil
	end)
end

function PoliceService:Start()
	folder = workspace:WaitForChild("Cars", 30) :: Folder?
	refreshRayFilter()
	PoliceRoof.init({
		rayParams = rayParams,
		lineOfSight = lineOfSight,
		isStunt = isStunt,
		profileFor = profileFor,
		fliesAfter = fliesAfter,
		bodyOf = bodyOf,
		drivingCar = drivingCar,
		setFlying = setFlying,
		setRoute = setRoute,
		cops = function()
			return cops
		end,
		chased = function()
			local CS = svc("ChaseService")
			return if CS then CS:chased() else {}
		end,
		topOf = function(cop: Cop): number
			return cop.model:GetAttribute("TopSpeed") or 100
		end,
		despawn = function(cop: Cop, reason: string)
			PoliceService.debugRemovals[reason] = (PoliceService.debugRemovals[reason] or 0) + 1
			logRemoval(("%.0f %s %s age %.0f fade"):format(os.clock(), reason, cop.mode, os.clock() - cop.spawnedAt))
			despawn(cop, true)
		end,
	})
	PoliceOffroad.init({
		rayParams = rayParams,
		isStunt = isStunt,
		profileFor = profileFor,
		bodyOf = bodyOf,
		groundLevel = groundLevel,
		propService = function()
			return svc("PropService")
		end,
		chased = function()
			local CS = svc("ChaseService")
			return if CS then CS:chased() else {}
		end,
	})
	local VS = svc("VehicleService")
	if VS and VS.CarSpawned then
		VS.CarSpawned:Connect(function(_player: Player, model: Model)
			model:SetAttribute("ChaseSpawnClock", os.clock())
		end)
	end
	RunService.PreSimulation:Connect(function(dt)
		for i = #cops, 1, -1 do
			local cop = cops[i]
			if cop.model.Parent then
				local ok, err = pcall(drive, cop, dt)
				if not ok then
					warn("[PoliceService] drive:", err)
				end
			end
		end
	end)
	local thinkAcc, manageAcc, dodgeAcc, filterAcc = 0, 0, 0, 0
	RunService.Heartbeat:Connect(function(dt)
		thinkAcc += dt
		manageAcc += dt
		dodgeAcc += dt
		filterAcc += dt
		if thinkAcc >= 0.1 then
			local step = thinkAcc
			thinkAcc = 0
			local okR, errR = pcall(PoliceRoof.update)
			if not okR then
				warn("[PoliceService] roofs:", errR)
			end
			local okO, errO = pcall(PoliceOffroad.update)
			if not okO then
				warn("[PoliceService] off road:", errO)
			end
			for i = #cops, 1, -1 do
				local ok, err = pcall(think, cops[i], step)
				if not ok then
					warn("[PoliceService] think:", err)
				end
			end
			local ok, err = pcall(contacts)
			if not ok then
				warn("[PoliceService] contacts:", err)
			end
		end
		if dodgeAcc >= 0.3 then
			dodgeAcc = 0
			for _, cop in cops do
				pcall(dodgeTraffic, cop)
			end
		end
		if manageAcc >= 1 then
			manageAcc = 0
			for _, cop in cops do
				syncStreaming(cop)
			end
			local ok, err = pcall(manage)
			if not ok then
				warn("[PoliceService] manage:", err)
			end
		end
		if filterAcc >= 3 then
			filterAcc = 0
			for _, cop in cops do
				CarPhysics.refreshFilter(cop.sim)
			end
		end
	end)
end

return PoliceService
