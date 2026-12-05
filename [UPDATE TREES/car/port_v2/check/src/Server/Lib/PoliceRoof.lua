--!strict
--[[
	PoliceRoof (2026-10-23, user: "Make the cops fly up onto roofs after you, like the flying cops
	in the intro"): the AI police follow a chased player onto a building roof. Numbers in
	Shared/PoliceFlightConfig. Driven by PoliceService (it calls init once, update every think
	tick and think(cop) per cop before its own AI); this module only reads / writes the cop
	records PoliceService made and drives them through PoliceService's own helpers.

	Roof state per chased player (5 Hz): the surface under their body (car chassis, or the
	character on foot) is a RideWall building, or MinHeight+ above the nearest road; not flying,
	not on a Stick / Ramp stunt piece. Held for the difficulty's Grace -> active; off for
	OffGrace -> inactive.

	Per cop (cop.air = a flight plan, cop.onRoof = { y } once landed):
	  up      active roof, fewer than Flyers cops up there / on the way, StartGap since the last
	          take-off, within StartRange: plan a landing spot near the player (clear, flat, all
	          four corners on the roof), a cruise height Clearance over roof and take-off point
	          (raised while the glide path is blocked), a clear climb column and braking run.
	          climb (straight up on the jets) -> glide at cruise height -> sink -> land (the
	          car physics take over a few studs up). Model attribute Flying = jets + jet sound
	          on every client (PoliceController / EngineSoundController), siren stays on.
	  roof    direct pursuit on the roof at RoofSpeed, braking at the edges (no ramming
	          commitment, no reversing), so pull-over / box-in / arrest work up there.
	  down    the player left the roof: plan the same way back to the road near them.
	  below   cops that don't fly wait on the road under the player.
	  leave   a cop on a roof or in the air when the chase ends lifts off and flies away
	          (PoliceService's LeaveFade removes it).
	Out of reach (PFC.Reach, not only roofs; every difficulty): a chased player who stays around one place for its
	wait with no cop getting to them, wherever that is. Then Flyers of the cops that have stopped getting closer
	fly over (the same flights, onto any ground a car can stand on) and land as ordinary cops: no roofDrive, nobody
	waits on the road below, the rest keep driving at them (PoliceService's AI, Lib/PoliceOffroad).
	Debug: PoliceRoof.debug (counters + log), PoliceRoof.state(player).
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PFC = require(Shared:WaitForChild("PoliceFlightConfig"))
local RN = require(Shared:WaitForChild("RoadNetwork"))
local SafeZone = require(Shared:WaitForChild("SafeZone"))

local F = PFC.Flight
local DET = PFC.Detect
local ROOF = PFC.Roof
local REACH = PFC.Reach
local ROAD_TOP = RN.ROAD_TOP or 0.4
local UP = Vector3.yAxis

local PoliceRoof = {}

type RoofState = {
	on: boolean,
	since: number,
	offSince: number?,
	active: boolean,
	y: number,
	pos: Vector3,
	building: Instance?,
	checkAt: number,
	lastStart: number,
	reach: boolean, -- active because they are out of reach, not on a roof
	anchor: Vector3?, -- where the out-of-reach wait began
	reachSince: number,
}

local api: any = nil
local states: { [Player]: RoofState } = {}
local checkParams = RaycastParams.new() -- landing checks: anything visible blocks
checkParams.FilterType = Enum.RaycastFilterType.Exclude
checkParams.RespectCanCollide = false
checkParams.IgnoreWater = true
-- flight-path checks (climb column, glide, drop): the same, except Breakable props (trees,
-- lamps, poles: tree canopies are not walls; a cop that clips one breaks it like on the road)
local pathParams = RaycastParams.new()
pathParams.FilterType = Enum.RaycastFilterType.Exclude
pathParams.RespectCanCollide = false
pathParams.IgnoreWater = true
local propsAt = -math.huge
local props: { Instance } = {}

PoliceRoof.debug = { up = 0, down = 0, landed = 0, landedDown = 0, failedPlans = 0, timeouts = 0, leaveFly = 0, fellOff = 0, stranded = 0, reach = 0, reachUp = 0, log = {} }

local function log(s: string)
	local L = PoliceRoof.debug.log
	table.insert(L, ("%.1f %s"):format(os.clock() % 10000, s))
	if #L > 60 then
		table.remove(L, 1)
	end
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function rideOf(cop: any): number
	return cop.model:GetAttribute("RideHeight") or 2.2
end

local function syncFilter()
	checkParams.FilterDescendantsInstances = api.rayParams.FilterDescendantsInstances
	if os.clock() - propsAt > 30 then
		propsAt = os.clock()
		props = CollectionService:GetTagged("Breakable")
	end
	local list = table.clone(api.rayParams.FilterDescendantsInstances)
	table.move(props, 1, #props, #list + 1, list)
	pathParams.FilterDescendantsInstances = list
end

local function isStunt(inst: Instance): boolean
	return api.isStunt(inst)
end

local function buildingOf(inst: Instance): Instance?
	local cur: Instance? = inst
	local map = workspace:FindFirstChild("Map")
	for _ = 1, 8 do
		if not cur or cur == workspace or cur == map then
			return nil
		end
		if CollectionService:HasTag(cur, "RideWall") then
			-- (a place cars drive into: its floor is no roof, 2026-11-02)
			return if cur:GetAttribute("RideDoors") == true then nil else cur
		end
		cur = cur.Parent
	end
	return nil
end

-- Is `pos` (a body ~2-3 studs over its surface) on a roof? -> (on, surfaceY, building)
local function roofAt(pos: Vector3): (boolean, number, Instance?)
	local res = workspace:Raycast(pos + UP, Vector3.new(0, -(DET.Probe + 1), 0), api.rayParams)
	if not res or res.Instance:IsA("Terrain") or isStunt(res.Instance) then
		return false, 0, nil
	end
	local ok, p = pcall(RN.nearestOnRoad, res.Position)
	local over = if ok and typeof(p) == "Vector3" then res.Position.Y - (p.Y + ROAD_TOP) else math.huge
	-- (a building's own lot or car park at street level is no roof, 2026-11-02)
	local b = buildingOf(res.Instance)
	if b and over >= DET.BuildingHeight then
		return true, res.Position.Y, b
	end
	if over >= DET.MinHeight and over ~= math.huge then
		return true, res.Position.Y, nil
	end
	return false, 0, nil
end
PoliceRoof.roofAt = function(pos: Vector3)
	return roofAt(pos)
end

local function diffOf(player: Player?): any
	local D = player and api.profileFor(player)
	return PFC.forDifficulty(D)
end

-- Has this cop got to them? (Close, at their level, nothing between: one on the road under a hill, or on the far
-- side of a wall, hasn't.)
local function atThem(copPos: Vector3, pos: Vector3): boolean
	return math.abs(copPos.Y - pos.Y) <= REACH.Level and flat(copPos - pos).Magnitude <= REACH.Near and api.lineOfSight(copPos, pos)
end

-- Out of reach (PFC.Reach): the wait runs while they stay around one place and no cop gets to them.
local function updateReach(player: Player, st: RoofState, body: BasePart, onRoof: boolean, now: number)
	local D = diffOf(player)
	if not D.Reach or onRoof then
		st.anchor = nil
		st.reach = false
		return
	end
	local pos = body.Position
	local under = workspace:Raycast(pos + UP, Vector3.new(0, -(DET.Probe + 1), 0), api.rayParams)
	if not st.anchor or flat(pos - st.anchor :: Vector3).Magnitude > REACH.Stay then
		st.anchor, st.reachSince = pos, now
		if st.reach then
			st.reach, st.active = false, false
			log(player.Name .. " moved on")
		end
		return
	end
	if under then
		st.y = under.Position.Y
	end
	if st.reach then
		st.pos = pos
		return
	end
	local got = player:GetAttribute("Arrest") ~= nil or player:GetAttribute("Cuffed") ~= nil
	if not got then
		for _, c in api.cops() do
			if c.target == player and c.mode == "pursuit" and atThem(c.chassis.Position, pos) then
				got = true
				break
			end
		end
	end
	if got then
		st.reachSince = now
	elseif not st.active and now - st.reachSince >= (D.ReachGrace or D.Grace) then
		st.active, st.reach = true, true
		st.pos = pos
		PoliceRoof.debug.reach += 1
		log(("%s out of reach at (%.0f, %.0f, %.0f)"):format(player.Name, pos.X, pos.Y, pos.Z))
	end
end

-- Roof state of every chased player -------------------------------------------------------

function PoliceRoof.update()
	local now = os.clock()
	local chased = api.chased()
	for p in states do
		if not chased[p] or not p.Parent then
			states[p] = nil
		end
	end
	for player in chased do
		local st = states[player]
		if not st then
			st = { on = false, since = now, offSince = nil, active = false, y = 0, pos = Vector3.zero, building = nil, checkAt = 0, lastStart = -math.huge, reach = false, anchor = nil, reachSince = now }
			states[player] = st
		end
		if now < st.checkAt then
			continue
		end
		st.checkAt = now + DET.Rate
		local body = api.bodyOf(player)
		local car = api.drivingCar(player)
		local on, y, b = false, 0, nil
		if body and not (car and car:GetAttribute("Flying") == true) then
			on, y, b = roofAt(body.Position)
		end
		if on then
			if not st.on then
				st.since = now
			end
			st.on, st.offSince, st.y, st.building = true, nil, y, b
			st.pos = (body :: BasePart).Position
			local grace = diffOf(player).Grace
			if not st.active and now - st.since >= grace then
				st.active = true
				log(("%s on roof y=%.0f %s"):format(player.Name, y, if b then b.Name else "(high)"))
			end
		else
			st.on = false
			st.offSince = st.offSince or now
			if st.active and not st.reach and now - (st.offSince :: number) >= DET.OffGrace then
				st.active = false
				log(player.Name .. " off roof")
			end
		end
		if body then
			updateReach(player, st, body, on, now)
		end
	end
end

function PoliceRoof.state(player: Player): RoofState?
	return states[player]
end

-- Geometry checks -------------------------------------------------------------------------

-- A clear, flat landing spot at surface height `y` around (c.X, c.Z) for a car arriving
-- heading `dir` (the glide direction, which is how it touches down): nothing taller in the
-- footprint, all four corners on the same surface (rough: a hillside will do). Returns the ground point.
local function validLand(c: Vector3, y: number, dir: Vector3?, rough: boolean?): Vector3?
	local slack = if rough then REACH.LandSlack else F.LandSlack
	local d = if dir and flat(dir).Magnitude > 0.1 then flat(dir).Unit else Vector3.zAxis
	local rot = CFrame.lookAt(Vector3.zero, d)
	local hit = workspace:Blockcast(CFrame.new(c.X, y + 40, c.Z) * rot, F.LandBox, Vector3.new(0, -50, 0), checkParams)
	if not hit or math.abs(hit.Position.Y - y) > slack or hit.Normal.Y < (if rough then REACH.LandNormalY else 0.9) then
		return nil
	end
	local hx, hz = F.LandBox.X / 2 - 0.5, F.LandBox.Z / 2 - 0.5
	for _, o in { Vector3.new(hx, 0, hz), Vector3.new(-hx, 0, hz), Vector3.new(hx, 0, -hz), Vector3.new(-hx, 0, -hz) } do
		local r = workspace:Raycast(Vector3.new(c.X, y + slack + 2.5, c.Z) + rot:VectorToWorldSpace(o), Vector3.new(0, -(2 * slack + 5), 0), checkParams)
		if not r or math.abs(r.Position.Y - y) > slack then
			return nil
		end
	end
	return Vector3.new(c.X, y, c.Z)
end

local function columnClear(from: Vector3, toY: number, size: Vector3): boolean
	if toY <= from.Y + 1 then
		return true
	end
	local start = from + UP * 2
	return workspace:Blockcast(CFrame.new(start), size, Vector3.new(0, toY - start.Y, 0), pathParams) == nil
end

local function sweepClear(a: Vector3, b: Vector3, size: Vector3): boolean
	local d = b - a
	if d.Magnitude < 1 then
		return true
	end
	return workspace:Blockcast(CFrame.lookAt(a, b), size, d, pathParams) == nil
end

-- Spots around `center` at height y, the cop's side first.
local function pickLand(center: Vector3, y: number, from: Vector3): Vector3?
	local away = flat(from - center)
	local base = if away.Magnitude > 1 then math.atan2(away.Z, away.X) else 0
	for _, r in F.LandRadius do
		for k = 0, 11 do
			local sign = if k % 2 == 0 then 1 else -1
			local a = base + sign * math.ceil(k / 2) * math.rad(30)
			local c = center + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
			local g = validLand(c, y, c - from)
			if g then
				return g
			end
		end
	end
	return nil
end

-- Another of their cops on that spot, or about to land on it? (They come from the same side: the first spot
-- tried suited them all, and the second sat on top of the first, its flight timing out.)
local function spotTaken(cop: any, c: Vector3): boolean
	for _, o in api.cops() do
		if o ~= cop and o.target == cop.target then
			local p = if o.air then o.air.land else o.chassis.Position
			if flat(p - c).Magnitude < REACH.LandGap then
				return true
			end
		end
	end
	return false
end

-- Out of reach: ground a car can stand on around `center`, near the height `y` of theirs, the cop's side first.
local function pickGround(cop: any, center: Vector3, y: number, from: Vector3): Vector3?
	local away = flat(from - center)
	local base = if away.Magnitude > 1 then math.atan2(away.Z, away.X) else 0
	for _, r in F.LandRadius do
		for k = 0, 11 do
			local sign = if k % 2 == 0 then 1 else -1
			local a = base + sign * math.ceil(k / 2) * math.rad(30)
			local c = center + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
			local res = workspace:Raycast(Vector3.new(c.X, y + REACH.LandLook, c.Z), Vector3.new(0, -(REACH.LandLook + REACH.Level + 1), 0), api.rayParams)
			if res and res.Material ~= Enum.Material.Water and not isStunt(res.Instance) and math.abs(res.Position.Y - y) <= REACH.Level and not SafeZone.at(res.Position) and not spotTaken(cop, c) then
				local g = validLand(c, res.Position.Y, c - from, true)
				if g then
					return g
				end
			end
		end
	end
	return nil
end

-- A flight from the cop to `land`: cruise height and the checks. -> plan or nil
local function planFlight(cop: any, land: Vector3, kind: string, speeds: any): any?
	local pos = cop.chassis.Position
	local ride = rideOf(cop)
	local cruise = math.max(land.Y, pos.Y - ride) + F.Clearance + ride
	-- the take-off sheds its ground speed first: that run must be clear too
	local v = flat(cop.chassis.AssemblyLinearVelocity)
	local spd = v.Magnitude
	local from = pos
	if spd > 4 then
		local run = spd * spd / (2 * F.BrakeDecel) + 4
		local to = pos + v.Unit * run
		if not sweepClear(pos + UP * 0.5, to + UP * 0.5, Vector3.new(8, 3, 10)) then
			return nil
		end
		from = to
	end
	for _ = 1, F.ClearanceTries do
		if columnClear(from, cruise, F.ClimbBox)
			and sweepClear(Vector3.new(from.X, cruise, from.Z), Vector3.new(land.X, cruise, land.Z), F.CruiseBox)
			and columnClear(land + UP * (ride + 1), cruise, F.ClimbBox) then
			return {
				kind = kind,
				phase = "climb",
				from = Vector3.new(from.X, 0, from.Z),
				land = land,
				cruise = cruise,
				started = os.clock(),
				retargetAt = os.clock() + 1,
				climb = speeds.ClimbSpeed,
				glide = speeds.GlideSpeed,
			}
		end
		cruise += F.ClearanceStep
	end
	return nil
end

-- Flight step -----------------------------------------------------------------------------

local function endFlight(cop: any, landed: boolean)
	local a = cop.air
	cop.air = nil
	api.setFlying(cop, false)
	cop.progressPos = cop.chassis.Position
	cop.progressAt = os.clock()
	if landed and a then
		if a.kind == "up" and a.reach then
			-- (out of reach: from here it is an ordinary cop on the ground beside them)
			cop.onRoof = nil
			cop.reachLanded = os.clock()
			PoliceRoof.debug.landed += 1
			log(("cop %d landed by them y=%.0f after %.1f s"):format(cop.id, a.land.Y, os.clock() - a.started))
		elseif a.kind == "up" then
			cop.onRoof = { y = a.land.Y, checkAt = os.clock() + 1.5, offSince = nil }
			PoliceRoof.debug.landed += 1
			log(("cop %d landed on roof y=%.0f after %.1f s"):format(cop.id, a.land.Y, os.clock() - a.started))
		else
			cop.onRoof = nil
			PoliceRoof.debug.landedDown += 1
			log(("cop %d back on the road after %.1f s"):format(cop.id, os.clock() - a.started))
		end
	end
end

-- A flight given up in mid-air (timed out, or the player changed roof / ground): never drop
-- from up there. Hold position on the jets as an "airborne" roof cop; think plans the next
-- flight (up or down) from here, or fades it after DownTimeout.
local function strand(cop: any)
	local pos = cop.chassis.Position
	local res = workspace:Raycast(pos, Vector3.new(0, -400, 0), api.rayParams)
	local h = if res then pos.Y - res.Position.Y else 400
	if h < rideOf(cop) + 5 then
		endFlight(cop, false) -- still near the ground: just drive on
		return
	end
	cop.air = nil
	cop.onRoof = { y = if res then res.Position.Y else pos.Y, checkAt = math.huge, airborne = true, hold = pos, since = os.clock() }
end

local function holdAir(cop: any)
	local r = cop.onRoof
	api.setFlying(cop, true)
	cop.flyAim = r.hold
	cop.flySpeed = 10
	cop.aim = nil
	cop.useRoute = false
	cop.progressAt = os.clock()
	cop.progressPos = cop.chassis.Position
end

-- Where a cop hovers beside a roof it cannot land on: just past the edge nearest it, level
-- with the roof, so it is close to the player (the pull-over counts the 3D distance).
local function hoverPoint(st: any, from: Vector3, turn: number?): Vector3?
	local dir = flat(from - st.pos)
	dir = if dir.Magnitude > 1 then dir.Unit else Vector3.xAxis
	if turn and turn ~= 0 then
		dir = CFrame.Angles(0, turn, 0):VectorToWorldSpace(dir)
	end
	for d = 3, 60, 3 do
		local p = st.pos + dir * d
		local r = workspace:Raycast(Vector3.new(p.X, st.y + 4, p.Z), Vector3.new(0, -8, 0), checkParams)
		if not r or r.Position.Y < st.y - 3 then
			return Vector3.new(p.X, st.y, p.Z) + dir * (F.HoverOut or 5)
		end
	end
	return nil
end

local function hoverTaken(cop: any, h: Vector3): boolean
	for _, c in api.cops() do
		if c ~= cop and c.target == cop.target and c.air and c.air.kind == "hover" and flat(c.air.land - h).Magnitude < (F.HoverGap or 14) then
			return true
		end
	end
	return false
end

-- A free hover spot by the roof edge: the side facing the cop first, then the others.
local function freeHover(cop: any, st: any, from: Vector3, plan: boolean, speeds: any?): (Vector3?, any?)
	for k = 0, 11 do
		local turn = (if k % 2 == 0 then 1 else -1) * math.ceil(k / 2) * math.rad(30)
		local h = hoverPoint(st, from, turn)
		if h and not hoverTaken(cop, h) then
			if not plan then
				return h, nil
			end
			local pl = planFlight(cop, h, "hover", speeds)
			if pl then
				return h, pl
			end
		end
	end
	return nil, nil
end

local function stepAir(cop: any): boolean
	local a = cop.air
	local now = os.clock()
	local pos = cop.chassis.Position
	local ride = rideOf(cop)
	cop.progressAt = now
	cop.progressPos = pos
	cop.aim = nil
	cop.useRoute = false
	if a.phase ~= "hold" and now - a.started > F.Timeout then
		PoliceRoof.debug.timeouts += 1
		log(("cop %d flight %s timed out in %s"):format(cop.id, a.kind, a.phase))
		strand(cop)
		if cop.onRoof and cop.onRoof.airborne then
			holdAir(cop)
			return true
		end
		return false
	end
	api.setFlying(cop, true)
	if a.phase == "climb" then
		local aimY = math.min(a.cruise, pos.Y + a.climb / 1.6)
		cop.flyAim = Vector3.new(a.from.X, aimY, a.from.Z)
		cop.flySpeed = 30
		if pos.Y >= a.cruise - 3 then
			a.phase = "glide"
		end
	elseif a.phase == "glide" then
		-- the player moved on the roof: land near them instead (only if the new path is clear)
		if a.kind == "up" and now >= a.retargetAt and cop.target then
			a.retargetAt = now + 1
			local st = states[cop.target]
			if st and st.active and flat(st.pos - a.land).Magnitude > F.Retarget then
				local g = if a.reach then pickGround(cop, st.pos, st.y, pos) else pickLand(st.pos, st.y, pos)
				if g and sweepClear(Vector3.new(pos.X, a.cruise, pos.Z), Vector3.new(g.X, a.cruise, g.Z), F.CruiseBox)
					and columnClear(g + UP * (ride + 1), a.cruise, F.ClimbBox) then
					a.land = g
				end
			end
		end
		cop.flyAim = Vector3.new(a.land.X, a.cruise, a.land.Z)
		cop.flySpeed = a.glide
		if flat(a.land - pos).Magnitude < 5 then
			a.phase = if a.kind == "hover" then "hold" else "land"
		end
	elseif a.phase == "hold" then
		-- hover beside the roof edge nearest the player, level with the roof
		if now >= a.retargetAt and cop.target then
			a.retargetAt = now + 1
			local st = states[cop.target]
			local h = st and freeHover(cop, st, pos, false)
			if h and (h - a.land).Magnitude > 6 then
				local y = a.land.Y + ride + 3
				if sweepClear(Vector3.new(pos.X, y, pos.Z), Vector3.new(h.X, y, h.Z), F.CruiseBox) then
					a.land = h
				end
			end
		end
		cop.flyAim = Vector3.new(a.land.X, a.land.Y + ride + 3, a.land.Z)
		cop.flySpeed = 20
	else -- land
		local sink = math.clamp((pos.Y - a.land.Y) * 0.6, F.DescendSpeed, F.DescendMax or F.DescendSpeed)
		local aimY = math.max(a.land.Y + ride + 0.5, pos.Y - sink / 1.6)
		cop.flyAim = Vector3.new(a.land.X, aimY, a.land.Z)
		cop.flySpeed = 12
		if pos.Y - a.land.Y <= ride + F.Touchdown then
			endFlight(cop, true)
			return false
		end
	end
	return true
end

-- Driving on a roof: direct pursuit, careful at the edges.
local function roofDrive(cop: any, player: Player, speeds: any): boolean
	local body = api.bodyOf(player)
	if not body then
		return false
	end
	local now = os.clock()
	local pos = cop.chassis.Position
	local tpos = body.Position
	local tvel = body.AssemblyLinearVelocity
	local dist = (tpos - pos).Magnitude
	local speed = speeds.RoofSpeed
	if dist < 30 then
		speed = math.min(speed, flat(tvel).Magnitude + ROOF.CloseSpeed)
	end
	if dist < ROOF.StopShort and flat(tvel).Magnitude < 10 then
		speed = 0 -- right beside a (nearly) stopped player: stop, don't shove them off the roof
	end
	-- the edge: no roof a few studs ahead of the nose
	local look = flat(cop.chassis.CFrame.LookVector)
	look = if look.Magnitude > 0.1 then look.Unit else Vector3.zAxis
	local roofY = cop.onRoof.y
	local edge = false
	for _, d in ROOF.EdgeLook do
		local r = workspace:Raycast(pos + look * d + UP * 3, Vector3.new(0, -(rideOf(cop) + 6 + ROOF.EdgeDrop), 0), api.rayParams)
		if not r or r.Position.Y < roofY - ROOF.EdgeDrop then
			edge = true
			break
		end
	end
	if edge then
		local to = flat(tpos - pos)
		local ang = if to.Magnitude > 1 then math.acos(math.clamp(look:Dot(to.Unit), -1, 1)) else 0
		speed = if ang < 0.7 then 0 else ROOF.TurnSpeed
	end
	cop.aim = tpos + tvel * 0.2
	cop.aimSpeed = speed
	cop.roofCareful = true
	cop.useRoute = false
	cop.progressAt = now
	cop.progressPos = pos
	cop.reverseUntil = 0
	cop.sees[player] = true
	return true
end

-- A cop on a roof checks now and then that it is still up there (fell off, pushed off).
local function checkStillUp(cop: any)
	local r = cop.onRoof
	local now = os.clock()
	if now < r.checkAt then
		return
	end
	r.checkAt = now + 0.5
	local on = roofAt(cop.chassis.Position)
	if on then
		r.offSince = nil
	else
		r.offSince = r.offSince or now
		if now - r.offSince > 1 then
			cop.onRoof = nil
			PoliceRoof.debug.fellOff += 1
			log(("cop %d no longer on a roof"):format(cop.id))
		end
	end
end

local function countUp(player: Player): number
	local n = 0
	for _, c in api.cops() do
		if c.target == player and c.mode == "pursuit" and ((c.air and c.air.kind ~= "down") or c.onRoof) then
			n += 1
		end
	end
	return n
end

-- Out of reach: how many are there or on the way (flying in, flown in a moment ago, or driven up to them)?
local function countReached(player: Player, st: RoofState, now: number): number
	local n = 0
	for _, c in api.cops() do
		if c.target == player and c.mode == "pursuit" then
			if (c.air and c.air.kind ~= "down") or now - (c.reachLanded or -math.huge) < REACH.Again or atThem(c.chassis.Position, st.pos) then
				n += 1
			end
		end
	end
	return n
end

-- Is this cop still getting closer to them? (A wait for where they are now: an old best from before they moved
-- on would make a cop racing after them look stopped.)
local function coming(cop: any, st: RoofState, tpos: Vector3, now: number): boolean
	local d = flat(tpos - cop.chassis.Position).Magnitude
	if cop.reachAnchor ~= st.anchor or not cop.reachBest or d < cop.reachBest - REACH.Gain then
		cop.reachAnchor, cop.reachBest, cop.reachBestAt = st.anchor, d, now
	end
	return now - cop.reachBestAt < REACH.Coming
end

-- A cop that isn't getting any closer takes off for them, if there aren't enough there. true = it took off.
local function reachFlight(cop: any, player: Player, st: RoofState, speeds: any, stillComing: boolean, now: number): boolean
	local pos = cop.chassis.Position
	if stillComing or now < (cop.roofRetryAt or 0) or now - st.lastStart < speeds.StartGap
		or now - (cop.reachLanded or -math.huge) < REACH.Again
		or flat(st.pos - pos).Magnitude > F.StartRange or atThem(pos, st.pos)
		or countReached(player, st, now) >= speeds.Flyers then
		return false
	end
	syncFilter()
	local land = pickGround(cop, st.pos, st.y, pos)
	local plan = land and planFlight(cop, land, "up", speeds)
	if not plan then
		-- no ground to land on near them: hover by them
		local h, pl = freeHover(cop, st, pos, true, speeds)
		if pl then
			plan, land = pl, h
		end
	end
	if not plan then
		cop.roofRetryAt = now + F.RetryAfter
		PoliceRoof.debug.failedPlans += 1
		return false
	end
	plan.reach = true
	cop.air = plan
	cop.onRoof = nil
	-- (it may have been marked to teleport closer: it is on its way there now)
	cop.trapped, cop.wayBest, cop.wayBestAt = nil, nil, nil
	st.lastStart = now
	PoliceRoof.debug.up += 1
	PoliceRoof.debug.reachUp += 1
	local to = land :: Vector3
	log(("cop %d takes off (%s, out of reach): to (%.0f, %.0f, %.0f) cruise %.0f"):format(cop.id, plan.kind, to.X, to.Y, to.Z, plan.cruise))
	return true
end

-- Per cop, before PoliceService's own AI. true = handled this tick.
function PoliceRoof.think(cop: any): boolean
	cop.roofCareful = nil
	local now = os.clock()
	if cop.mode == "leave" then
		if cop.air or cop.onRoof then
			cop.air, cop.onRoof = nil, nil
			local look = flat(cop.chassis.CFrame.LookVector)
			look = if look.Magnitude > 0.1 then look.Unit else Vector3.zAxis
			cop.leaveFly = cop.chassis.Position + look * PFC.Leave.Away + UP * PFC.Leave.Up
			PoliceRoof.debug.leaveFly += 1
		end
		if cop.leaveFly then
			api.setFlying(cop, true)
			cop.flyAim = cop.leaveFly
			cop.flySpeed = PFC.Leave.Speed
			cop.progressAt = now
			return true
		end
		return false
	end
	if cop.mode ~= "pursuit" or not cop.target then
		if cop.air then
			endFlight(cop, false)
		end
		return false
	end
	local player = cop.target :: Player
	local st = states[player]
	local speeds = diffOf(player)
	if cop.onRoof then
		checkStillUp(cop)
	end
	if cop.air then
		-- a flight up is pointless once the player has left the roof (and the other way round)
		local active = st ~= nil and st.active
		if (cop.air.kind ~= "down") ~= active and cop.air.phase ~= "land" then
			log(("cop %d flight %s cancelled"):format(cop.id, cop.air.kind))
			strand(cop)
		else
			return stepAir(cop)
		end
	end
	local car = api.drivingCar(player)
	local targetFlying = car ~= nil and car:GetAttribute("Flying") == true
	if st and speeds.Reach and st.anchor then
		local body = api.bodyOf(player)
		local stillComing = body == nil or coming(cop, st, body.Position, now)
		if st.reach then
			-- (them in the air on 4 and 5 stars, or on HARD with a stock car from 3:00: those cops fly after them anyway, PoliceService's flying pursuit)
			local D = api.profileFor(player)
			local flies = D ~= nil and (D.Fly or (api.fliesAfter ~= nil and api.fliesAfter(player)))
			if not (targetFlying and flies) and reachFlight(cop, player, st, speeds, stillComing, now) then
				return stepAir(cop)
			end
			if not cop.onRoof then
				cop.roofDownSince = nil
				return false -- (an ordinary cop: on across open ground or by road)
			end
		end
	end
	if st and st.active and not st.reach then
		local airborne = cop.onRoof ~= nil and cop.onRoof.airborne == true
		if cop.onRoof and not airborne and math.abs(cop.onRoof.y - st.y) < 4 and flat(st.pos - cop.chassis.Position).Magnitude < 300 then
			return roofDrive(cop, player, speeds)
		end
		-- take off? (a cop on another roof hops over the same way)
		syncFilter()
		if now >= (cop.roofRetryAt or 0) and countUp(player) - (if cop.onRoof then 1 else 0) < speeds.Flyers
			and now - st.lastStart >= speeds.StartGap
			and flat(st.pos - cop.chassis.Position).Magnitude <= F.StartRange then
			local land = pickLand(st.pos, st.y, cop.chassis.Position)
			local plan = land and planFlight(cop, land, "up", speeds)
			if not plan then
				-- no room to land (a small roof): hover beside its edge instead
				local h, pl = freeHover(cop, st, cop.chassis.Position, true, speeds)
				if pl then
					plan, land = pl, h
				end
			end
			if plan then
				cop.air = plan
				cop.onRoof = nil
				st.lastStart = now
				PoliceRoof.debug.up += 1
				local to = land :: Vector3
				log(("cop %d takes off (%s): to (%.0f, %.0f, %.0f) cruise %.0f"):format(cop.id, plan.kind, to.X, to.Y, to.Z, plan.cruise))
				return stepAir(cop)
			end
			cop.roofRetryAt = now + F.RetryAfter
			PoliceRoof.debug.failedPlans += 1
		end
		if airborne then
			holdAir(cop)
			if os.clock() - (cop.onRoof.since or os.clock()) > F.DownTimeout then
				PoliceRoof.debug.stranded += 1
				log(("cop %d stuck in the air: fades"):format(cop.id))
				cop.onRoof = nil
				api.despawn(cop, "roof stranded")
			end
			return true
		end
		if cop.onRoof then
			return roofDrive(cop, player, speeds) -- (on another roof; wait for a way over)
		end
		-- the rest wait on the road below the player
		local ok, under = pcall(RN.nearestOnRoad, st.pos)
		if ok and typeof(under) == "Vector3" then
			local spot = under + UP * ROAD_TOP
			if flat(spot - cop.chassis.Position).Magnitude < 40 then
				cop.aim = nil
				cop.useRoute = false
				cop.progressAt = now
			else
				api.setRoute(cop, spot, api.topOf(cop) * 0.7)
			end
			return true
		end
		return false
	end
	-- the player is not on a roof (any more)
	if cop.onRoof then
		if targetFlying then
			cop.onRoof = nil -- PoliceService's flying pursuit takes it from here
			return false
		end
		local body = api.bodyOf(player)
		if not body then
			return false
		end
		cop.roofDownSince = cop.roofDownSince or now
		if now >= (cop.roofRetryAt or 0) then
			syncFilter()
			local tpos = body.Position
			local toward = flat(cop.chassis.Position - tpos)
			local probe = tpos + (if toward.Magnitude > 1 then toward.Unit * 20 else Vector3.zero)
			if toward.Magnitude > 1 then
				-- each cop its own side, so two coming down don't pick the same spot
				probe += toward.Unit:Cross(UP) * 14 * (cop.flank or 1)
			end
			local ok, road = pcall(RN.nearestOnRoad, probe)
			local land: Vector3? = nil
			-- (a road a long way from them is no way down to them: the ground beside them)
			if ok and typeof(road) == "Vector3" and flat(road - tpos).Magnitude <= REACH.Stay then
				land = validLand(road, road.Y + ROAD_TOP, road - cop.chassis.Position) or pickLand(road, road.Y + ROAD_TOP, cop.chassis.Position)
			end
			if not land then
				local g = workspace:Raycast(tpos + UP, Vector3.new(0, -12, 0), api.rayParams)
				if g then
					land = pickLand(tpos, g.Position.Y, cop.chassis.Position) or pickGround(cop, tpos, g.Position.Y, cop.chassis.Position)
				end
			end
			local plan = land and planFlight(cop, land, "down", speeds)
			if plan then
				cop.air = plan
				cop.roofDownSince = nil
				PoliceRoof.debug.down += 1
				log(("cop %d flies down to (%.0f, %.0f, %.0f)"):format(cop.id, land.X, land.Y, land.Z))
				return stepAir(cop)
			end
			cop.roofRetryAt = now + F.RetryAfter
			PoliceRoof.debug.failedPlans += 1
		end
		if now - cop.roofDownSince > F.DownTimeout then
			PoliceRoof.debug.stranded += 1
			log(("cop %d stranded on a roof: fades"):format(cop.id))
			cop.onRoof = nil
			api.despawn(cop, "roof stranded")
			return true
		end
		if cop.onRoof.airborne then
			holdAir(cop)
			return true
		end
		-- wait on the roof (brake), facing the player
		cop.aim = body.Position
		cop.aimSpeed = 0
		cop.roofCareful = true
		cop.useRoute = false
		cop.progressAt = now
		return true
	end
	cop.roofDownSince = nil
	return false
end

-- A cop held for an arrest (PoliceService think) that is in the air: finish the flight / keep
-- hovering instead of dropping. true = handled.
function PoliceRoof.holdInAir(cop: any): boolean
	if cop.air then
		if not stepAir(cop) then
			return false
		end
		return true
	end
	if cop.onRoof and cop.onRoof.airborne then
		holdAir(cop)
		return true
	end
	return false
end

function PoliceRoof.init(a: any)
	api = a
	syncFilter()
end

-- Studio checks (edit-mode coverage sweeps, play tests)
PoliceRoof._test = {
	validLand = function(c: Vector3, y: number, dir: Vector3?)
		return validLand(c, y, dir)
	end,
	pickLand = function(center: Vector3, y: number, from: Vector3)
		return pickLand(center, y, from)
	end,
	planFlight = function(cop: any, land: Vector3, kind: string, speeds: any)
		return planFlight(cop, land, kind, speeds)
	end,
	hoverPoint = function(st: any, from: Vector3, turn: number?)
		return hoverPoint(st, from, turn)
	end,
	sync = function()
		syncFilter()
	end,
}

return PoliceRoof
