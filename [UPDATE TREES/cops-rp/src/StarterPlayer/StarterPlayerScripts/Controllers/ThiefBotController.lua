--!strict
--[[
	ThiefBotController (COPS RP, local copy `[UPDATE TREES\COPS RP.rbxl` only, 2026-11-06; never in the live game): a practice thief that
	drives itself, in Studio only. User, 2026-11-06: "let me also see what its like taking a person down as a cop it might be too hard".
	They test alone, so in a Studio local test with 2 players (Test > Clients and Servers), with Workspace attribute TestThiefBot = true, the
	server makes every player but the first a bot thief: LocalPlayer attribute ThiefBot = true, Role "Thief", the tutorial done, seated in
	their car, kept in PLAYER CHASE (again after a catch). This module drives that player's car; the human cop in the other window chases it.
	  Guard: nothing runs unless RunService:IsStudio() and LocalPlayer.ThiefBot == true (watched: it may come after Start). Outside Studio
	  Start returns at once, and nothing else is required or connected.
	  Into the world: the cop / thief pick up (RolePickOpen) -> RolePick.pick("Thief"); the menu or a garage (ClientMode Menu / Garage, with
	  MenuReady) -> MenuController.play(true) (instant: no premiere, no pick; a drive-in garage is left). Each in a pcall, at most every
	  ENTER_EVERY s.
	  Drives only while ClientMode == "Driving", DriveController.sim() has a chassis that isn't anchored (an arrest, a teleport) or Frozen,
	  and there's no Cuffed / Arrest attribute: through DriveController.debugInput (the Studio-only input hook), which goes back to nil
	  whenever it isn't driving and when ThiefBot clears. Never FLY; pitch 0 (no nose tilt in the air).
	  Where to: away from the pursuers, along the roads (Shared/RoadNetwork). Pursuers: player cops (cars with CopCar in workspace.Cars, cops
	  on foot), else the AI police this client can meet (Police, Shared/CopView); the nearest within PURSUER_RANGE counts. A target = a road
	  node TARGET_MIN .. TARGET_MAX studs away that it can get to by road without a long way round (the junctions' own turn rules; none
	  in a dead-end branch), scored away from that pursuer, ahead of the car, not near the last RECENT targets, plus luck (no pursuer
	  near: it roams); the ROUTE_TRIES best get a route each and the one that runs least at the pursuer (and isn't a long detour, a U-turn
	  or a bend too near to brake for) wins. Routes: RoadNetwork.route(car, target, heading, keepLane), the patrolling police's: on toward
	  the road node ahead (no U-turn), only the turns junctions allow, in the lane right of the middle (route()'s last step, from the lane
	  onto the target's node, isn't driven); off the road it drives to the nearest road point first.
	  Looked at every PLAN_EVERY s and kept while still a good escape, so it doesn't change its mind at every junction: a new target once the
	  route is used up (at speed while there's still room to brake for the next route's first bend: the new route starts where the car
	  could have braked to NEXT_BEND, at most COMMIT_BACK studs before the old one's end), when the pursuer is nearer the target than the
	  car is or the route ahead runs at it; a new route to the same target when the car is OFF_ROUTE off it.
	  Control: pure pursuit, lookahead clamp(speed x LOOK_TIME, LOOK_MIN, LOOK_MAX); steer = the curvature to that point over the car's own
	  largest at its speed (AChassis/Drive: the lock shrinks with speed, SteerDecay / MinSteer), + = right. Full gas but for bends: the
	  route's turn over WINDOW studs round each bend ahead gives a corner speed sqrt(CORNER_ACCEL x radius), braked for at BRAKE_ACCEL; a
	  car pointing well off its route (after a reset) is held to the speed of the turn it needs. BOOST on straights of BOOST_STRAIGHT+ studs
	  while under BOOST_SHARE x the car's TopSpeed.
	  Traffic: every DODGE_EVERY s the traffic (TrafficController's plan, Shared/Traffic) and the other cars on its route ahead: a freer lane
	  of its own side (a highway's 3, a boulevard's 2; one lane over at a time, never into one with a car alongside or just ahead), or on
	  a 2-lane street the oncoming lane to overtake while it's clear OVERTAKE_TTC s; nowhere to go: it slows behind (a cop on its tail
	  never slows it), and held at a stop HOLD_MAX s it tries to get round. Back in its route's lane before a bend. Hitting traffic now
	  and then is fine: the game softens hits.
	  Stuck (under STUCK_SPEED for STUCK_TIME with gas): REVERSE_TIME back with the opposite steer, then on. STUCK_CYCLES of those within
	  STUCK_WINDOW s, or upside down (UpVector.Y < FLIP_UP) FLIP_TIME s: DriveController.action("Reset") (VehicleService:resetCar: upright
	  on the ground below), then a new plan. Stuck again within RESET_AGAIN s of a reset: TELEPORT TO ROAD (remote ToRoad, VehicleService:
	  toRoad, the button a stuck player gets; refused while a cop's arrest bar is on it).
	API: ThiefBotController.state() -> { on, phase, speed, target, pursuer, stuck, resets, ... } (tests). ThiefBotController.debug = the pure
	functions (route picking, steering, bend speeds, lanes) for edit-mode checks.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ThiefBotController = {}

-- Numbers (studs, seconds, studs/s; distances are flat, X / Z) ----------------------------------------------------------------------------
local ENTER_EVERY = 3 -- MenuController.play / RolePick.pick at most this often
local PLAN_EVERY = 1.5 -- the target looked at again
local QUICK_EVERY = 0.4 -- a used-up / lost route planned again at most this often
local TARGET_MIN, TARGET_MAX = 300, 900 -- a new target's distance from the car
local ROUTE_TRIES, ROUTE_TRIES_MAX = 4, 8 -- the best scores each get a route; up to the max while the best so far is a detour
local ALIGNED = 0.7 -- (cos) the car this well lined up with its road: routes only on ahead
local PURSUER_RANGE = 600 -- a pursuer further than this doesn't count: it roams
local REACHED = 70 -- this little route left: used up (at speed more: room to brake for the next route's first bend, at NEXT_BEND)
local NEXT_BEND = 30
local OFF_ROUTE, OFF_ROUTE_TIME = 40, 1 -- this far off the route this long: a new route
local OFF_ROAD = 6 -- this far past a road's edge: to its nearest point first
local END_STEP = 14 -- (a route's last step, from its lane onto the target's node, at most this long: dropped)
local COMMIT_BACK = 15 -- a new route planned from at most this near the old one's end (on the end node, the road under it is unclear)
local RECENT, RECENT_RADIUS = 4, 260 -- the last targets, not picked again this near
local DETOUR_FREE, DETOUR = 1.3, 2.6 -- a route up to DETOUR_FREE x the straight line costs nothing, W_DETOUR at DETOUR x, more past it
-- (no U-turns and right in / right out at highways: a target across a highway can take a 10x loop; that one is out)
local ROAD_REACH, ROAD_MAX = 3000, 4 -- targets come from what it can reach by road within ROAD_REACH studs, at most ROAD_MAX x the straight line
local DANGER_RADIUS, DANGER_ALONG = 90, 320 -- the route ahead coming this near the pursuer (nearer than the car is) runs at it
local DANGER_DROP = 0.3 -- ... this much (0..1) drops the target
local DANGER_STUDS = 600 -- (picking a way along the road: a route right through the pursuer counts this much longer)
local W_AWAY, W_CLEAR, W_AHEAD, W_LUCK, W_RECENT, W_DETOUR, W_DANGER = 2.2, 1.4, 0.9, 1.3, 2.5, 1.2, 3 -- target score weights
local W_HARD, HARD_SPAN = 2.5, 30 -- a route with a bend too near to brake for at the planned rate: W_HARD per HARD_SPAN studs/s too fast
local W_UTURN, UTURN_COS = 3, -0.7 -- a route that turns right round (two legs turned more than about 135 degrees apart)
local COUNT_TURN = math.rad(30) -- (state(): a route's turns are its corners sharper than this)
-- steering (pure pursuit)
local LOOK_TIME, LOOK_MIN, LOOK_MAX = 0.6, 14, 50
local STEER_GAIN = 1.25 -- x the curvature asked over the car's largest (a little more: understeer, the steering's own lag)
local WHEELBASE = 9.8 -- axle to axle (the Roadster's z -4.8 / +5.0); measured from the car's wheels when it can be
local LOCK = 32.4 -- degrees at the front wheels at a standstill (outer 30.9 / inner 34.0); the car's Tune when it can be
-- speed
local WINDOW = 40 -- a bend's turn is measured over this many studs round it
local CORNER_ACCEL = 85 -- sideways grip used in a bend (the car holds about 120 on the flat at full lock)
local CORNER_MIN = 24
local BRAKE_ACCEL = 55 -- planned braking (the car brakes about 70 from top speed)
local BRAKE_BAND = 4 -- this far over the allowed speed: brake (less: coast) ...
local BRAKE_MIN, BRAKE_SPAN = 0.4, 15 -- ... at BRAKE_MIN of the pedal, all of it BRAKE_SPAN studs/s further over
local CREEP_BRAKE = 5 -- (to stop: braked down to this; slower it coasts: AChassis/Drive takes the brake under 5 studs/s for reverse)
local MISALIGNED = math.rad(20) -- pointing further than this off the route: held to that turn's speed
local BOOST_SHARE = 0.9 -- BOOST only below this share of the car's TopSpeed ...
local BOOST_STRAIGHT = 150 -- ... with this much straight road ahead (+ half a second of travel)
local STRAIGHT_TURN = math.rad(12) -- a bend sharper than this ends a straight
-- traffic and the other cars
local DODGE_EVERY = 0.2
local DODGE_AHEAD = 200 -- obstacles this far ahead on the route count (a car coming the other way closes at both speeds)
local DODGE_MIN_SPEED = 18 -- slower than this it keeps its lane ...
local BLOCKED_GAP, BLOCKED_SPEED = 40, 10 -- ... unless something this near ahead in it goes slower than this (a parked car, a jam)
local DODGE_TURN = math.rad(25) -- back in the route's lane before a bend sharper than this (30 studs + half a second of travel)
local DODGE_RATE = 24 -- sideways studs/s of the aim point moving to another lane
local LANE_CARRY = 30 -- (a new route: the car's side offset from it kept up to this far)
local LANE_HIT = 8 -- an obstacle this near a lane's middle is in it (both half widths + a little)
local CAR_HALF = 8.5 -- this car's half length
local HORIZON = 3 -- s of clear lane that count
local OVERTAKE_TTC = 2.5 -- the oncoming lane only while it's clear this long (and no bend for OVERTAKE_ROOM studs) ...
local OVERTAKE_ROOM = 120
local ONCOMING_AHEAD = 480 -- ... a car coming the other way counting this far ahead (it closes at both speeds) ...
local OVERTAKE_ABORT = 1.5 -- ... and in it with one coming at it this soon: back to its own lane if it can
local LANE_COST, ONCOMING_COST, STAY_BONUS = 0.25, 0.7, 0.4 -- (s of the horizon: a lane further over, the oncoming one, the one it's in)
local FOLLOW_GAP = 8 -- something ahead in its lane and nowhere to go: slows to stop this far behind it (braking at BRAKE_ACCEL) ...
local FOLLOW_PULL = 6 -- ... and nearer than that, this much slower than it per stud too near
local LANE_IN_GAP, LANE_MOVE = 8, 0.8 -- (moving over: not into a lane with something alongside or less than this ahead of its nose (+ how
-- much it closes in LANE_MOVE s, a lane change) ...
local BEHIND_LOOK, BEHIND_TIME = 60, 3 -- ... or coming up from behind faster, this far back, alongside within this many s)
local HOLD_BELOW, HOLD_MAX, PUSH_TIME = 3, 3, 2.5 -- held at a stop (allowed under HOLD_BELOW) HOLD_MAX s: ignores it PUSH_TIME s
-- stuck / upside down
local STUCK_SPEED, STUCK_TIME = 4, 1.5
local REVERSE_TIME = 1.2
local STUCK_CYCLES, STUCK_WINDOW = 3, 15
local FLIP_UP, FLIP_TIME = 0.3, 2
local RESET_GAP = 3 -- resets at least this far apart (remote ResetCar's rate is 0.5 a second)
local RESET_AGAIN = 20 -- stuck again this soon after a reset: TELEPORT TO ROAD
local ROAD_GAP = 9 -- (ToRoad's own cooldown is 8 s)
local JUMPED = 60 -- the car moved this far in a frame (+ two frames of its own travel: a respawn): plan again

-- How little route left counts as used up at this speed (the next route is planned with room to brake for its first bend).
local function reachedFor(speed: number): number
	return math.max(REACHED, (speed * speed - NEXT_BEND * NEXT_BEND) / (2 * BRAKE_ACCEL) + WINDOW)
end

local Y = Vector3.yAxis
local player = Players.LocalPlayer

type Path = {
	pts: { Vector3 }, -- the route: the car's spot, then the road points
	cum: { number }, -- flat length from the start at each point
	dirs: { Vector3 }, -- flat unit direction of segment i (pts[i] -> pts[i + 1])
	roads: { any }, -- the road edge each segment runs along (RoadNetwork's edge, false if none)
	total: number,
	target: Vector3,
	turns: number,
}
type LaneOpt = { rel: number, oncoming: boolean } -- studs right of the route's lane
type Obstacle = { pos: Vector3, vel: Vector3, half: number }
type Candidate = { p: Vector3, score: number }
type TargetNode = { name: string, at: Vector3 }

-- Modules, only found once the bot runs (the live game requires none of them from here) -----------------------------------------------------
local cache: { [string]: any } = {}
local function load(key: string, find: () -> Instance?): any
	local hit = cache[key]
	if hit ~= nil then
		return if hit == false then nil else hit
	end
	local inst = find()
	if not inst then
		return nil -- (not there yet: looked for again next time)
	end
	local ok, m = pcall(require, inst :: any)
	cache[key] = if ok and type(m) == "table" then m else false
	if not ok then
		warn("[ThiefBotController]", key, m)
	end
	return if ok and type(m) == "table" then m else nil
end
local function shared(name: string): () -> Instance?
	return function()
		local s = ReplicatedStorage:FindFirstChild("Shared")
		return s and s:FindFirstChild(name)
	end
end
local function sibling(folder: string?, name: string): () -> Instance?
	return function()
		local base: Instance? = if script then script.Parent else nil
		if folder then
			local up = base and base.Parent
			base = up and up:FindFirstChild(folder)
		end
		return base and base:FindFirstChild(name)
	end
end
local function roadNet(): any
	return load("RoadNetwork", shared("RoadNetwork"))
end

-- Geometry -----------------------------------------------------------------------------------------------------------------------------------
local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end
local function flatUnit(v: Vector3, fallback: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	local m = f.Magnitude
	return if m > 1e-6 then f / m else fallback
end

-- the segment holding arc length s (walked from a hint)
local function segAt(p: Path, s: number, hint: number): number
	local last = #p.pts - 1
	local i = math.clamp(hint, 1, last)
	local cum = p.cum
	while i > 1 and cum[i] > s do
		i -= 1
	end
	while i < last and cum[i + 1] < s do
		i += 1
	end
	return i
end

-- the point at arc length s (past the end: on along the last segment) and its segment
local function pointAt(p: Path, s: number, hint: number): (Vector3, number)
	local i = segAt(p, s, hint)
	local t = s - p.cum[i]
	if i < #p.pts - 1 then
		t = math.min(t, p.cum[i + 1] - p.cum[i])
	end
	return p.pts[i] + p.dirs[i] * math.max(t, 0), i
end

-- the closest point to pos on segments from .. from + span: arc length, signed side distance (+ = right of the route), segment, distance
local function project(p: Path, pos: Vector3, from: number, span: number): (number, number, number, number)
	local last = #p.pts - 1
	local first = math.clamp(from, 1, last)
	local bestD, bestS, bestLat, bestI = math.huge, p.cum[first], 0, first
	for i = first, math.min(last, first + span) do
		local dir = p.dirs[i]
		local rel = flat(pos - p.pts[i])
		local t = math.clamp(rel:Dot(dir), 0, p.cum[i + 1] - p.cum[i])
		local q = rel - dir * t
		local d = q.Magnitude
		if d < bestD then
			bestD, bestS, bestLat, bestI = d, p.cum[i] + t, q:Dot(dir:Cross(Y)), i
		end
	end
	return bestS, bestLat, bestI, bestD
end

local function makePath(raw: { Vector3 }, target: Vector3): Path?
	local pts: { Vector3 } = {}
	for _, q in raw do
		local last = pts[#pts]
		if last == nil or flat(q - last).Magnitude > 0.5 then
			table.insert(pts, q)
		end
	end
	if #pts < 2 then
		return nil
	end
	local cum: { number }, dirs: { Vector3 } = { 0 }, {}
	local turns = 0
	local cosTurn = math.cos(COUNT_TURN)
	for i = 1, #pts - 1 do
		local d = flat(pts[i + 1] - pts[i])
		local len = d.Magnitude
		cum[i + 1] = cum[i] + len
		dirs[i] = d / len
		if i > 1 and dirs[i - 1]:Dot(dirs[i]) < cosTurn then
			turns += 1
		end
	end
	return { pts = pts, cum = cum, dirs = dirs, roads = {}, total = cum[#pts], target = target, turns = turns }
end

-- The road under each segment (its middle): lanes and width for the lane choice. Once per new route.
local function fillRoads(p: Path)
	local RN = roadNet()
	for i = 1, #p.pts - 1 do
		local e: any = false
		if RN then
			local ok, _, _, _, edge = pcall(RN.nearestOnRoad, (p.pts[i] + p.pts[i + 1]) * 0.5)
			if ok and type(edge) == "table" then
				e = edge
			end
		end
		p.roads[i] = e
	end
end

-- A route from the car to a target along the roads (the patrolling police's: no U-turn, legal turns, the lane right of the middle);
-- nil when there's none. On a road it starts beside the car, on the route's lane (so it runs along the road, and a car in another lane
-- stays in it: setPath carries its lane over). Off the road (a parking lot, a verge) it starts at the car and goes to the nearest road
-- point first, and the road route starts there (route() drops a first node "behind" its start, which from a lot cut through the houses).
-- Off the road or not lined up with it (a parking stall, after a reset) "the node ahead" means little, so both ways along that road are
-- tried and the shorter route wins (one running at the threat counts longer); lined up, only on ahead (no U-turn at speed). forward:
-- only on ahead whatever the heading (a route planned from further along the one it's on, where it will be moving along it).
local dangerOf: (Path, number, number, Vector3, Vector3) -> number
local bendAllow: (Path, number, number, number) -> (number, number, number)
local function routeTo(pos: Vector3, look: Vector3, target: Vector3, threat: Vector3?, forward: boolean?): Path?
	local RN = roadNet()
	if not RN then
		return nil
	end
	local headings = { look }
	local q: Vector3? = nil
	local along = look
	local lane = 0
	local off = false
	local okQ, qq, a, b, e = pcall(RN.nearestOnRoad, pos)
	if okQ and typeof(qq) == "Vector3" and type(e) == "table" then
		q = qq
		local width = tonumber(e.width) or 36
		local na, nb = RN.Nodes[a], RN.Nodes[b]
		along = if typeof(na) == "Vector3" and typeof(nb) == "Vector3" then flatUnit(nb - na, look) else look
		off = flat(pos - qq).Magnitude > width * 0.5 + OFF_ROAD
		if not forward and (off or math.abs(along:Dot(look)) < ALIGNED) then
			headings = { along, -along }
		end
		lane = width / math.max(1, tonumber(e.lanes) or 2) * 0.5
	end
	local best: Path? = nil
	local bestCost = math.huge
	for _, h in headings do
		local start = if off and q then q else pos
		local ok, pts = pcall(RN.route, start, target, h, true)
		if ok and type(pts) == "table" and #pts >= 2 then -- (route() gives just the target when no road path exists)
			-- route() drops a first node it takes for "behind" the start (the next one about as far as the segment), which a start just
			-- before a corner trips: that route cuts the corner through the block. The corner put back (as route() makes it: the node
			-- moved right by the lane, across the turn's bisector).
			local na, nb = RN.Nodes[a], RN.Nodes[b]
			local first = pts[1]
			if q and typeof(na) == "Vector3" and typeof(nb) == "Vector3" and typeof(first) == "Vector3" then
				local ahead = if (nb - na):Dot(h) >= 0 then nb else na -- (the node route() starts at)
				local toAhead = flat(ahead - start)
				if toAhead:Dot(h) > 2 and flat(first - ahead).Magnitude > lane + 6 and flat(first - start).Magnitude > toAhead.Magnitude + 5 then
					local din = flatUnit(toAhead, h)
					local bis = din + flatUnit(first - ahead, din)
					local side = if bis.Magnitude > 0.1 then bis.Unit:Cross(Y) else din:Cross(Y)
					table.insert(pts, 1, ahead + side * lane)
				end
			end
			local list: { Vector3 } = {}
			if off or not q then
				table.insert(list, pos)
			end
			if q then
				local dir = if along:Dot(h) >= 0 then along else -along
				table.insert(list, q + dir:Cross(Y) * lane)
			end
			for _, pt in pts do
				if typeof(pt) == "Vector3" then
					table.insert(list, pt)
				end
			end
			-- route() ends on the target's node itself, a lane's step sideways from the lane point before it: not driven (it reads as a
			-- bend at the route's end, and a heading taken on it points across the road)
			local n = #list
			if n >= 3 and flat(list[n] - target).Magnitude < 0.5 and flat(list[n - 1] - target).Magnitude < END_STEP then
				table.remove(list)
			end
			local route = makePath(list, target)
			if route then
				local cost = route.total + (if threat and #headings > 1 then DANGER_STUDS * dangerOf(route, 0, 1, pos, threat) else 0)
				if cost < bestCost then
					best, bestCost = route, cost
				end
			end
		end
	end
	return best
end

-- How much the route ahead (from arc length s0) runs at the threat: 0 = not at all .. 1 = through it. Only points nearer to it than
-- the car is now count (fleeing a cop right behind, the road ahead is all "near" it).
function dangerOf(p: Path, s0: number, seg: number, pos: Vector3, threat: Vector3): number
	local dCar = flat(pos - threat).Magnitude
	local worst = 0
	local i = seg
	local s = s0 + 30
	local stop = math.min(p.total, s0 + DANGER_ALONG)
	while s <= stop do
		local q
		q, i = pointAt(p, s, i)
		local d = flat(q - threat).Magnitude
		if d < DANGER_RADIUS and d < dCar - 15 then
			worst = math.max(worst, 1 - d / DANGER_RADIUS)
		end
		s += 25
	end
	return worst
end

-- Road nodes a target may be: any node an AI-traffic road reaches, but none in a dead-end branch (a cul-de-sac and the roads that only
-- lead to it: in there the only way on is a U-turn, which a car can't make on one road's width). Built once.
local nodeCache: { TargetNode }? = nil
local function targetNodes(RN: any): { TargetNode }
	if nodeCache then
		return nodeCache
	end
	local degree: { [string]: number } = {}
	for name in RN.Nodes do
		degree[name] = #RN.neighbours(name)
	end
	local dead: { [string]: boolean } = {}
	local changed = true
	while changed do -- (peel the dead ends off until none is left)
		changed = false
		for name, d in degree do
			if not dead[name] and d <= 1 then
				dead[name] = true
				changed = true
				for _, link in RN.neighbours(name) do
					if not dead[link.node] and degree[link.node] then
						degree[link.node] -= 1
					end
				end
			end
		end
	end
	local list: { TargetNode } = {}
	for name, at in RN.Nodes do
		if not dead[name] then
			for _, link in RN.neighbours(name) do
				if link.edge and link.edge.traffic ~= false then
					table.insert(list, { name = name, at = at })
					break
				end
			end
		end
	end
	nodeCache = list
	return list
end

-- The turns a car may take at a node: RoadNetwork's own rule (its turnOk, which route() follows): at a highway junction right in /
-- right out only, a U-turn only where a highway's traffic ends; elsewhere anything but a U-turn (unless it's a dead end).
local junctionRule: { [string]: any } = {}
local function turnOk(RN: any, prev: string, node: string, nxt: string, eIn: any, eOut: any): boolean
	local rule = junctionRule[node]
	if rule == nil then
		rule = RN.highwayJunction(node) or false
		junctionRule[node] = rule
	end
	if not rule then
		return nxt ~= prev or #RN.neighbours(node) <= 1
	end
	local ah, bh = eIn.kind == "highway", eOut.kind == "highway"
	if nxt == prev then
		return rule == "terminus" and ah
	elseif rule == "terminus" then
		return true
	end
	local dIn = flatUnit(RN.Nodes[node] - RN.Nodes[prev], Vector3.zAxis)
	local dOut = flatUnit(RN.Nodes[nxt] - RN.Nodes[node], Vector3.zAxis)
	local ang = math.atan2(dIn:Cross(dOut).Y, dIn:Dot(dOut)) -- (< 0: a right turn)
	local straight, right = math.abs(ang) < 0.6, ang < -0.6
	if ah and bh then
		return straight or right or rule == "bend"
	elseif ah then
		return right or (rule == "bend" and straight)
	elseif bh then
		return right
	end
	return false
end

-- How far by road every node is (up to ROAD_REACH studs of road) from a start node it's heading for (from = the node behind), taking
-- only the turns the junctions allow (as route()), into `into`. Dijkstra over (came from, node) with a small binary heap.
local function roadReach(RN: any, start: string, from: string, startDist: number, into: { [string]: number })
	local eStart = RN.edgeBetween(from, start)
	local best: { [string]: number } = { [from .. "|" .. start] = startDist }
	local done: { [string]: boolean } = {}
	local heap: { { any } } = { { startDist, start, from, eStart } }
	while #heap > 0 do
		local top = heap[1]
		local last = table.remove(heap) :: { any }
		local count = #heap
		if count > 0 then
			heap[1] = last
			local i = 1
			while true do
				local l, r, m = i * 2, i * 2 + 1, i
				if l <= count and heap[l][1] < heap[m][1] then
					m = l
				end
				if r <= count and heap[r][1] < heap[m][1] then
					m = r
				end
				if m == i then
					break
				end
				heap[i], heap[m] = heap[m], heap[i]
				i = m
			end
		end
		local d: number, n: string, p: string, eIn: any = top[1], top[2], top[3], top[4]
		local key = p .. "|" .. n
		if not done[key] then
			done[key] = true
			if d < (into[n] or math.huge) then
				into[n] = d
			end
			for _, link in RN.neighbours(n) do
				local nb = link.node
				local nextKey = n .. "|" .. nb
				if not done[nextKey] and (eIn == nil or turnOk(RN, p, n, nb, eIn, link.edge)) then
					local nd = d + (tonumber(link.length) or 0)
					if nd <= ROAD_REACH and nd < (best[nextKey] or math.huge) then
						best[nextKey] = nd
						table.insert(heap, { nd, nb, n, link.edge })
						local i = #heap
						while i > 1 do
							local up = i // 2
							if heap[up][1] <= heap[i][1] then
								break
							end
							heap[up], heap[i] = heap[i], heap[up]
							i = up
						end
					end
				end
			end
		end
	end
end

-- A route that turns right round somewhere (a U-turn at a dead end or a highway's end: a car can't make it on one road's width), the
-- way in against the way out over WINDOW studs round each corner (a hairpin is often two corners and a lane's jog).
local function hasUTurn(p: Path): boolean
	local half = WINDOW * 0.5
	local ia = 1
	for k = 2, #p.pts - 1 do
		local at = p.cum[k]
		ia = segAt(p, at - half, ia)
		if p.dirs[ia]:Dot(p.dirs[segAt(p, at + half, k)]) < UTURN_COS then
			return true
		end
	end
	return false
end

local function scoreTarget(at: Vector3, pos: Vector3, look: Vector3, threat: Vector3?, recent: { Vector3 }, luck: number): number
	local d = flat(at - pos)
	local dist = math.max(d.Magnitude, 1)
	local dir = d / dist
	local s = luck * W_LUCK + dir:Dot(look) * W_AHEAD
	if threat then
		s += dir:Dot(flatUnit(pos - threat, look)) * W_AWAY
		s += math.clamp((flat(at - threat).Magnitude - dist) / TARGET_MAX, -1, 1) * W_CLEAR -- further from the cop than from me
	end
	for _, r in recent do
		if flat(at - r).Magnitude < RECENT_RADIUS then
			s -= W_RECENT
		end
	end
	return s
end

-- A new target and its route: every road node in range scored (luck included); the best few routed; the route that runs least at the
-- threat (and isn't a long detour, or a bend it can't brake for at this speed) wins. Returns the route (nil: none) and how many
-- candidates there were.
local function pickTarget(pos: Vector3, look: Vector3, threat: Vector3?, recent: { Vector3 }, rand: Random, fwd: number, forward: boolean?): (Path?, number)
	local RN = roadNet()
	if not RN then
		return nil, 0
	end
	local list = targetNodes(RN)
	-- how far each node is by road: the way it's heading (both ways off the road or not lined up with it, as routeTo)
	local reach: { [string]: number }? = nil
	local okQ, q, a, b, e = pcall(RN.nearestOnRoad, pos)
	if okQ and typeof(q) == "Vector3" and type(e) == "table" then
		local na, nb = RN.Nodes[a], RN.Nodes[b]
		if typeof(na) == "Vector3" and typeof(nb) == "Vector3" then
			local r: { [string]: number } = {}
			local dot = flatUnit(nb - na, look):Dot(look)
			local both = not forward and (flat(pos - q).Magnitude > (tonumber(e.width) or 36) * 0.5 + OFF_ROAD or math.abs(dot) < ALIGNED)
			if both or dot >= 0 then
				roadReach(RN, b, a, flat(nb - pos).Magnitude, r)
			end
			if both or dot < 0 then
				roadReach(RN, a, b, flat(na - pos).Magnitude, r)
			end
			reach = r
		end
	end
	local cands: { Candidate } = {}
	local lo, hi = TARGET_MIN, TARGET_MAX
	for pass = 1, 3 do
		for _, nd in list do
			local dist = flat(nd.at - pos).Magnitude
			if dist >= lo and dist <= hi then
				local road = if reach then reach[nd.name] else nil
				if pass == 3 or not reach or (road and road <= dist * ROAD_MAX) then
					local s = scoreTarget(nd.at, pos, look, threat, recent, rand:NextNumber())
					if road then
						s -= W_DETOUR * math.max(0, road / dist - DETOUR_FREE) / (DETOUR - DETOUR_FREE)
					end
					table.insert(cands, { p = nd.at, score = s })
				end
			end
		end
		if #cands > 0 then
			break
		end
		if pass == 1 then
			lo, hi = lo * 0.5, hi * 1.8 -- (a far corner of the map: anything further out; then anything at all)
		end
	end
	table.sort(cands, function(a: Candidate, b: Candidate): boolean
		return a.score > b.score
	end)
	local best: Path? = nil
	local bestScore, bestRatio, bestUTurn = -math.huge, math.huge, false
	for i = 1, math.min(ROUTE_TRIES_MAX, #cands) do
		if i > ROUTE_TRIES and bestRatio <= DETOUR and not bestUTurn then
			break -- (more tries only while the best so far is a detour or a U-turn)
		end
		local c = cands[i]
		local route = routeTo(pos, look, c.p, threat, forward)
		if route then
			local ratio = route.total / math.max(1, flat(c.p - pos).Magnitude)
			local s = c.score - W_DETOUR * math.max(0, ratio - DETOUR_FREE) / (DETOUR - DETOUR_FREE)
			local allow = bendAllow(route, 0, 1, fwd)
			if allow < fwd then
				s -= W_HARD * math.min(1, (fwd - allow) / HARD_SPAN)
			end
			local uTurn = hasUTurn(route)
			if uTurn then
				s -= W_UTURN
			end
			if threat then
				s -= W_DANGER * dangerOf(route, 0, 1, pos, threat)
			end
			if s > bestScore then
				best, bestScore, bestRatio, bestUTurn = route, s, ratio, uTurn
			end
		end
	end
	return best, #cands
end

-- The speed allowed now so every bend ahead (from arc length s0) is made: each bend's turn over WINDOW studs round it gives its radius;
-- with the distance to the first bend sharper than STRAIGHT_TURN (a straight) and DODGE_TURN.
function bendAllow(p: Path, s0: number, seg: number, fwd: number): (number, number, number)
	local reach = math.clamp(math.max(fwd * fwd / (2 * BRAKE_ACCEL) + WINDOW * 2, BOOST_STRAIGHT + fwd * 0.5 + WINDOW), 80, 320)
	local allow, straight, bend = math.huge, math.huge, math.huge
	local cosStraight, cosBend = math.cos(STRAIGHT_TURN), math.cos(DODGE_TURN)
	local cum, dirs = p.cum, p.dirs
	local half = WINDOW * 0.5
	local ia = seg
	for k = math.max(2, seg), #p.pts - 1 do
		local at = cum[k]
		if at > s0 + reach then
			break
		end
		if at + half >= s0 then
			ia = segAt(p, at - half, ia)
			local ib = segAt(p, at + half, k)
			local c = math.clamp(dirs[ia]:Dot(dirs[ib]), -1, 1)
			local dist = math.max(0, at - half - s0)
			if c < cosStraight and straight == math.huge then
				straight = dist
			end
			if c < cosBend and bend == math.huge then
				bend = dist
			end
			local ang = math.acos(c)
			if ang > 0.03 then
				local vc = math.max(CORNER_MIN, math.sqrt(CORNER_ACCEL * WINDOW / ang))
				allow = math.min(allow, math.sqrt(vc * vc + 2 * BRAKE_ACCEL * dist))
			end
		end
	end
	return allow, straight, bend
end

-- Pure pursuit: the steer (-1..1, + = right) for an aim point at angle alpha (+ = to the right of the nose) and distance dist, from the car's
-- own largest curvature at this speed (AChassis/Drive: lock x (1 - min(speed / SteerDecay, 1 - MinSteer / 100))).
local function steerFor(alpha: number, dist: number, speed: number, wheelbase: number, lock: number, decay: number, minSteer: number): number
	if math.abs(alpha) >= math.pi * 0.5 then
		return if alpha > 0 then 1 else -1 -- behind it: full lock toward it
	end
	local kappa = 2 * math.sin(alpha) / math.max(dist, 1)
	local k = 1 - math.min(speed / math.max(decay, 1), 1 - minSteer / 100)
	local kmax = math.tan(math.rad(math.clamp(lock * k, 1, 60))) / math.max(wheelbase, 1)
	return math.clamp(STEER_GAIN * kappa / kmax, -1, 1)
end

-- The lanes it may take on a road, as studs right of the route's lane (that's the road's first lane right of the middle): every lane of
-- its own side, and on a 2-lane road the oncoming one (to overtake). With the lane width.
local function laneOptions(e: any): ({ LaneOpt }, number)
	local lanes = math.max(1, math.floor(tonumber(e and e.lanes) or 2))
	local w = (tonumber(e and e.width) or 36) / lanes
	local opts: { LaneOpt } = {}
	for i = 1, math.max(1, lanes // 2) do
		table.insert(opts, { rel = (i - 1) * w, oncoming = false })
	end
	if lanes == 2 then
		table.insert(opts, { rel = -w, oncoming = true })
	end
	return opts, w
end

local function laneIndex(opts: { LaneOpt }, rel: number): number
	local best, bestD = 1, math.huge
	for k, o in opts do
		local d = math.abs(o.rel - rel)
		if d < bestD then
			best, bestD = k, d
		end
	end
	return best
end

-- The speed that stops FOLLOW_GAP behind something gap studs ahead going vAlong (nearer: slower than it, so it drops back).
local function followSpeed(gap: number, vAlong: number): number
	local v = math.max(0, vAlong)
	if gap < FOLLOW_GAP then
		return math.max(0, v - FOLLOW_PULL * (FOLLOW_GAP - gap))
	end
	return math.sqrt(v * v + 2 * BRAKE_ACCEL * (gap - FOLLOW_GAP))
end

-- Per lane option: the time until this car reaches the first obstacle ahead in it at `speed` (the speed it wants; HORIZON = clear); the
-- gap to and speed along the route of the one it has to slow most for (followSpeed: a car just ahead at its own speed is never
-- "reached" but is still followed); and whether something is alongside in it (beside, just behind or just ahead, or coming up from
-- behind faster than `fwd`, its real speed: no moving over into it).
-- Only what's ahead slows the car, so a cop on its tail never does. (Cross traffic at junctions isn't yielded to: tried, it stopped in
-- junctions and got hit more, as AI traffic doesn't see players.)
local function laneTimes(p: Path, s0: number, seg: number, speed: number, fwd: number, obstacles: { Obstacle }, opts: { LaneOpt }): ({ number }, { number }, { number }, { boolean })
	local ttc: { number }, gap: { number }, vAl: { number }, side: { boolean } = {}, {}, {}, {}
	local slowest: { number } = {}
	for k = 1, #opts do
		ttc[k], gap[k], vAl[k], side[k], slowest[k] = HORIZON, math.huge, 0, false, math.huge
	end
	for _, ob in obstacles do
		local sO, latO, iO, dO = project(p, ob.pos, seg, 25)
		local along = sO - s0
		local reach = CAR_HALF + ob.half
		local vAlong = flat(ob.vel):Dot(p.dirs[iO])
		if dO < 40 and along > -reach - BEHIND_LOOK and along < (if vAlong < -5 then ONCOMING_AHEAD else DODGE_AHEAD) then
			local g = along - reach
			local closing = speed - vAlong
			local t = if closing > 0.5 then math.max(g, 0) / closing else HORIZON
			for k, o in opts do
				if math.abs(latO - o.rel) < LANE_HIT then
					if along > -reach then
						if g <= LANE_IN_GAP + math.max(0, closing) * LANE_MOVE then
							side[k] = true
						end
						if along > 0 then -- (its middle ahead of this one's: in the way, touching or not)
							ttc[k] = math.min(ttc[k], t)
							local v = followSpeed(math.max(g, 0), vAlong)
							if v < slowest[k] then
								slowest[k], gap[k], vAl[k] = v, math.max(g, 0), vAlong
							end
						end
					elseif vAlong > fwd + 2 and (-along - reach) / (vAlong - fwd) < BEHIND_TIME then
						side[k] = true -- (coming up from behind faster: alongside in a moment)
					end
				end
			end
		end
	end
	return ttc, gap, vAl, side
end

-- The lane to be in: the most clear time, a little less for a lane further over and the oncoming one, a little more for the one it's in;
-- one lane over at a time (asked again every DODGE_EVERY s), never into a lane with something alongside or just ahead (LANE_IN_GAP).
local function pickLane(opts: { LaneOpt }, ttc: { number }, side: { boolean }, current: number, w: number, roomToOvertake: boolean): number
	local bestK, bestScore = laneIndex(opts, current), -math.huge
	for k, o in opts do
		local free = math.min(ttc[k], HORIZON)
		local inIt = math.abs(current - o.rel) < w * 0.5
		local score = free - LANE_COST * math.abs(o.rel) / w
		if math.abs(current - o.rel) > w * 1.5 or (side[k] and not inIt) then
			score = -math.huge
		elseif o.oncoming then
			if not inIt and (not roomToOvertake or free < OVERTAKE_TTC) then
				score = -math.huge -- (not into it now)
			else
				score -= ONCOMING_COST + (if inIt and free < OVERTAKE_ABORT then 2 else 0) -- (something coming: out of it)
			end
		end
		if inIt then
			score += STAY_BONUS
		end
		if score > bestScore then
			bestK, bestScore = k, score
		end
	end
	return bestK
end

-- The world ---------------------------------------------------------------------------------------------------------------------------------
local function copShows(m: Instance): boolean
	local CV = load("CopView", shared("CopView"))
	if CV and type(CV.shows) == "function" then
		local ok, yes = pcall(CV.shows, m)
		return ok and yes == true
	end
	return true
end

-- The nearest pursuer within PURSUER_RANGE: a player cop (their car, or them on foot) first, else the AI police this client can meet.
local function nearestPursuer(pos: Vector3, myCar: Instance?): (Vector3?, number?)
	local copAt: Vector3?, copD: number = nil, PURSUER_RANGE
	local aiAt: Vector3?, aiD: number = nil, PURSUER_RANGE
	local cars = workspace:FindFirstChild("Cars")
	if cars then
		for _, m in cars:GetChildren() do
			if m ~= myCar and m:IsA("Model") then
				local pp = m.PrimaryPart
				if pp then
					local d = flat(pp.Position - pos).Magnitude
					if m:GetAttribute("CopCar") == true then
						if d < copD then
							copAt, copD = pp.Position, d
						end
					elseif m:GetAttribute("Police") == true and d < aiD and copShows(m) then
						aiAt, aiD = pp.Position, d
					end
				end
			end
		end
	end
	for _, other in Players:GetPlayers() do
		if other ~= player and other:GetAttribute("Role") == "Cop" then
			local char = other.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if root and root:IsA("BasePart") and not (hum and hum.SeatPart) then
				local d = flat(root.Position - pos).Magnitude
				if d < copD then
					copAt, copD = root.Position, d
				end
			end
		end
	end
	if copAt then
		return copAt, copD
	elseif aiAt then
		return aiAt, aiD
	end
	return nil, nil
end

-- Traffic (its plan's poses: nobody replicates them) and the other cars round a point.
local function obstaclesNear(center: Vector3, radius: number, myCar: Instance?): { Obstacle }
	local out: { Obstacle } = {}
	local TC = load("TrafficController", sibling(nil, "TrafficController"))
	local TR = load("Traffic", shared("Traffic"))
	if TC and TR and type(TC.plan) == "function" and type(TR.query) == "function" then
		local okP, plan = pcall(TC.plan)
		local knocked: any = nil
		if type(TC.debugActive) == "function" then
			local okA, _, kn = pcall(TC.debugActive)
			if okA and type(kn) == "table" then
				knocked = kn
			end
		end
		if okP and type(plan) == "table" and plan.cars then
			local okQ, list = pcall(TR.query, plan, center, radius, workspace:GetServerTimeNow())
			if okQ and type(list) == "table" then
				for _, hit in list do
					local car = hit.car
					local cf = hit.cf
					if typeof(cf) == "CFrame" and not (knocked and type(car) == "table" and knocked[car.id]) then
						local len = if type(car) == "table" and type(car.length) == "number" then car.length else 15
						table.insert(out, { pos = cf.Position, vel = cf.LookVector * (tonumber(hit.speed) or 0), half = len * 0.5 })
					end
				end
			end
		end
	end
	local cars = workspace:FindFirstChild("Cars")
	if cars then
		for _, m in cars:GetChildren() do
			if m ~= myCar and m:IsA("Model") then
				local pp = m.PrimaryPart
				if pp and flat(pp.Position - center).Magnitude < radius and (m:GetAttribute("Police") ~= true or copShows(m)) then
					table.insert(out, { pos = pp.Position, vel = pp.AssemblyLinearVelocity, half = 8 })
				end
			end
		end
	end
	return out
end

-- The bot -----------------------------------------------------------------------------------------------------------------------------------
local on = false
local hb: RBXScriptConnection? = nil
local rng = Random.new()
local input = { axis = 0, steer = 0, pitch = 0, boost = false, fly = false, handbrake = false }
local phase = "off"
local speedNow = 0
local path: Path? = nil
local seg, sNow, offFor = 1, 0, 0
local planAt, quickAt, enterAt, dodgeAt = 0, 0, 0, 0
local recent: { Vector3 } = {}
local pursuerDist: number? = nil
local dodgeWant, dodgeNow = 0, 0
local followAllow = math.huge
local followGap: number?, followV, followAt = nil, 0, 0 -- (the thing it slows behind: gap and speed at the last look)
local lastAllow, lastStraight, lastBend = 0, math.huge, math.huge
local boostOn = false
local stuckFor, flipFor = 0, 0
local stuckTimes: { number } = {}
local reverseUntil, reverseSteer, lastSteer = 0, 1, 0
local resets, toRoads = 0, 0
local lastResetAt, lastRoadAt = -math.huge, -math.huge
local lastSeq: any = nil
local lastModel: Instance? = nil
local lastPos: Vector3? = nil
local heldFor, pushUntil = 0, 0 -- (stopped behind something: how long; then a while ignoring it to get round)
local geomModel: Instance? = nil
local geomWheelbase = WHEELBASE
local errAt = -math.huge

local function stopInput(ph: string)
	phase = ph
	boostOn = false
	local DC = cache.DriveController
	if DC and DC.debugInput == input then
		DC.debugInput = nil -- (the player's own input again)
	end
end

local function clearPath()
	path = nil
	seg, sNow, offFor = 1, 0, 0
	dodgeWant, dodgeNow, followAllow, followGap = 0, 0, math.huge, nil
end

-- A new route from pos. The lane the car is in now carries over (a route starts on its own lane beside the car): the lane choice moves it
-- from there, so a car passing in lane 2 isn't pulled back across into the car it's passing.
local function setPath(p: Path, pos: Vector3)
	fillRoads(p)
	path = p
	offFor = 0
	local s, lat, i = project(p, pos, 1, 3)
	seg, sNow = i, s
	followAllow, followGap = math.huge, nil
	dodgeNow = math.clamp(lat, -LANE_CARRY, LANE_CARRY)
	local road = p.roads[i]
	if road then
		local opts = laneOptions(road)
		dodgeWant = opts[laneIndex(opts, lat)].rel
	else
		dodgeWant = 0
	end
end

-- The car's wheelbase (measured from its wheels once per car), steering lock and how the lock shrinks with speed (its Tune).
local function geometry(sim: any): (number, number, number, number)
	local d = sim.drive
	if geomModel ~= sim.model then
		geomModel = sim.model
		geomWheelbase = WHEELBASE
		if type(d) == "table" and type(d.wheels) == "table" then
			local cf = sim.chassis.CFrame
			local cF, cR, nF, nR = Vector3.zero, Vector3.zero, 0, 0
			for _, w in d.wheels do
				local o = w.Object
				if typeof(o) == "Instance" and o:IsA("BasePart") then
					local lp = cf:PointToObjectSpace(o.Position)
					if w.isFront then
						cF += lp
						nF += 1
					else
						cR += lp
						nR += 1
					end
				end
			end
			if nF > 0 and nR > 0 then
				local m = (cF / nF - cR / nR).Magnitude
				if m > 4 and m < 20 then
					geomWheelbase = m
				end
			end
		end
	end
	local lock, decay, minSteer = LOCK, 300, 20
	if type(d) == "table" then
		local o, i = tonumber(d.SteerOuter), tonumber(d.SteerInner)
		if o and i then
			lock = (o + i) * 0.5
		end
		local T = d.T
		if type(T) == "table" then
			decay = tonumber(T.SteerDecay) or decay
			minSteer = tonumber(T.MinSteer) or minSteer
		end
	end
	return geomWheelbase, lock, decay, minSteer
end

-- Keep the target while it's still a good escape, else a new one (see the header).
local testPursuer: Vector3? = nil -- (edit-mode checks: a stand-in pursuer ...
local testTarget: Vector3? = nil -- ... and a set target)
local function plan(pos: Vector3, look: Vector3, myCar: Instance?, fwd: number)
	local threat, dist = nearestPursuer(pos, myCar)
	if testPursuer then
		threat, dist = testPursuer, flat(testPursuer - pos).Magnitude
	end
	pursuerDist = dist
	local p = path
	if p and p.total - sNow > reachedFor(fwd) then
		local good = true
		if threat then
			local t = p.target
			if flat(t - threat).Magnitude < flat(t - pos).Magnitude or dangerOf(p, sNow, seg, pos, threat) > DANGER_DROP then
				good = false
			end
		end
		if good then
			if offFor <= OFF_ROUTE_TIME then
				return
			end
			local again = routeTo(pos, look, p.target, threat)
			if again and not hasUTurn(again) then
				setPath(again, pos)
				return
			end
			-- (no way back to it but a U-turn: a new target)
		end
	end
	if testTarget then
		local forced = routeTo(pos, look, testTarget, threat)
		if forced then
			setPath(forced, pos)
		end
		return
	end
	-- A new target, planned from as far along the route it's on as it needs to brake for a bend (at speed), so the new route never
	-- turns at a junction it's already too fast for (that route's start: where the car is on it, so a car in another lane keeps it).
	local from, fromLook, fromSpeed = pos, look, fwd
	local prefix: { Vector3 }? = nil
	if p and offFor == 0 and fwd > NEXT_BEND then
		local commit = math.min(p.total - COMMIT_BACK, sNow + (fwd * fwd - NEXT_BEND * NEXT_BEND) / (2 * BRAKE_ACCEL))
		if commit > sNow + 15 then
			local here, hi = pointAt(p, sNow, seg)
			local c, ci = pointAt(p, commit, hi)
			local list = { here }
			for i = hi + 1, ci do
				table.insert(list, p.pts[i])
			end
			table.insert(list, c)
			prefix = list
			-- (heading: the route's a little past that point, so one in a corner looks the way the corner goes; the speed there: braking
			-- from now, no slower than NEXT_BEND)
			local _, cj = pointAt(p, math.min(p.total, commit + 15), ci)
			local vAt = math.sqrt(math.max(NEXT_BEND * NEXT_BEND, fwd * fwd - 2 * BRAKE_ACCEL * (commit - sNow)))
			from, fromLook, fromSpeed = c, p.dirs[cj], vAt
		end
	end
	local fresh = pickTarget(from, fromLook, threat, recent, rng, fromSpeed, prefix ~= nil)
	if fresh and prefix then
		local list = table.clone(prefix)
		for _, q in fresh.pts do
			table.insert(list, q)
		end
		fresh = makePath(list, fresh.target) or fresh
	end
	if fresh then
		setPath(fresh, pos)
		table.insert(recent, 1, fresh.target)
		if #recent > RECENT then
			table.remove(recent)
		end
	end
end

-- The lane to aim for, and what's ahead in it to slow behind (its gap and speed now: driveStep works out the speed allowed every frame).
-- The lanes are timed at the speed it wants (want: the bends' and its top speed), not the one it has: following a slow car at its
-- speed, that car is still in the way.
local function dodgeTick(now: number, pos: Vector3, look: Vector3, fwd: number, want: number, myCar: Instance?)
	followGap = nil
	local p = path
	local road = p and p.roads[seg]
	if not p or not road then
		dodgeWant = 0
		return
	end
	local opts, w = laneOptions(road)
	local ahead = if opts[#opts].oncoming then ONCOMING_AHEAD else DODGE_AHEAD -- (a 2-lane road: what's coming the other way, further)
	local back = BEHIND_LOOK + 25
	local obstacles = obstaclesNear(pos + look * ((ahead - back) * 0.5), (ahead + back) * 0.5 + 25, myCar)
	local ttc, gap, vAl, side = laneTimes(p, sNow, seg, want, math.max(fwd, 0), obstacles, opts)
	local k
	local here = laneIndex(opts, dodgeNow)
	local blocked = gap[here] < BLOCKED_GAP and vAl[here] < BLOCKED_SPEED -- (stopped behind something: may go round it from a standstill)
	local home = laneIndex(opts, 0)
	if lastBend < 30 + fwd * 0.5 then
		-- (a bend coming: its route's lane, unless something is alongside in it: then the lane it's going to, and slower)
		k = if side[home] and home ~= here then laneIndex(opts, dodgeWant) else home
	elseif fwd < DODGE_MIN_SPEED and not blocked then
		k = laneIndex(opts, dodgeWant) -- (slow: the lane it's going to)
	else
		k = pickLane(opts, ttc, side, dodgeWant, w, lastBend > OVERTAKE_ROOM)
	end
	dodgeWant = opts[k].rel
	-- slow behind what's ahead in the lane it's going to, and in the lane it's in now (the stricter)
	local worst = math.huge
	for _, j in { k, laneIndex(opts, dodgeNow) } do
		if gap[j] < math.huge then
			local v = followSpeed(gap[j], vAl[j])
			if v < worst then
				worst, followGap, followV, followAt = v, gap[j], vAl[j], now
			end
		end
	end
end

local function resetCar(now: number, DC: any): boolean
	if now - lastResetAt < RESET_GAP then
		return false
	end
	lastResetAt = now
	resets += 1
	pcall(DC.action, "Reset") -- (VehicleService:resetCar: upright on the ground below, the same heading)
	clearPath()
	table.clear(stuckTimes)
	stuckFor, reverseUntil = 0, 0
	phase = "reset"
	return true
end

local function toRoad(now: number): boolean
	if now - lastRoadAt < ROAD_GAP then
		return false
	end
	lastRoadAt = now
	toRoads += 1
	local Net = load("Net", shared("Net"))
	if Net and type(Net.send) == "function" then
		pcall(Net.send, "ToRoad") -- (VehicleService:toRoad checks it: nearly stopped, a road within reach, no arrest bar on it)
	end
	clearPath()
	table.clear(stuckTimes)
	stuckFor, reverseUntil = 0, 0
	phase = "toRoad"
	return true
end

local function neutral(DC: any)
	input.axis, input.steer, input.pitch, input.boost, input.fly, input.handbrake = 0, 0, 0, false, false, false
	if DC.debugInput ~= input then
		DC.debugInput = input
	end
end

local function driveStep(dt: number, now: number, DC: any, sim: any)
	local ch: BasePart = sim.chassis
	local model: Model = sim.model
	local cf = ch.CFrame
	local pos = cf.Position
	local look = flatUnit(cf.LookVector, Vector3.new(0, 0, -1))
	local right = look:Cross(Y) -- (+ = right: for a nose along -Z it's +X, as the chassis' RightVector)
	local vel = ch.AssemblyLinearVelocity
	local fv = flat(vel)
	local fwd = fv:Dot(look)
	speedNow = fv.Magnitude
	local top = tonumber(model:GetAttribute("TopSpeed")) or 120

	-- moved by the server (a reset, TELEPORT TO ROAD, a respawn) or a new car: plan from the new spot
	local seq = model:GetAttribute("TeleportSeq")
	if seq ~= lastSeq or model ~= lastModel or (lastPos ~= nil and (pos - lastPos).Magnitude > JUMPED + vel.Magnitude * dt * 2) then
		lastSeq, lastModel = seq, model
		clearPath()
		stuckFor, reverseUntil = 0, 0
	end
	lastPos = pos

	-- upside down too long: upright again
	flipFor = if cf.UpVector.Y < FLIP_UP then flipFor + dt else 0
	if flipFor >= FLIP_TIME then
		flipFor = 0
		resetCar(now, DC)
		neutral(DC)
		return
	end

	-- progress along the route
	local p = path
	if p then
		local s, lat, i, d = project(p, pos, seg, 6)
		seg, sNow = i, s
		-- (off the route: measured from the lane it's in; lat is its side offset from the route's own lane)
		local offD = math.sqrt(math.max(0, d * d - lat * lat) + (lat - dodgeNow) ^ 2)
		offFor = if offD > OFF_ROUTE then offFor + dt else 0
	end
	local lost = p == nil or p.total - sNow < reachedFor(math.max(fwd, 0)) or offFor > OFF_ROUTE_TIME
	if now >= planAt or (lost and now >= quickAt) then
		planAt, quickAt = now + PLAN_EVERY, now + QUICK_EVERY
		plan(pos, look, model, math.max(fwd, 0))
		p = path
		if p then
			local s, _, i = project(p, pos, seg, 6)
			seg, sNow = i, s
		end
	end
	if not p then
		phase = "plan" -- (nothing to drive to yet)
		neutral(DC)
		return
	end

	-- bends ahead, then the lane (traffic)
	local allow, straight, bend = bendAllow(p, sNow, seg, math.max(fwd, 0))
	lastStraight, lastBend = straight, bend
	if now >= dodgeAt then
		dodgeAt = now + DODGE_EVERY
		dodgeTick(now, pos, look, fwd, math.max(fwd, math.min(top, allow)), model)
	end
	-- what it slows behind: its gap now, from the last look and both speeds since
	local fg = followGap
	followAllow = if fg then followSpeed(fg - (fwd - followV) * (now - followAt), followV) else math.huge
	local stepMax = DODGE_RATE * dt
	dodgeNow += math.clamp(dodgeWant - dodgeNow, -stepMax, stepMax)

	-- pure pursuit on the route (the aim moved over to the lane it's in)
	local L = math.clamp(math.abs(fwd) * LOOK_TIME, LOOK_MIN, LOOK_MAX)
	local aim, ai = pointAt(p, sNow + L, seg)
	local rel = flat(aim + p.dirs[ai]:Cross(Y) * dodgeNow - pos)
	local alpha = math.atan2(rel:Dot(right), rel:Dot(look))
	local wheelbase, lock, decay, minSteer = geometry(sim)
	local steer = steerFor(alpha, rel.Magnitude, vel.Magnitude, wheelbase, lock, decay, minSteer)

	-- speed: the bends, a car pointing well off its aim (after a reset: the turn it needs now), what's ahead in its lane
	if math.abs(alpha) > MISALIGNED then
		local sa = math.sin(math.min(math.abs(alpha), math.pi * 0.5))
		allow = math.min(allow, math.max(CORNER_MIN, math.sqrt(CORNER_ACCEL * rel.Magnitude / (2 * sa))))
	end
	-- stopped behind something with nowhere to go: it waits (a red light, a jam), but not for ever: after HOLD_MAX s it ignores it for
	-- PUSH_TIME s, and the stuck rule backs out and steers round it (a parked car, a cop blocking the lane)
	if followAllow < HOLD_BELOW and speedNow < STUCK_SPEED and now >= pushUntil then
		heldFor += dt
		if heldFor >= HOLD_MAX then
			heldFor, pushUntil = 0, now + PUSH_TIME
		end
	else
		heldFor = 0
	end
	if now >= pushUntil then
		allow = math.min(allow, followAllow)
	end
	lastAllow = allow
	local axis = 1
	if fwd > allow + BRAKE_BAND and fwd > 8 then
		axis = -math.clamp(BRAKE_MIN + (fwd - allow) / BRAKE_SPAN, BRAKE_MIN, 1) -- (hard enough to hold the BRAKE_ACCEL curve within a few studs/s)
	elseif allow < 8 and fwd > allow + 1 and fwd > CREEP_BRAKE then
		axis = -BRAKE_MIN -- (creeping up to something it has to stop for: a light brake, off before the gearbox takes it for reverse)
	elseif fwd > allow or allow < HOLD_BELOW then
		axis = 0 -- (at the allowed speed, or held at a stop: no gas, so it doesn't count as stuck)
	end

	-- BOOST on a long straight while it can still gain speed
	local grounded = sim.grounded ~= false
	if boostOn then
		boostOn = grounded and axis >= 1 and fwd < BOOST_SHARE * top and straight > BOOST_STRAIGHT * 0.6 and math.abs(alpha) < math.rad(15)
	else
		boostOn = grounded and axis >= 1 and fwd > 25 and fwd < (BOOST_SHARE - 0.05) * top and straight > BOOST_STRAIGHT + fwd * 0.5
			and math.abs(alpha) < math.rad(10) and math.abs(dodgeWant - dodgeNow) < 1
	end

	-- stuck: back out with the opposite steer; again and again: a reset, then TELEPORT TO ROAD
	phase = "drive"
	if now < reverseUntil then
		axis, steer, boostOn = -1, reverseSteer, false
		phase = "reverse"
	else
		stuckFor = if axis > 0.5 and speedNow < STUCK_SPEED then stuckFor + dt else 0
		if stuckFor >= STUCK_TIME then
			stuckFor = 0
			for i = #stuckTimes, 1, -1 do
				if now - stuckTimes[i] > STUCK_WINDOW then
					table.remove(stuckTimes, i)
				end
			end
			table.insert(stuckTimes, now)
			if #stuckTimes >= STUCK_CYCLES then
				local done = now - lastResetAt < RESET_AGAIN and toRoad(now)
				if not done then
					done = resetCar(now, DC)
				end
				if done then
					neutral(DC)
					return
				end
				-- (both still on their cooldowns: back out again meanwhile)
			end
			reverseUntil = now + REVERSE_TIME
			reverseSteer = if math.abs(lastSteer) > 0.15 then (if lastSteer > 0 then -1 else 1) else (if rng:NextNumber() < 0.5 then -1 else 1)
			axis, steer, boostOn = -1, reverseSteer, false
			phase = "reverse"
		end
		if phase == "drive" then
			lastSteer = steer
		end
	end

	input.axis, input.steer, input.pitch = axis, steer, 0
	input.boost, input.fly, input.handbrake = boostOn, false, false
	if DC.debugInput ~= input then
		DC.debugInput = input
	end
end

local function stepBot(dt: number)
	if not on then
		return
	end
	local now = os.clock()
	-- the cop / thief pick is up: THIEF
	if player:GetAttribute("RolePickOpen") == true then
		stopInput("pick")
		if now >= enterAt then
			enterAt = now + ENTER_EVERY
			local RP = load("RolePick", sibling("UI", "RolePick"))
			if RP and type(RP.pick) == "function" then
				pcall(RP.pick, "Thief")
			end
		end
		return
	end
	-- the menu, or a garage: into the world (instant PLAY: no premiere, no pick)
	local mode = player:GetAttribute("ClientMode")
	if mode == "Menu" or mode == "Garage" then
		stopInput("menu")
		if player:GetAttribute("MenuReady") == true and now >= enterAt then
			enterAt = now + ENTER_EVERY
			local MC = load("MenuController", sibling(nil, "MenuController"))
			if MC and type(MC.play) == "function" then
				pcall(MC.play, true)
			end
		end
		return
	end
	local DC = load("DriveController", sibling(nil, "DriveController"))
	local okS: boolean, sim: any = false, nil
	if DC and type(DC.sim) == "function" then
		okS, sim = pcall(DC.sim)
	end
	local ch = if okS and type(sim) == "table" then sim.chassis else nil
	local model = if okS and type(sim) == "table" then sim.model else nil
	if mode ~= "Driving" or typeof(ch) ~= "Instance" or not ch:IsA("BasePart") or not ch.Parent or ch.Anchored or typeof(model) ~= "Instance"
		or model:GetAttribute("Frozen") == true or player:GetAttribute("Cuffed") ~= nil or player:GetAttribute("Arrest") ~= nil then
		stopInput("wait") -- (on foot, cuffed, the car held by an arrest or a teleport)
		stuckFor, flipFor, reverseUntil = 0, 0, 0
		return
	end
	driveStep(dt, now, DC, sim)
end

local function frame(dt: number)
	local ok, err = pcall(stepBot, dt)
	if not ok then
		stopInput("error")
		if os.clock() - errAt > 5 then
			errAt = os.clock()
			warn("[ThiefBotController]", err)
		end
	end
end

local function startBot()
	if on then
		return
	end
	on = true
	phase = "start"
	planAt, quickAt, enterAt, dodgeAt = 0, 0, 0, 0
	hb = RunService.Heartbeat:Connect(frame)
end

local function stopBot()
	on = false
	if hb then
		hb:Disconnect()
		hb = nil
	end
	stopInput("off")
	clearPath()
end

function ThiefBotController.state(): any
	local p = path
	return {
		on = on,
		phase = phase,
		speed = speedNow,
		target = if p then p.target else nil,
		pursuer = pursuerDist,
		stuck = #stuckTimes,
		resets = resets,
		toRoad = toRoads,
		route = if p then { points = #p.pts, length = p.total, left = p.total - sNow, turns = p.turns } else nil,
		lane = dodgeNow,
		laneWant = dodgeWant,
		allow = lastAllow,
		follow = followAllow,
		straight = lastStraight,
		bend = lastBend,
		axis = input.axis,
		steer = input.steer,
		boost = input.boost,
	}
end

-- For edit-mode checks (Studio scripts): the pure functions, and the per-frame step run on a stand-in car (sim = { chassis = { CFrame,
-- AssemblyLinearVelocity }, model = { GetAttribute }, grounded, drive }, DC = { debugInput, action }) with stand-in modules (use(key, m):
-- "Net", "TrafficController", "Traffic", "CopView"), a stand-in pursuer (pursuer(at)) and a set target (target(at)), so no client module
-- is required there; path() = the route it's on.
ThiefBotController.debug = {
	routeTo = routeTo,
	pickTarget = pickTarget,
	dangerOf = dangerOf,
	bendAllow = bendAllow,
	steerFor = steerFor,
	laneOptions = laneOptions,
	laneTimes = laneTimes,
	pickLane = pickLane,
	makePath = makePath,
	project = project,
	pointAt = pointAt,
	driveStep = driveStep,
	use = function(key: string, m: any)
		cache[key] = m
	end,
	pursuer = function(at: Vector3?)
		testPursuer = at
	end,
	target = function(at: Vector3?)
		testTarget = at
	end,
	seed = function(n: number)
		rng = Random.new(n) -- (the same luck run to run)
	end,
	path = function(): Path?
		return path
	end,
}

function ThiefBotController:Init() end

function ThiefBotController:Start()
	if not RunService:IsStudio() then
		return -- (the live game never runs any of it)
	end
	local function check()
		if player:GetAttribute("ThiefBot") == true then
			startBot()
		elseif on then
			stopBot()
		end
	end
	player:GetAttributeChangedSignal("ThiefBot"):Connect(check)
	check()
end

return ThiefBotController
