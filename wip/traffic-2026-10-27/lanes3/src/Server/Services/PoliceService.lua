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
	                 attribute Flying, CarPhysics.fly); they land once it has been down a moment.
	  roofs          (2026-10-23) a target on a building roof: up to Flyers cops fly up on the
	                 jets, land near them and chase on the roof; the rest wait below; they
	                 fly back down when the target leaves (Lib/PoliceRoof,
	                 Shared/PoliceFlightConfig; called first in think).
	  on foot        a thief out of their car is chased on foot (ChaseService.bodyOf);
	                 spikes, rams and speeding only count for players driving.
	  spin-outs      traffic crashes: SpinUntil/SpinDir (CarPhysics spins them),
	                 blind and harmless while spinning; the player responsible gets a takedown.
	Difficulty (2026-10-20): every number that makes the police harder comes from the chased
	player's ChaseConfig.Difficulty table (Units, TopSpeed, Accel, TrafficAwareness and
	RadioPing per escalation level, DirectRange, RamRange, CatchUpBoost, Fly / FlySpeed,
	Roadblocks); patrols use Normal level 1. Server cap ChaseConfig.Chase.GlobalPoliceCap.
	Patrols no longer start chases (a chase is the player's choice). ArrestService stops a
	cop next to the player (holdCop) while its officer makes the arrest.
	  PoliceService:nearestCop(pos, maxDist) -> Cop? ; PoliceService:holdCop(cop, on)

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

local CC = ChaseConfig
local P = CC.Police
local PoliceService = {}

local GROUP = "Police"

export type Cop = {
	id: number,
	model: Model,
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
}

local cops: { Cop } = {}
local nextId = 0
local folder: Folder? = nil
local fxFolder: Folder
local services: { [string]: any } = {}
local graph: any = nil
local lastSpawn: { [Player]: number } = {}
local lastRoadblock: { [Player]: number } = {}
local lastPing: { [Player]: number } = {}
local roadblocks: { any } = {}
local spikeHits: { [Instance]: { [Player]: boolean } } = {}
local carPrev: { [Player]: Vector3 } = {}
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true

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

local function ground(pos: Vector3): Vector3?
	local res = workspace:Raycast(pos + Vector3.new(0, 30, 0), Vector3.new(0, -120, 0), rayParams)
	return if res then res.Position else nil
end

local function lineOfSight(a: Vector3, b: Vector3): boolean
	local up = Vector3.new(0, 2.5, 0)
	local res = workspace:Raycast(a + up, (b - a), rayParams)
	return res == nil
end

local function spinning(cop: Cop): boolean
	local u = cop.model:GetAttribute("SpinUntil")
	return type(u) == "number" and u > serverNow()
end

-- flung by a player's car and still tumbling (knockCop; CarPhysics puts it back on its wheels)
local function wrecked(cop: Cop): boolean
	return CarPhysics.isWrecked(cop.sim)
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
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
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
		sim = CarPhysics.new(model),
		target = target,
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

-- A road point `minD..maxD` from pos, preferring PoliceSpawn parts, else road nodes.
local function spawnPointNear(pos: Vector3, minD: number, maxD: number, rng: Random): CFrame?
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
		for name, p in g.nodes do
			local d = (Vector3.new(p.X, pos.Y, p.Z) - pos).Magnitude
			if d >= minD and d <= maxD and #(g.adj[name] or {}) > 0 then
				local q = p + Vector3.new(0, g.top, 0)
				table.insert(options, CFrame.lookAt(q, q + flat(pos - q)))
			end
		end
	end
	if #options == 0 then
		return nil
	end
	local cf = options[rng:NextInteger(1, #options)]
	local hit = ground(cf.Position)
	if hit then
		cf = CFrame.lookAt(hit, hit + flat(pos - hit))
	end
	return cf
end

local rng = Random.new()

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
-- contacts() is unchanged.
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
	knockCop(cop, rel, away)
end

function PoliceService:cops(): { Cop }
	return cops
end

-- The nearest working (not spinning) cop to pos within maxDist.
function PoliceService:nearestCop(pos: Vector3, maxDist: number): Cop?
	local best, bestD = nil, maxDist
	for _, cop in cops do
		if cop.model.Parent and not spinning(cop) and not wrecked(cop) then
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
			rb.model:Destroy()
			table.remove(roadblocks, i)
		end
	end
	lastSpawn[player] = nil
end

-- What the police know about a player right now: seen by any active cop with line of sight
-- within SightRange, and the distance to the nearest active (not spinning) cop.
function PoliceService:observe(player: Player, pos: Vector3): (boolean, number)
	local seen, nearest = false, math.huge
	for _, cop in cops do
		if not spinning(cop) then
			local d = (cop.chassis.Position - pos).Magnitude
			if d < nearest then
				nearest = d
			end
			if cop.sees[player] then
				seen = true
			end
		end
	end
	return seen, nearest
end

-- Roadblocks ------------------------------------------------------------------------------

local function makeRoadblock(player: Player, pos: Vector3, heading: Vector3)
	local g = roads()
	if not g then
		return
	end
	local R = CC.Roadblock
	local ahead = Traffic.ahead(g, pos, heading, R.Ahead, R.MinNodeClearance)
	if not ahead then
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
	-- spike strip from the cruisers to SpikeGap short of the open curb
	local x0 = blockedEdge + side * cover
	local x1 = side * (W / 2 - R.SpikeGap)
	if (x1 - x0) * side > 2 then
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
PoliceService.isStuntAt = function(_self: any, pos: Vector3): boolean
	return nearStunt(pos)
end
local function targetInfo(player: Player): (Vector3?, Vector3, boolean, boolean)
	local body = bodyOf(player)
	if not body then
		return nil, Vector3.zero, false, false
	end
	local pos = body.Position
	-- airborne or on a stunt surface: nothing solid within reach below
	local res = workspace:Raycast(pos, Vector3.new(0, -9, 0), rayParams)
	local stunt = res == nil or isStunt(res.Instance)
	if not stunt then
		-- on a wall ride / loop / bowl the ground is along the car's own down, not world down;
		-- and right beside a stunt feature cops must not steer into it (they flip and block
		-- the lane): regroup on the nearest lane instead
		local side = workspace:Raycast(pos, -body.CFrame.UpVector * 9, rayParams)
		stunt = side ~= nil and isStunt(side.Instance) or nearStunt(pos)
	end
	local flying = false
	local car = drivingCar(player)
	if car and car:GetAttribute("Flying") == true then
		flying = true
	elseif res == nil then
		local far = workspace:Raycast(pos, Vector3.new(0, -FLY_HEIGHT, 0), rayParams)
		flying = far == nil
	end
	return pos, body.AssemblyLinearVelocity, stunt, flying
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
	local top = D.TopSpeed[heat]
	model:SetAttribute("TopSpeed", top)
	model:SetAttribute("Accel", D.Accel[heat])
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
		table.insert(PoliceService.debugRemovalLog, ("%.0f safe zone leave age %.0f fade"):format(now, now - cop.spawnedAt))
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
	-- not stuck)
	local moved = (pos - cop.progressPos).Magnitude
	if moved > 12 or (cop.mode == "patrol" and (model:GetAttribute("AutopilotSpeed") or P.PatrolSpeed) <= 3) then
		cop.progressPos = pos
		cop.progressAt = now
	elseif now - cop.progressAt > P.StuckSeconds and now > cop.reverseUntil + 0.5 then
		cop.reverseUntil = now + P.ReverseSeconds
		cop.reverseSteer = if (cop.sim.steer or 0) > 0 then -1 else 1
		cop.progressAt = now
	end

	if cop.mode == "pursuit" and cop.target then
		local player = cop.target :: Player
		-- a lazy difficulty (the eased first NORMAL chase) re-aims only every ThinkInterval s
		cop.gentle = D.FollowGap ~= nil
		local react = D.ThinkInterval
		if react and react > 0 then
			if now < (cop.nextThink or 0) then
				return
			end
			cop.nextThink = now + react
		end
		local tpos, tvel, stunt, flying = targetInfo(player)
		if not tpos then
			setFlying(cop, false)
			return
		end
		local zone = SafeZone.at(tpos)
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
		local sees = dist <= P.SightRange and lineOfSight(pos, tpos)
		if sees then
			cop.sees[player] = true
		end
		local CS = svc("ChaseService")
		-- a flying target: take off after it on the jets; land once it has been down a moment
		if flying then
			cop.landAt = now + 1.2
		end
		if not D.Fly then
			flying = false -- this difficulty's cops stay on the road
		end
		if flying or (cop.flying and now < cop.landAt) then
			setFlying(cop, true)
			local lead = math.clamp(dist / math.max(40, top), 0, 1.5)
			cop.flyAim = if dist <= D.RamRange then tpos + tvel * 0.15 else tpos + tvel * lead
			cop.flySpeed = top * D.FlySpeed * (if dist > P.CatchUpRange then D.CatchUpBoost else 1)
			cop.useRoute = false
			cop.aim = nil
			cop.progressAt = now
			return
		end
		setFlying(cop, false)
		if stunt then
			-- regroup on the road ahead of where they will come down
			local g = roads()
			local landing = tpos + Vector3.new(tvel.X, 0, tvel.Z) * 1.2
			local q = if g then (Traffic.nearestOnRoad(g, landing)) else landing
			setRoute(cop, q, top * P.RegroupSpeed)
			return
		end
		if sees and dist <= D.DirectRange then
			local Pr = D.Precise -- HARD: precise driving
			local lead = math.clamp(dist / math.max(30, cop.sim.speed), 0, 1.2) * (D.LeadScale or 1)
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
			elseif dist < 140 then
				local h = flat(tvel)
				local r = h:Cross(Vector3.yAxis)
				local bs = D.BlockScale or 1
				if cop.flank > 0 and dist < 90 then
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
			if now < cop.dodgeUntil then
				aim += flat(cop.chassis.CFrame.RightVector) * 9 * cop.dodge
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
			if lastPos and (pos - lastPos).Magnitude < 45 then
				goal = tpos -- reached the last sighting: search toward them, slowly
				setRoute(cop, goal, P.PatrolSpeed)
				return
			end
			local speed = top
			if dist > P.CatchUpRange then
				speed *= D.CatchUpBoost
				model:SetAttribute("TopSpeed", top * D.CatchUpBoost)
			end
			setRoute(cop, goal, speed)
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
		throttle, steer = CarPhysics.steerToward(sim, cop.aim, cop.aimSpeed)
		-- full commitment when ramming (not on a roof: there it brakes at the edges)
		if throttle >= 0 and cop.target and not cop.roofCareful and not cop.gentle then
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

local function manage()
	local CS = svc("ChaseService")
	if not CS or not folder then
		return
	end
	refreshRayFilter()
	local chased = CS:chased()
	local now = os.clock()
	-- patrols near a newly chased player join in
	for player, _ in chased do
		local body = bodyOf(player)
		if body then
			local p = body.Position
			for _, cop in cops do
				if cop.mode == "patrol" and (cop.chassis.Position - p).Magnitude < 600 then
					cop.mode = "pursuit"
					cop.target = player
					cop.model:SetAttribute("Mode", "pursuit")
					cop.model:SetAttribute("TargetId", player.UserId)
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
					if d > P.DespawnFar then
						remove, reason = true, "too far"
					elseif now - cop.progressAt > P.RespawnStuck and d > 200 then
						remove, reason = true, "stuck"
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
			table.insert(PoliceService.debugRemovalLog, ("%.0f %s %s age %.0f %s"):format(now, reason, cop.mode, now - cop.spawnedAt, if seen then "fade" else "instant"))
			if #PoliceService.debugRemovalLog > 40 then
				table.remove(PoliceService.debugRemovalLog, 1)
			end
			despawn(cop, seen)
		end
	end
	-- spawn pursuers per chased player, within the global cap
	local per: { [Player]: number } = {}
	for _, cop in cops do
		if cop.target then
			per[cop.target] = (per[cop.target] or 0) + 1
		end
	end
	local cap = CC.Chase.GlobalPoliceCap
	for player, heat in chased do
		local D = profileFor(player)
		local want = D.Units[heat]
		local have = per[player] or 0
		if have < want and #cops < cap and now - (lastSpawn[player] or 0) >= D.SpawnInterval then
			-- free a patrol slot when at the cap
			local body = bodyOf(player)
			if body then
				local p = body.Position
				local cf = spawnPointNear(p, P.SpawnMin, P.SpawnMax, rng)
				if cf then
					lastSpawn[player] = now
					spawnCop(cf, player, "pursuit")
				end
			end
		elseif have < want and #cops >= cap then
			for _, cop in cops do
				if cop.mode ~= "pursuit" then
					despawn(cop)
					break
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
		if heat >= D.Roadblocks.FromLevel then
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
		if now > rb.expires or passed or not car then
			rb.model:Destroy()
			table.remove(roadblocks, i)
		end
	end
end

-- Contacts (10 Hz): spikes on players, players ramming cops ------------------------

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
			-- spike strips
			for _, rb in roadblocks do
				local strip = rb.model:FindFirstChild("SpikeStrip")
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
			-- ramming a cop
			if CS then
				local v = ch.AssemblyLinearVelocity
				for _, cop in cops do
					local d = (cop.chassis.Position - pos).Magnitude
					if d <= P.RamRadius then
						local closing = (v - cop.chassis.AssemblyLinearVelocity):Dot((cop.chassis.Position - pos).Unit)
						if closing >= P.RamSpeed and CS:isChased(player) and os.clock() - cop.ramAt > 3 then
							-- ramming a cop escalates the chase
							cop.ramAt = os.clock()
							CS:addProgress(player, P.RamCopProgress, "RamCop")
						end
					end
				end
			end
		else
			carPrev[player] = nil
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
	Players.PlayerRemoving:Connect(function(p)
		PoliceService:release(p)
		lastRoadblock[p] = nil
		lastPing[p] = nil
		carPrev[p] = nil
	end)
end

function PoliceService:Start()
	folder = workspace:WaitForChild("Cars", 30) :: Folder?
	refreshRayFilter()
	PoliceRoof.init({
		rayParams = rayParams,
		isStunt = isStunt,
		profileFor = profileFor,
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
			table.insert(PoliceService.debugRemovalLog, ("%.0f %s %s age %.0f fade"):format(os.clock(), reason, cop.mode, os.clock() - cop.spawnedAt))
			despawn(cop, true)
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
