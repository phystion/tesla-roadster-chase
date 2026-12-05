--!strict
--[[
	PoliceOffroad (2026-11-02, user: "for police chases, for some reason the ai when a player goes off the
	road, the police just drive back to the roads for some reason. This doesnt make sense since this is an
	open world and the players can drive anywhere to run"): chase cops leave the road and come across open
	ground. Numbers in ChaseConfig.Police.OffRoad. PoliceService calls init once, update every think tick and
	these from think:

	  crossing(cop, player) -> bool
	      Does this cop drive across open ground to that player now? Yes when the player is off the road
	      (nothing of Map.Roads under them) or the cop is. No when both are on roads (the road network, as
	      ever), or when one of them is up on a flyover and the other isn't at its level (the only way between
	      them is by road).
	  way(cop, aim, speed, dist) -> (aim, speed)
	      The straight line to `aim` while a car can drive it, else round what is in the way: a look along
	      each direction, smallest turn first, the same side until the straight line is free again, which
	      gets a car round a building or along a wall. A look = the ground ahead (water, a drop or a rise no
	      car makes) + a car-sized box sweep (anything solid). Trees, lamps and other Breakable props don't
	      count: cars run them over, they don't hide anyone either (PoliceService lineOfSight, isProp).
	      A ledge (a hill's cliff edge, a low slab with room behind it) doesn't block a look either: the cop
	      jumps it when it gets there (hopLedge; the player's car gets up those, a cop's box stops dead).
	  drive(cop, aim, speed, dist)
	      way() for a cop with no road route: sets its aim, aim speed and drops the route.
	  clearProps(cop)
	      a cop stopped against a prop knocks it over (too slow to snap it the normal way).

	Trapped: blocked for TrapAfter s with no ground gained (the Ring's sound wall runs for thousands of studs
	with a few gaps): cop.trapped = true and PoliceService manage teleports it closer like a left-behind cop;
	a difficulty without Recycle.Land (the first chase) takes the road for ByRoad s instead.
	Debug: PoliceOffroad.debug (counters), PoliceOffroad.targetOff(player).
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ChaseConfig = require(Shared:WaitForChild("ChaseConfig"))
local DriveConfig = require(Shared:WaitForChild("DriveConfig"))

local O = ChaseConfig.Police.OffRoad
local AIR_GRAVITY = DriveConfig.AirGravity -- (CarPhysics in the air)
local UP = Vector3.yAxis
local PROP_TAG = "Breakable"

local PoliceOffroad = {}

PoliceOffroad.debug = { looks = 0, rounds = 0, noWay = 0, trapped = 0, byRoad = 0, props = 0, hops = 0 }

type RoadState = { off: boolean, y: number, count: number, at: number }

local api: any = nil
local states: { [Player]: RoadState } = {}
local navParams = RaycastParams.new() -- the box sweep: what a car can't drive through
navParams.FilterType = Enum.RaycastFilterType.Exclude
navParams.RespectCanCollide = true
navParams.IgnoreWater = true
local propOverlap = OverlapParams.new() -- clearProps
propOverlap.FilterType = Enum.RaycastFilterType.Exclude
propOverlap.RespectCanCollide = true
propOverlap.MaxParts = 40
local filterAt = -math.huge
local budget = 0 -- looks left this think tick, server-wide

-- the directions a look goes, as turns off the straight line
local TURNS: { [number]: CFrame } = {}
for _, a in O.Angles do
	TURNS[a] = CFrame.Angles(0, math.rad(a), 0)
	TURNS[-a] = CFrame.Angles(0, -math.rad(a), 0)
end

local function newState(): RoadState
	return { off = false, y = 0, count = 0, at = 0 }
end

local function syncFilter()
	local list = table.clone(api.rayParams.FilterDescendantsInstances)
	local props = CollectionService:GetTagged(PROP_TAG)
	table.move(props, 1, #props, #list + 1, list)
	navParams.FilterDescendantsInstances = list
end

-- The prop a car runs over (a tree, a lamp post, a sign) that inst is part of: tagged on it or on its model.
local function propOf(inst: Instance): Instance?
	local cur: Instance? = inst
	for _ = 1, 4 do
		if not cur or cur == workspace then
			return nil
		end
		if CollectionService:HasTag(cur, PROP_TAG) then
			return cur
		end
		cur = cur.Parent
	end
	return nil
end

function PoliceOffroad.isProp(inst: Instance): boolean
	return propOf(inst) ~= nil
end

-- A cop that has stopped against a prop: too slow to snap it (PropConfig.MinSpeed; the big trees' collision
-- reaches well past the core PropIndex tests, so a slow car stops dead on them), and the way ahead ignores
-- props, so it would stay there. It knocks over what it stands against.
function PoliceOffroad.clearProps(cop: any)
	local now = os.clock()
	if now < (cop.propAt or 0) then
		return
	end
	cop.propAt = now + O.PropEvery
	local PS = api.propService()
	if not PS or not PS.breakAt then
		return
	end
	local cf = cop.chassis.CFrame
	propOverlap.FilterDescendantsInstances = api.rayParams.FilterDescendantsInstances
	for _, part in workspace:GetPartBoundsInBox(cf, O.PropBox, propOverlap) do
		local prop = propOf(part)
		if prop and PS:breakAt(prop, Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z) * O.PropThrow) then
			PoliceOffroad.debug.props += 1
		end
	end
end

-- What is under pos now and then: it takes `offAfter` / `onAfter` looks in a row to change (a car cutting a
-- corner of its road isn't off it). Nothing below at all: as it was.
local function sample(st: RoadState, pos: Vector3, now: number, offAfter: number, onAfter: number)
	if now < st.at then
		return
	end
	st.at = now + O.Sample
	local y, road = api.groundLevel(pos)
	if y == nil then
		return
	end
	if road then
		st.y = y
	end
	if road == st.off then
		st.count += 1
		if st.count >= (if road then onAfter else offAfter) then
			st.off = not road
			st.count = 0
		end
	else
		st.count = 0
	end
end

-- One think tick: the chased players' ground, the looks budget.
function PoliceOffroad.update()
	local now = os.clock()
	budget = O.LooksPerTick
	local chased = api.chased()
	for p in states do
		if not chased[p] or not p.Parent then
			states[p] = nil
		end
	end
	local any = false
	for player in chased do
		any = true
		local st = states[player]
		if not st then
			st = newState()
			states[player] = st
		end
		local body = api.bodyOf(player)
		if body then
			sample(st, body.Position, now, O.OffLooks, O.OnLooks)
		end
	end
	if any and now - filterAt >= O.FilterEvery then
		filterAt = now
		syncFilter()
	end
end

function PoliceOffroad.targetOff(player: Player): boolean
	local st = states[player]
	return st ~= nil and st.off
end

-- A road up on a flyover, with the other one not at its level?
local function upAbove(roadY: number, otherY: number): boolean
	return roadY > O.Flyover and math.abs(roadY - otherY) > O.Level
end

function PoliceOffroad.crossing(cop: any, player: Player): boolean
	local now = os.clock()
	local st = states[player]
	local cross = false
	if st and now >= (cop.wayOffUntil or 0) then
		local road: RoadState? = cop.road
		if not road then
			road = newState()
			cop.road = road
		end
		assert(road)
		local pos = cop.chassis.Position
		sample(road, pos, now, O.CopOffLooks, O.CopOnLooks)
		local body = api.bodyOf(player)
		local ty = if body then body.Position.Y else pos.Y
		if st.off then
			cross = road.off or not upAbove(road.y, ty)
		elseif road.off then
			cross = not upAbove(st.y, pos.Y)
		end
	end
	if not cross then
		cop.trapped, cop.wayBest, cop.wayBestAt = nil, nil, nil
	end
	return cross
end

-- The face at `hit` is a ledge a cop can hop, not a wall? -> how high. Its top: flat enough, not much higher
-- than the ground at its foot (a hill's cliff edge is higher than anything else that counts), and room to drive
-- on behind the edge (a plinth with its building on it, or the top of a thin wall, is no ledge).
local function ledgeRise(hit: any, dir: Vector3, ride: number): number?
	local most = if hit.Instance == workspace.Terrain then O.HopTerrain else O.HopPart
	local foot = workspace:Raycast(hit.Position - dir * 2 + UP * 2, Vector3.new(0, -(O.HopTerrain + 6), 0), navParams)
	if not foot then
		return nil
	end
	local p = hit.Position + dir * O.HopIn
	local top = workspace:Raycast(Vector3.new(p.X, foot.Position.Y + most + 1, p.Z), Vector3.new(0, -(most + 1.5), 0), navParams)
	if not top or top.Normal.Y < O.DriveNormalY or api.isStunt(top.Instance) then
		return nil
	end
	local rise = top.Position.Y - foot.Position.Y
	if rise < O.HopMin or rise > most then
		return nil
	end
	local from = top.Position + UP * (ride + O.BoxUp)
	local wall = workspace:Blockcast(CFrame.lookAt(from, from + dir), O.Box, dir * O.HopRoom, navParams)
	if wall and wall.Normal.Y < O.DriveNormalY then
		return nil
	end
	return rise
end

-- How far a car gets from pos along dir (flat, unit), up to reach; and a ledge to hop on the way.
local function room(pos: Vector3, dir: Vector3, reach: number, ride: number): (number, any?)
	PoliceOffroad.debug.looks += 1
	budget -= 1
	local y = pos.Y - ride
	local done = 0
	while done < reach do
		local d = math.min(done + O.GroundStep, reach)
		local res = workspace:Raycast(
			Vector3.new(pos.X + dir.X * d, y + O.LookUp, pos.Z + dir.Z * d),
			Vector3.new(0, -(O.LookUp + O.MaxDrop), 0),
			api.rayParams
		)
		if not res or res.Material == Enum.Material.Water then
			return done
		end
		-- (the top of a tree's trunk is no step: it gets run over)
		if res.Instance == workspace.Terrain or not PoliceOffroad.isProp(res.Instance) then
			if res.Position.Y - y > O.HopTerrain then
				return done
			end
			y = res.Position.Y
		end
		done = d
	end
	local from = pos + UP * O.BoxUp
	local to = Vector3.new(pos.X + dir.X * reach, y + ride + O.BoxUp, pos.Z + dir.Z * reach)
	local hit = workspace:Blockcast(CFrame.lookAt(from, to), O.Box, to - from, navParams)
	-- (the ground rising, or a ramp: driven up; a stunt piece never: cops flip on those)
	local stunt = hit ~= nil and api.isStunt(hit.Instance)
	if hit and (hit.Normal.Y < O.DriveNormalY or stunt) then
		local rise = if stunt then nil else ledgeRise(hit, dir, ride)
		if rise then
			return reach, { at = pos + dir * hit.Distance, dir = dir, rise = rise }
		end
		return hit.Distance
	end
	return reach
end

-- The player's wheels carry their car up a ledge (AChassis/Ledge; terrain by plain physics at speed), a cop's
-- box stops dead on it (a hill's 19-stud cliff from 90 studs/s), so it jumps it: up just high enough, a moment
-- before it gets there. No jets (a NORMAL / HARD cop doesn't fly): a plain jump.
local function hopLedge(cop: any, pos: Vector3, now: number)
	local L = cop.wayLedge
	if not L then
		return
	end
	local ahead = (L.at - pos):Dot(L.dir)
	if ahead < -O.HopHalfLength then
		cop.wayLedge = nil
		return
	end
	if now < (cop.hopAt or 0) or not cop.sim.grounded then
		return
	end
	local ch = cop.chassis
	local look = ch.CFrame.LookVector
	if look.X * L.dir.X + look.Z * L.dir.Z < O.HopFacing then
		return
	end
	local g = workspace.Gravity * AIR_GRAVITY
	local up = math.sqrt(2 * g * (L.rise + O.HopClear))
	local v = ch.AssemblyLinearVelocity
	local along = math.max(v:Dot(L.dir), O.HopSpeed)
	if ahead <= O.HopHalfLength + along * (up / g) * O.HopLead then
		cop.hopAt = now + O.HopEvery
		cop.wayLedge = nil
		ch.AssemblyLinearVelocity = L.dir * along + UP * up
		cop.sim.speed = math.max(cop.sim.speed, along)
		cop.sim.lastSpeed = cop.sim.speed
		PoliceOffroad.debug.hops += 1
	end
end

-- The straight line is blocked: the smallest turn that is free, on the side it went round last (else the side
-- it already leans to). Nothing free: the longest way there is.
local function findWay(cop: any, pos: Vector3, to: Vector3, reach: number, ride: number)
	local look = cop.sim.heading or cop.chassis.CFrame.LookVector
	local first = cop.waySide or (if to:Cross(look).Y >= 0 then 1 else -1)
	local sideReach = math.max(O.Reach[1], reach * O.SideReach)
	local bestDir, bestRoom, bestSide = nil, 0, first
	local function try(side: number, a: number): boolean
		if budget <= 0 then
			return false
		end
		local dir = TURNS[side * a]:VectorToWorldSpace(to)
		local r, ledge = room(pos, dir, sideReach, ride)
		if r >= sideReach - 0.5 then
			cop.wayDir, cop.wayRoom, cop.waySide, cop.wayLedge = dir, r, side, ledge
			return true
		end
		if r > bestRoom then
			bestDir, bestRoom, bestSide = dir, r, side
		end
		return false
	end
	PoliceOffroad.debug.rounds += 1
	if cop.waySide then
		for _, a in O.Angles do
			if try(first, a) then
				return
			end
		end
		for _, a in O.Angles do
			if try(-first, a) then
				return
			end
		end
	else
		for _, a in O.Angles do
			if try(first, a) or try(-first, a) then
				return
			end
		end
	end
	if bestDir then
		cop.wayDir, cop.wayRoom, cop.waySide = bestDir, bestRoom, bestSide
	end
	PoliceOffroad.debug.noWay += 1
end

-- Blocked all this time and no closer: PoliceService teleports it (Recycle.Land), else by road for a while.
local function checkTrapped(cop: any, d: number, dist: number, now: number)
	if not cop.wayBest or d < cop.wayBest - O.TrapGain then
		cop.wayBest, cop.wayBestAt = d, now
	elseif not cop.trapped and now - cop.wayBestAt > O.TrapAfter and dist > O.Near then
		local D = api.profileFor(cop.target)
		if D.Recycle and D.Recycle.Land then
			cop.trapped = true
			PoliceOffroad.debug.trapped += 1
		else
			cop.wayOffUntil = now + O.ByRoad
			cop.wayBest, cop.wayBestAt = nil, nil
			PoliceOffroad.debug.byRoad += 1
		end
	end
end

function PoliceOffroad.way(cop: any, aim: Vector3, speed: number, dist: number): (Vector3, number)
	local pos = cop.chassis.Position
	local dx, dz = aim.X - pos.X, aim.Z - pos.Z
	local d = math.sqrt(dx * dx + dz * dz)
	if d < 1 then
		return aim, speed
	end
	local now = os.clock()
	if now >= (cop.wayAt or 0) and budget > 0 then
		cop.wayAt = now + O.Every
		local to = Vector3.new(dx / d, 0, dz / d)
		local ride = cop.model:GetAttribute("RideHeight") or 2.2
		local reach = math.clamp(math.abs(cop.sim.speed) * O.ReachPerSpeed, O.Reach[1], O.Reach[2])
		local straight = math.min(reach, d)
		local r, ledge = room(pos, to, straight, ride)
		if r >= straight - 0.5 then
			cop.wayDir, cop.waySide, cop.wayRoom, cop.wayLedge = nil, nil, nil, ledge
			cop.wayBest, cop.wayBestAt, cop.trapped = nil, nil, nil
		else
			cop.wayLedge = nil
			findWay(cop, pos, to, reach, ride)
			checkTrapped(cop, d, dist, now)
		end
	end
	hopLedge(cop, pos, now)
	local dir = cop.wayDir
	if not dir then
		return aim, speed
	end
	-- only as fast as it can stop in the room there is; beside a target it can't get to, no hurry
	local s = math.min(speed, O.MinSpeed + math.sqrt(2 * O.Brake * (cop.wayRoom or 0)))
	if dist < O.Near then
		s = math.min(s, O.NearSpeed)
	end
	return pos + dir * O.AimAhead, s
end

function PoliceOffroad.drive(cop: any, aim: Vector3, speed: number, dist: number)
	cop.aim, cop.aimSpeed = PoliceOffroad.way(cop, aim, speed, dist)
	cop.useRoute = false
	-- (a road route from before is stale by the time it is back on a road)
	cop.routeTarget = nil
	cop.sim.route = nil
end

function PoliceOffroad.init(a: any)
	api = a
	syncFilter()
end

return PoliceOffroad
