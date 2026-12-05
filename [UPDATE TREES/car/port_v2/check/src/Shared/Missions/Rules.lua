--!strict
-- Missions.Rules (heist copy, MISSION agent): every number of the mission rules and every formula derived from them,
-- in one place. MissionService judges with these, MissionController predicts with the same calls, MissionHud and
-- TALK display from them. Pure functions; nothing happens on require.
--
-- Positions: a "body" is what the server tracks for a player: the car's PrimaryPart while they sit in their car
-- (driver or passenger), else the character's HumanoidRootPart. A spot's position is Places.Spots[id].cf.Position.
local Config = require(script.Parent:WaitForChild("Config"))

local Rules = {}

-- Talking to a person: the body within this many studs of their spot (3D). A car's centre sits ~9 studs from its
-- nose, so the car range is larger. The server allows Slack more (it sees a moving player ~0.1-0.2 s late).
-- MissionService puts the CAR range on every talk prompt; MissionController lowers it to the FOOT range on this
-- client while you are on foot (a prompt is judged on the client).
Rules.Talk = { Foot = 10, Car = 24, Slack = 6 }

-- Picking up a token: the body's path (a swept segment between two samples) passes within this of its centre.
-- A token is drawn ~5 studs across; a car is ~17 long, so its centre passes ~8 from a token its nose touches.
Rules.Pickup = { Foot = 6, Car = 11 }

-- Rings: the path crosses the ring's plane inside its inner radius (+ Slack). Courses give ringRadius (studs);
-- Default when they don't. Only the NEXT ring counts: a ring passed out of order does nothing.
Rules.Ring = { Default = 14, Slack = 2 }

-- Zones and finish boxes: the path touches the box grown by Pad on every side.
Rules.Zone = { Pad = 2 }

-- The server's judge: Hz samples a second, only for players with an active mission. A sample further than
-- MaxSpeed x dt from the last one is a teleport (call car, to road, respawn, an exploit): that segment counts for
-- nothing (no pickups along it), the next one starts from the new place. The Roadster tops out near 250 studs/s
-- with BOOST; falls from the sky deck reach ~200; 450 leaves room for both plus server hitches.
Rules.Judge = { Hz = 10, MaxSpeed = 450, MaxGap = 1.0 } -- MaxGap: a sample older than this (s) is not swept from

-- An offer from a talk can be accepted for this long (s); MissionAccept also re-checks range to the giver.
-- Chained: extra s for an offer that rides on an arrive / thanks (one conversation: both convos' lines play first)
Rules.Offer = { Expire = 120, Chained = 120 }

-- After a clear, talking to the giver within Window s plays their `done` lines (then their hello / next offer).
Rules.Done = { Window = 300 }

-- Repeats: Config.Repeat (share 0.25 of the first reward, once per cooldown 600 s per mission, os.time, saved).
Rules.Repeat = Config.Repeat

-- Falling off a sky run (2026-11-06, the user: "if you fall off it should teleport you back"). Runs with pads:
-- Places.Courses[id].pads (while that course's mission is active) and Places.Climbs[id].pads (while one of its
-- `missions` is active). A pad = { cf = top centre (Y = the top, LookVector = the way on), size = (w, 0, l) }.
--   * Standing on a pad: the body over its footprint (+ Pad on each side) and 0 .. Stand studs above its top.
--     The checkpoint = the furthest pad of the list stood on this run (it only moves forward). Nothing happens
--     until the first one is stood on (accepting a course on the ground never sends anyone up), and a climb's first
--     pad (the ground it starts from) doesn't count.
--   * Fallen: more than Drop under BOTH the checkpoint's top and the next objective's bottom (a ring: its centre
--     - radius - Margin, the lower of the next ring and the last one passed; a token: its centre - Margin, the lower
--     of the next one and the last one got; the finish box's bottom; a climb has none), or the body
--     within Ground studs over something that isn't one of the run's pads at least GroundDrop under both of them.
--     Only within Leash flat studs of the run (its pads and objectives): someone who flew off elsewhere is left be.
--   * Then: the screen fades to black (FadeOut), the server puts the car (or the character) on the checkpoint pad,
--     standing still, facing on, and the screen fades back (Hold, then FadeIn). Tokens / rings got stay got, the
--     clock keeps running. Not while cuffed / arrested, at a person's spot (a talk), or as a passenger.
--     Cooldown s after a respawn before the next one can start.
--   * Any-order runs (AnyOrder below, or a course's own `padOrder = "last"` in Places; 2026-11-06, the user: "Yes,
--     ease them" for FIRST FLIGHT, HARBOUR HOPS and CRUSHER, whose tokens can be taken in any order): the checkpoint
--     is the LAST pad stood on (whichever way round the run is flown), not the furthest in list order. The next
--     objective there is the nearest token not got yet (flat), not the first in list order. Every other run keeps the
--     furthest pad, forward only (SKYLINE, CLOUD RINGS, the climb to NOVA).
--   * A pad marked `ground` (a map surface the run starts from: a ramp's foot, a yard floor, a jetty) never arms the
--     run; once a real pad has been stood on it can be the checkpoint like any other (an any-order run).
--   * Water: once armed, the body in terrain water (a ray down from above it hitting water, or its 4-stud voxel cell,
--     or the one under the car's wheels, at least half water: a car sinking fast past the surface too) is a fall at
--     once, WaterCooldown s after a respawn at the earliest: the car is back on its pad (FadeOut + 0.05 s later) well
--     before VehicleService's own sea return (1.5 s in the water) or TELEPORT TO ROAD (2 s) can take it to the road.
Rules.Fall = {
	Drop = 20, Margin = 4, Ground = 6, GroundDrop = 6, Pad = 2, Stand = 6, Leash = 300,
	FadeOut = 0.25, Hold = 0.12, FadeIn = 0.45, Cooldown = 1.5, Retry = 0.4,
	WaterCooldown = 0.5, WaterProbe = 2.5,
	AnyOrder = { course_firstflight = true, course_harbour = true, course_yard = true },
}

-- Chase quests (Config `chase`, Missions.ChaseRules: the cops and the ESCAPE count): the chase starts StartDelay s
-- after MissionAccept (the offer talk zooming back out), and is retried each judge tick until ChaseService takes it
-- (a cooldown after an earlier chase); Retry s at most. A DELIVER to a person ends the chase on arriving at them:
-- the body within the server's talk range of their spot and no more than ArriveBelow under it (then the talk plays
-- the `arrive` lines; the time limit stops there). PowerEvery: s between looks at the car's power (ChaseRules.power).
Rules.Chase = { StartDelay = 0.6, Retry = 20, ArriveBelow = 3, PowerEvery = 5 }

-- Client feel: a token hidden by prediction comes back if the server hasn't confirmed it within this (s).
-- ApproachFlat / ApproachUp: an approach course's ping (SKYLINE: on the tower) moves on to the first token once the
-- player is this close to the approach, flat and in height (MapPing's arrival box, 40 / 30, and a little more: the
-- ping moves on wherever MapPing's own arrival clears the approach).
Rules.Client = { PredictHold = 2.5, DrawWithin = 1400, RingsAhead = 3, ApproachFlat = 42, ApproachUp = 32 }

---------------------------------------------------------------------------------------------------------------------
-- Talk / pickup ranges
---------------------------------------------------------------------------------------------------------------------
function Rules.talkRange(inCar: boolean, server: boolean?): number
	return (if inCar then Rules.Talk.Car else Rules.Talk.Foot) + (if server then Rules.Talk.Slack else 0)
end

function Rules.inTalkRange(spot: Vector3, body: Vector3, inCar: boolean, server: boolean?): boolean
	return (body - spot).Magnitude <= Rules.talkRange(inCar, server)
end

function Rules.pickupRadius(inCar: boolean): number
	return if inCar then Rules.Pickup.Car else Rules.Pickup.Foot
end

function Rules.ringRadius(course: any): number
	local r = course and tonumber(course.ringRadius)
	return (if r and r > 0 then r else Rules.Ring.Default) + Rules.Ring.Slack
end

---------------------------------------------------------------------------------------------------------------------
-- Swept tests (segment a -> b between two samples)
---------------------------------------------------------------------------------------------------------------------
function Rules.segPointDist(a: Vector3, b: Vector3, p: Vector3): number
	local ab = b - a
	local len2 = ab:Dot(ab)
	if len2 < 1e-6 then
		return (p - a).Magnitude
	end
	local t = math.clamp((p - a):Dot(ab) / len2, 0, 1)
	return (p - (a + ab * t)).Magnitude
end

function Rules.segHitsPoint(a: Vector3, b: Vector3, p: Vector3, r: number): boolean
	return Rules.segPointDist(a, b, p) <= r
end

-- The ring at points[i]: centred there, its plane facing the next point (the last ring faces away from the one before).
function Rules.ringFrame(points: { Vector3 }, i: number): CFrame
	local p = points[i]
	local dir: Vector3
	if points[i + 1] then
		dir = points[i + 1] - p
	elseif points[i - 1] then
		dir = p - points[i - 1]
	else
		dir = Vector3.new(0, 0, -1)
	end
	if dir.Magnitude < 1e-3 then
		dir = Vector3.new(0, 0, -1)
	end
	return CFrame.lookAt(p, p + dir.Unit)
end

-- Does the path cross the ring's plane inside radius r? (either direction)
function Rules.segCrossesRing(a: Vector3, b: Vector3, ring: CFrame, r: number): boolean
	local n = ring.LookVector
	local c = ring.Position
	local da, db = (a - c):Dot(n), (b - c):Dot(n)
	if (da > 0 and db > 0) or (da < 0 and db < 0) then
		return false
	end
	if da == db then -- moving inside the plane (or standing in it)
		return (a - c).Magnitude <= r or (b - c).Magnitude <= r
	end
	local t = da / (da - db)
	local hit = a + (b - a) * t
	return (hit - c).Magnitude <= r
end

-- Does the path touch the box (cf, size) grown by pad? Slab test in the box's own space.
function Rules.segHitsBox(a: Vector3, b: Vector3, cf: CFrame, size: Vector3, pad: number?): boolean
	local g = pad or Rules.Zone.Pad
	local half = size / 2 + Vector3.new(g, g, g)
	local la, lb = cf:PointToObjectSpace(a), cf:PointToObjectSpace(b)
	local d = lb - la
	local t0, t1 = 0, 1
	for _, axis in { "X", "Y", "Z" } do
		local s = (la :: any)[axis] :: number
		local v = (d :: any)[axis] :: number
		local h = (half :: any)[axis] :: number
		if math.abs(v) < 1e-9 then
			if s < -h or s > h then
				return false
			end
		else
			local u0, u1 = (-h - s) / v, (h - s) / v
			if u0 > u1 then
				u0, u1 = u1, u0
			end
			t0, t1 = math.max(t0, u0), math.min(t1, u1)
			if t0 > t1 then
				return false
			end
		end
	end
	return true
end

-- A segment the car could have driven: shorter than MaxSpeed x dt (and dt not too long ago).
function Rules.plausible(a: Vector3, b: Vector3, dt: number): boolean
	if dt <= 0 or dt > Rules.Judge.MaxGap then
		return false
	end
	return (b - a).Magnitude <= Rules.Judge.MaxSpeed * dt + 1
end

---------------------------------------------------------------------------------------------------------------------
-- Falls (see Rules.Fall)
---------------------------------------------------------------------------------------------------------------------
-- Is the body standing on this pad? (over its footprint + Pad, 0 .. Stand above its top)
function Rules.onPad(pad: any, pos: Vector3): boolean
	local lp = pad.cf:PointToObjectSpace(pos)
	local f = Rules.Fall
	return math.abs(lp.X) <= pad.size.X / 2 + f.Pad and math.abs(lp.Z) <= pad.size.Z / 2 + f.Pad
		and lp.Y >= -0.5 and lp.Y <= f.Stand
end

-- Is this point (a ray's hit) on a pad's top? (the run's own pads are never "the ground below")
function Rules.onPadTop(pad: any, hit: Vector3): boolean
	local lp = pad.cf:PointToObjectSpace(hit)
	return math.abs(lp.X) <= pad.size.X / 2 + 1 and math.abs(lp.Z) <= pad.size.Z / 2 + 1 and math.abs(lp.Y) <= 2
end

-- The height under which the body has fallen: Drop under both the checkpoint's top and the next objective's bottom
-- (objBottom nil = only the checkpoint).
function Rules.fallLine(cpTop: number, objBottom: number?): number
	return math.min(cpTop, objBottom or math.huge) - Rules.Fall.Drop
end

-- A pad as the ground CFrame a respawn puts the car on: the top centre, facing on, level.
function Rules.padGround(pad: any, offset: Vector3?): CFrame
	local pos = pad.cf.Position
	if offset then
		pos = (pad.cf * CFrame.new(offset)).Position
	end
	local look = pad.cf.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 1e-3 then
		flat = Vector3.new(0, 0, -1)
	end
	return CFrame.lookAt(pos, pos + flat.Unit)
end

---------------------------------------------------------------------------------------------------------------------
-- Rewards, cooldowns, deadlines
---------------------------------------------------------------------------------------------------------------------
-- Seconds until a repeat pays again (0 = ready). lastAt = os.time() of the last clear (nil = never cleared). id = the
-- mission: its own `cooldown` (GETAWAY: 24 h) instead of Repeat.cooldown.
function Rules.cooldownLeft(lastAt: number?, now: number, id: string?): number
	if not lastAt then
		return 0
	end
	local m = if id then Config.Missions[id] else nil
	local cd = if m and type(m.cooldown) == "number" then m.cooldown else Rules.Repeat.cooldown
	return math.max(0, math.ceil(lastAt + cd - now))
end

-- What a clear pays: (amount, first). timesDone = clears before this one.
function Rules.payout(reward: number, timesDone: number): (number, boolean)
	if timesDone <= 0 then
		return math.floor(reward), true
	end
	return math.floor(reward * Rules.Repeat.share + 0.5), false
end

-- Can this mission be accepted now? (ok, reason?) reason = "locked" | "cooldown"
function Rules.canStart(id: string, done: { [string]: number }, last: { [string]: number }, now: number): (boolean, string?)
	local m = Config.Missions[id]
	if not m then
		return false, "unknown"
	end
	if m.after and (done[m.after] or 0) <= 0 then
		return false, "locked"
	end
	if (done[id] or 0) > 0 and Rules.cooldownLeft(last[id], now, id) > 0 then
		return false, "cooldown"
	end
	return true, nil
end

-- People who show up late in the story (Config.People[id].appears = a mission id; THE BOSS from his meeting on, user,
-- 2026-11-06: "the boss should only spawn at the very end of task"): seen, and talked to, only while that mission is
-- active or once it has been cleared; everyone else always. done = the profile's clears, activeId = the active mission.
function Rules.personShown(npc: string, done: { [string]: number }?, activeId: string?): boolean
	local person = Config.People[npc]
	local from = person and person.appears
	if type(from) ~= "string" then
		return true
	end
	return activeId == from or ((done and done[from]) or 0) > 0
end

-- The deadline (workspace:GetServerTimeNow() based) for a mission started at `now`; nil = untimed.
function Rules.deadline(id: string, now: number): number?
	local m = Config.Missions[id]
	return if m and m.time then now + m.time else nil
end

-- How many objectives a mission has with these places (tokens / rings count; talk / reach = 1; + 1 for a finish box).
function Rules.goal(id: string, places: any): number
	local m = Config.Missions[id]
	if not m then
		return 0
	end
	if m.kind == "tokens" or m.kind == "rings" then
		local course = places and places.Courses and places.Courses[m.course]
		local n = if course and course.points then #course.points else 0
		return n + (if course and course.finish then 1 else 0)
	end
	return 1
end

-- A DELIVER's way of finishing: "talk" (a person) or "reach" (a zone); nil for other kinds.
function Rules.deliverBase(id: string): string?
	local m = Config.Missions[id]
	if not m or m.kind ~= "deliver" then
		return nil
	end
	return if m.zone then "reach" else "talk"
end

-- The kind the client draws a mission as (markers, ping, tracker): a DELIVER as its base, else its own.
function Rules.drawKind(id: string): string?
	local m = Config.Missions[id]
	return m and (Rules.deliverBase(id) or m.kind) or nil
end

-- The quest's ping on a course of several hoops / gems (user, play test 2026-11-06: "for the quests where you find
-- muiltiple hoops/gems, etc make it so the ping only goes to the first one then after thats collected keep it gone"):
-- tokens -> the first one in Places order, rings -> ring 1, until ANY token or ring is collected (spent: the client
-- keeps that for the rest of the quest, a fall respawn too). Returns (key, position) or nil; handled = false for the
-- single-target kinds (a person, a zone, a delivery: the client's own rule).
-- approach: a course's Places `approach`, the place to get up to before the course (SKYLINE: ON the tall tower you
-- drive up, the top of its east wall; user, 2026-11-06: "make the ping for the climbing building be on that building
-- you have to climb first then ping the first platform"): pinged first, until approachDone (the client: the run is
-- armed, FlyFloor, or the player is up at it, Client.ApproachFlat / ApproachUp), then the first token / ring like any
-- course. No approach: the first token at once.
function Rules.multiPing(kind: string, points: { Vector3 }, count: number, spent: boolean, approach: Vector3?, approachDone: boolean?): (string?, Vector3?, boolean)
	if kind ~= "tokens" and kind ~= "rings" then
		return nil, nil, false
	end
	if spent or count > 0 then
		return nil, nil, true
	end
	if approach and not approachDone then
		return "approach", approach, true
	end
	local p = points[1]
	if not p then
		return nil, nil, true
	end
	return (if kind == "tokens" then "token:1" else "ring:1"), p, true
end

return Rules
