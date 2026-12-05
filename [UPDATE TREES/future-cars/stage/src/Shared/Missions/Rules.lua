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
-- 2026-11-07 (user: "make the talk radius for npc's bigger"): Foot 10 -> 16, Car 24 -> 36 (x1.5). With the bigger reach two
-- more rules (Rules.talkLevel, used by MissionService's talk check and NpcController's prompt, not by deliveries' arrivals):
-- the body must be at the person's level, from Below under their feet to Above over them (a car's centre / your root sit
-- ~2-3 up), so no prompt through a floor or a deck (KENJI over the parking garage's lower levels and the street, DEX by its
-- level 1, BIG RAY under CRUSHER's step S, HANK over the ravine floor, THEO over the beach under the pier); and never from a
-- GarageZone pad (ROSA: its nearest corner is ~25 from her).
Rules.Talk = { Foot = 16, Car = 36, Slack = 6, Below = 5, Above = 14 }

-- Picking up a token: the body's path (a swept segment between two samples) passes within this of its centre.
-- A token is drawn ~5 studs across; a car is ~17 long, so its centre passes ~8 from a token its nose touches.
Rules.Pickup = { Foot = 6, Car = 11 }

-- Rings: the path crosses the ring's plane inside its inner radius (+ Slack). Courses give ringRadius (studs);
-- Default when they don't. Any ring not passed yet counts, once, in any order; a rings mission's `need` of them (Config;
-- else all of them) completes it (2026-11-07, user: "for the ring quest ->: make it so you have to go through x amount of
-- rings"; until then only the NEXT ring counted and every ring was needed). The ring's plane: Rules.ringFrameAt (a course's
-- own `frames`, Places v18: rings that stand in the world, OPENING NIGHT's; else facing the next point).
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
-- `missions` is active, or, a climb with `people`, while no quest runs and one of them has a quest the player can start
-- now: Rules.offerClimb). A pad = { cf = top centre (Y = the top, LookVector = the way on), size = (w, 0, l) }.
--   * Standing on a pad: the body over its footprint (+ Pad on each side) and 0 .. Stand studs above its top.
--     The checkpoint = the furthest pad of the list stood on this run (it only moves forward). Nothing happens
--     until the first one is stood on (accepting a course on the ground never sends anyone up), and a climb's first
--     pad (the ground it starts from) doesn't count.
--   * Fallen: more than Drop under BOTH the checkpoint's top and the next objective's bottom (a ring: its centre
--     - radius - Margin, the lower of the next ring and the last one passed; a token: its centre - Margin, the lower
--     of the next one and the last one got; the finish box's bottom; a climb has none), or the body
--     within Ground studs over something that isn't one of the run's pads at least GroundDrop under both of them.
--     Only within Leash flat studs of the run (its pads and objectives): someone who flew off elsewhere is left be.
--   * Friendlier (2026-11-07, the user: "checkpoint teleporting thing should be a bit more friendlier", "it just teleports
--     you back if you even go away an inch", "so one wrong drift for example and it ruins your flow"): fallen counts only
--     once the body has stayed fallen for Grace s in a row, and never while it can still get back up by itself: FLY on,
--     BOOST on and climbing (the car's Flying / BoostActive), or rising faster than Rise studs/s (a hop, a bounce; the
--     climb between two checks). GroundDrop 12 (was 6), so a step down onto a roof or ledge a little lower is never a fall;
--     Pad 5 (was 2). Water stays at once (below).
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
--     once (no Grace), WaterCooldown s after a respawn at the earliest: the car is back on its pad (FadeOut + 0.05 s later) well
--     before VehicleService's own sea return (1.5 s in the water) or TELEPORT TO ROAD (2 s) can take it to the road.
Rules.Fall = {
	Drop = 20, Margin = 4, Ground = 6, GroundDrop = 12, Pad = 5, Stand = 6, Leash = 300,
	Grace = 1.75, Rise = 1.5,
	FadeOut = 0.25, Hold = 0.12, FadeIn = 0.45, Cooldown = 1.5, Retry = 0.4,
	WaterCooldown = 0.5, WaterProbe = 2.5,
	AnyOrder = { course_firstflight = true, course_harbour = true, course_yard = true },
}

-- The jets refill at once on sky quests (2026-11-07, the user: "for platforms too when getting a quest to go up platforms,
-- make it so the boost /fly resets instantly when landing. Same with when going through rings/flying quests"). While a
-- quest whose run has checkpoint pads (Rules.runPads: a course's own, or a Climb listing it) or a rings quest is active,
-- MissionService sets the player attribute JetRefill and BOOST and FLY go back to full:
--   * on a landing: the car's wheels down (AChassis/Arcade: 2+ tyres touching) after MinAir s or more in the air, its
--     centre over one of the run's pads (its footprint + Pad on each side, 0 .. Fall.Stand over its top; a roof pad: any
--     part of its roof). The client does it the frame the wheels touch (DriveController asks MissionController's
--     landingRefill), so it is instant;
--   * on each ring passed (Rings) and each fall's respawn onto the checkpoint pad (Respawn): the server
--     (VehicleService:refillJets, Net "JetsRefill").
-- VehicleService's mirror of the meters stays full while JetRefill is set, so it can never fall behind the client's.
Rules.JetRefill = { MinAir = 0.3, Pad = 4, Rings = true, Respawn = true }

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
-- (RingsAhead: unused since rings count in any order, 2026-11-07: every ring not passed yet is drawn)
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

-- The body at the person's level (Rules.Talk.Below / Above, from their spot's feet; the server allows Slack more each way).
function Rules.talkLevel(spot: Vector3, body: Vector3, server: boolean?): boolean
	local dy = body.Y - spot.Y
	local slack = if server then Rules.Talk.Slack else 0
	return dy >= -(Rules.Talk.Below + slack) and dy <= Rules.Talk.Above + slack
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

-- The ring at points[i] of a course that lists its rings' own frames (Places `frames`, v18, 2026-11-07: the Sky Park's
-- rings stand in the world facing where they were built to face): frames[i]; else Rules.ringFrame (facing the next point).
-- MissionService judges and MissionController predicts a pass on this plane.
function Rules.ringFrameAt(points: { Vector3 }, i: number, frames: { CFrame }?): CFrame
	local f = if frames then frames[i] else nil
	if typeof(f) == "CFrame" then
		return f
	end
	return Rules.ringFrame(points, i)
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
-- Is the body standing on this pad? (over its footprint + grow (default Fall.Pad), 0 .. Stand above its top)
function Rules.onPad(pad: any, pos: Vector3, grow: number?): boolean
	local lp = pad.cf:PointToObjectSpace(pos)
	local f = Rules.Fall
	local g = grow or f.Pad
	return math.abs(lp.X) <= pad.size.X / 2 + g and math.abs(lp.Z) <= pad.size.Z / 2 + g
		and lp.Y >= -0.5 and lp.Y <= f.Stand
end

-- Is this point (a ray's hit) on a pad's top? (the run's own pads are never "the ground below"; footprint + Fall.Pad)
function Rules.onPadTop(pad: any, hit: Vector3): boolean
	local lp = pad.cf:PointToObjectSpace(hit)
	local g = Rules.Fall.Pad
	return math.abs(lp.X) <= pad.size.X / 2 + g and math.abs(lp.Z) <= pad.size.Z / 2 + g and math.abs(lp.Y) <= 2
end

-- A mission's run pads (falls, the jets' landing refill): its course's own pads, else the first Climb listing it (a
-- climb's `missions` a list as in Places, or a set as MissionService keeps it); nil = none (MissionService.makeActive
-- picks them the same way).
function Rules.runPads(id: string, places: any): { any }?
	local m = Config.Missions[id]
	if not m or type(places) ~= "table" then
		return nil
	end
	local course = m.course and type(places.Courses) == "table" and places.Courses[m.course]
	if type(course) == "table" and type(course.pads) == "table" and #course.pads > 0 then
		return course.pads
	end
	for _, c in (if type(places.Climbs) == "table" then places.Climbs else {}) :: any do
		local ms = type(c) == "table" and c.missions
		if type(ms) == "table" and (ms[id] == true or table.find(ms, id) ~= nil) and type(c.pads) == "table" and #c.pads > 0 then
			return c.pads
		end
	end
	return nil
end

-- Does this mission refill the jets at once (Rules.JetRefill)? A run with pads, or a rings course.
function Rules.jetRefill(id: string, places: any): boolean
	local m = Config.Missions[id]
	return m ~= nil and (m.kind == "rings" or Rules.runPads(id, places) ~= nil)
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
-- id (optional): a mission marked `fullRepeat` pays the whole reward on every clear (THE BANK JOB, 2026-11-20).
function Rules.payout(reward: number, timesDone: number, id: string?): (number, boolean)
	if timesDone <= 0 then
		return math.floor(reward), true
	end
	local m = if id then Config.Missions[id] else nil
	if m and m.fullRepeat == true then
		return math.floor(reward), false
	end
	return math.floor(reward * Rules.Repeat.share + 0.5), false
end

---------------------------------------------------------------------------------------------------------------------
-- Arcs (2026-11-07, user: "instead of a story mode -> since we have quests in their own arcs -> can we just make each quest
-- player have an exclamation over their head to start an arc -> if players complete every quest/arc -> then the boss spawns
-- and they get the boss quest"): each mission's Config `arc`; an arc's first mission is open from the start, the rest need
-- the one before (`after`, only inside the arc); `unlock = "arcs"` (THE BOSS's GETAWAY) = only once every arc is complete.
-- A cleared mission on its repeat cooldown counts as cleared everywhere here. done = the profile's clears.
---------------------------------------------------------------------------------------------------------------------
-- The arcs, in Config.Order (the order their first missions come in): { { id, missions = { ids in order } }, ... }
local arcList: { any }? = nil
function Rules.arcs(): { any }
	if arcList then
		return arcList
	end
	local list, byId = {}, {}
	for _, id in Config.Order do
		local m = Config.Missions[id]
		local arc = m and m.arc
		if type(arc) == "string" then
			local a = byId[arc]
			if not a then
				a = { id = arc, missions = {} }
				byId[arc] = a
				table.insert(list, a)
			end
			table.insert(a.missions, id)
		end
	end
	arcList = list
	return list
end

-- Is every mission of this arc cleared?
function Rules.arcDone(arc: string, done: { [string]: number }?): boolean
	local d = done or {}
	for _, a in Rules.arcs() do
		if a.id == arc then
			for _, id in a.missions do
				if (d[id] or 0) <= 0 then
					return false
				end
			end
			return true
		end
	end
	return false
end

-- Is every arc complete? (THE BOSS appears, his GETAWAY opens)
function Rules.arcsDone(done: { [string]: number }?): boolean
	local arcs = Rules.arcs()
	if #arcs == 0 then
		return false
	end
	for _, a in arcs do
		if not Rules.arcDone(a.id, done) then
			return false
		end
	end
	return true
end

-- Is this mission open (its arc's mission before it cleared; THE BOSS's: every arc complete)? Cooldowns aside.
-- (2026-11-07, the dock and Sky Park arcs) THE BOSS's GETAWAY once cleared stays open: a player who beat him keeps him and his
-- daily run (5 Pro crates every 24 h) when new arcs come in; the new arcs only hold him back from those who never beat him.
function Rules.unlocked(id: string, done: { [string]: number }?): boolean
	local m = Config.Missions[id]
	if not m then
		return false
	end
	local d = done or {}
	if m.after and (d[m.after] or 0) <= 0 then
		return false
	end
	if m.unlock == "arcs" and (d[id] or 0) <= 0 and not Rules.arcsDone(d) then
		return false
	end
	return true
end

-- Can this mission be accepted now? (ok, reason?) reason = "locked" | "cooldown"
function Rules.canStart(id: string, done: { [string]: number }, last: { [string]: number }, now: number): (boolean, string?)
	local m = Config.Missions[id]
	if not m then
		return false, "unknown"
	end
	if not Rules.unlocked(id, done) then
		return false, "locked"
	end
	if (done[id] or 0) > 0 and Rules.cooldownLeft(last[id], now, id) > 0 then
		return false, "cooldown"
	end
	return true, nil
end

-- People who show up late (Config.People[id].appears): "arcs" = THE BOSS (since 2026-11-07, the user: "if players complete
-- every quest/arc -> then the boss spawns"): here once every arc is complete, and while one of his missions runs or once one is
-- cleared (a player who beat him keeps him); a mission id = only while that mission is active or once it is cleared (the
-- 2026-11-06 rule: "the boss should only spawn at the very end of task"); everyone else always. Seen, built, marked and talked
-- to only then. done = the profile's clears, activeId = the active mission.
function Rules.personShown(npc: string, done: { [string]: number }?, activeId: string?): boolean
	local person = Config.People[npc]
	local from = person and person.appears
	if type(from) ~= "string" then
		return true
	end
	local d = done or {}
	if from == "arcs" then
		if Rules.arcsDone(d) then
			return true
		end
		for _, id in Config.Order do
			local m = Config.Missions[id]
			if m and m.giver == npc and (activeId == id or (d[id] or 0) > 0) then
				return true
			end
		end
		return false
	end
	return activeId == from or (d[from] or 0) > 0
end

-- Can the player start this quest now, as the "!" over its giver (and their colour on the maps) shows it? Not while it runs;
-- open (Rules.unlocked); its giver here (Rules.personShown); never cleared, or, for a mission marked `again` (THE BOSS's
-- GETAWAY), its cooldown over. Other repeats get no "!" (25 %, offered when you talk to the person). readyLeft = s until a
-- repeat of it can start: a function (id) -> s, or a table id -> s (MissionService's "state" `ready`), or nil (none).
function Rules.startable(id: string, done: { [string]: number }?, readyLeft: any, activeId: string?): boolean
	local m = Config.Missions[id]
	if not m or id == activeId then
		return false
	end
	local d = done or {}
	if not Rules.unlocked(id, d) or not Rules.personShown(m.giver, d, activeId) then
		return false
	end
	if (d[id] or 0) <= 0 then
		return true
	end
	if m.again ~= true then
		return false
	end
	local left: any = 0
	if type(readyLeft) == "function" then
		left = readyLeft(id)
	elseif type(readyLeft) == "table" then
		left = readyLeft[id]
	end
	return (tonumber(left) or 0) <= 0
end

-- Who has a quest the player can start now: { [person] = mission id } (per person the first of theirs in Config.Order that
-- Rules.startable allows): the "!" over their heads (NpcController) and their colour on the maps (MinimapPOI), one rule.
function Rules.offers(done: { [string]: number }?, readyLeft: any, activeId: string?): { [string]: string }
	local out = {}
	for _, id in Config.Order do
		local m = Config.Missions[id]
		if m and m.giver and out[m.giver] == nil and Rules.startable(id, done, readyLeft, activeId) then
			out[m.giver] = id
		end
	end
	return out
end

-- A climb armed by an offer (2026-11-07, climbs agent; since the quest arcs no quest takes you up to THE BOSS or SKYE, so the
-- climb to the Sky Deck had nothing to turn it on): a Places climb with `people` is armed while no quest runs and one of its
-- people has a quest the player can start now (their "!": Rules.offers). Armed, its pads work like a quest's run's (falls
-- fade back onto the furthest pad stood on, FlyFloor over it, the jets refill on its pads near it: MissionService climbStep,
-- MissionController landingRefill). The first such climb by id; (nil, nil) = none. (id, the climb)
-- (2026-11-07, the dock arc) pos (the body, optional): two climbs can be armed at once (IRIS's PIER LIGHT and SKYE's THE GALA
-- both on offer): then the one with a pad nearest pos (flat), so the lighthouse's works at the lighthouse and the Sky Deck's
-- there; without pos the first by id, as before.
function Rules.offerClimb(places: any, done: { [string]: number }?, readyLeft: any, activeId: string?, pos: Vector3?): (string?, any?)
	if activeId ~= nil or type(places) ~= "table" or type(places.Climbs) ~= "table" then
		return nil, nil
	end
	local ids = {}
	for id, c in places.Climbs :: any do
		if type(id) == "string" and type(c) == "table" and type(c.people) == "table" and type(c.pads) == "table" and #c.pads > 0 then
			table.insert(ids, id)
		end
	end
	if #ids == 0 then
		return nil, nil
	end
	table.sort(ids)
	local offer = Rules.offers(done, readyLeft, nil)
	local bestId, bestD = nil, math.huge
	for _, id in ids do
		for _, npc in places.Climbs[id].people do
			if offer[npc] then
				if typeof(pos) ~= "Vector3" then
					return id, places.Climbs[id]
				end
				local d = math.huge
				for _, pad in places.Climbs[id].pads do
					if type(pad) == "table" and typeof(pad.cf) == "CFrame" then
						local q = pad.cf.Position
						local dx, dz = q.X - pos.X, q.Z - pos.Z
						d = math.min(d, dx * dx + dz * dz)
					end
				end
				if bestId == nil or d < bestD then
					bestId, bestD = id, d
				end
				break
			end
		end
	end
	if bestId then
		return bestId, places.Climbs[bestId]
	end
	return nil, nil
end

-- The join ping's stop (MissionController puts the ping there when the game opens; a rejoin points where a clear in that
-- session would have): an arc under way (one of its missions cleared, the next not yet): that next mission's giver, the
-- first such arc in Config.Order; else, every arc complete and THE BOSS's GETAWAY never cleared: him; else nil (a fresh
-- player, or nothing under way: the "!" over people's heads and their colour on the map guide). (giver, id).
function Rules.nextStory(done: { [string]: number }?): (string?, string?)
	local d = done or {}
	for _, id in Config.Order do
		local m = Config.Missions[id]
		if m and m.arc and m.after and (d[id] or 0) <= 0 and (d[m.after] or 0) > 0 then
			return m.giver, id
		end
	end
	if Rules.arcsDone(d) then
		for _, id in Config.Order do
			local m = Config.Missions[id]
			if m and m.unlock == "arcs" and (d[id] or 0) <= 0 then
				return m.giver, id
			end
		end
	end
	return nil, nil
end

-- After a clear of doneId (done counting it): the auto-ping's stop: the next mission of its arc if not cleared yet, or, when
-- that clear completed the last arc, THE BOSS's GETAWAY (never cleared yet); nil = none (the arc is over: the "!" guide).
-- (giver, id)
function Rules.nextAfter(doneId: string, done: { [string]: number }?): (string?, string?)
	local d = done or {}
	local m = Config.Missions[doneId]
	if not m then
		return nil, nil
	end
	for _, id in Config.Order do
		local n = Config.Missions[id]
		if n and n.after == doneId and id ~= doneId and (d[id] or 0) <= 0 then
			return n.giver, id
		end
	end
	if m.arc and Rules.arcsDone(d) then
		for _, id in Config.Order do
			local n = Config.Missions[id]
			if n and n.unlock == "arcs" and (d[id] or 0) <= 0 then
				return n.giver, id
			end
		end
	end
	return nil, nil
end

-- The deadline (workspace:GetServerTimeNow() based) for a mission started at `now`; nil = untimed. A quest whose platforms
-- come in with a camera reveal as it is given (Missions/Reveal, 2026-11-14) gets the reveal's seconds on top: its clock starts
-- when the player has the controls back.
local revealOk, RevealMod = pcall(function(): any
	local m = script.Parent:FindFirstChild("Reveal")
	return if m then require(m) else nil
end)
function Rules.deadline(id: string, now: number): number?
	local m = Config.Missions[id]
	if not (m and m.time) then
		return nil
	end
	local extra = if revealOk and type(RevealMod) == "table" then RevealMod.seconds(id) else 0
	return now + m.time + extra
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
		if m.kind == "rings" and type(m.need) == "number" and m.need >= 1 then
			n = math.min(math.floor(m.need), n) -- (any `need` of the rings, Rules.Ring)
		end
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

-- A ping on a person up a climb with `pingVia` (climb_boss: THE BOSS and SKYE on the Sky Deck; 2026-11-07, user: "For the
-- final quest make the ping on the start of the parkour first the building not the floating patform", then "Yes, SKYE too"):
-- where the ping's guide (MapPing's marker, arrow and metres) points instead of the person, worked out from where the body
-- is: on the ground or up the wall, the approach (the top of K's east wall); on the roof or at the approach (Client's box),
-- the first jump (S1, at its token's point, 3 over the deck, as SKYLINE pings it); past the roof (at the roof's level or
-- higher, over or near one of the climb's pads from the roof on, a jump between decks too), the person: nil. The ping
-- itself stays the person (the maps, MapPing's arrival). Near / Up: how close a waypoint must be to the person's spot;
-- Pad: the reach round a pad for "past the roof"; Below: how far under the roof's top still counts as up there.
-- Returns (point or nil, stage "approach" | "jump" | "person" | nil when the waypoint isn't such a person's).
Rules.PingVia = { Near = 30, Up = 20, Pad = 40, Below = 2 }
function Rules.pingVia(places: any, people: any, wp: Vector3, pos: Vector3?): (Vector3?, string?)
	local climbs = places and places.Climbs
	if type(climbs) ~= "table" or type(people) ~= "table" then
		return nil, nil
	end
	local K = Rules.PingVia
	for _, c in climbs do
		local v = c.pingVia
		if type(v) == "table" and c.people and c.pads and typeof(v.approach) == "Vector3" then
			local mine = false
			for _, npc in c.people do
				local person = people[npc]
				local spot = person and places.Spots and places.Spots[person.spot]
				local sp = spot and spot.cf and spot.cf.Position
				if sp and Vector2.new(wp.X - sp.X, wp.Z - sp.Z).Magnitude < K.Near and math.abs(wp.Y - sp.Y) < K.Up then
					mine = true
					break
				end
			end
			if mine then
				local roofI, jumpI = nil, nil
				for i, pad in c.pads do
					if pad.id == v.roof then
						roofI = i
					elseif pad.id == v.jump then
						jumpI = i
					end
				end
				if not roofI or not jumpI then
					return nil, nil
				end
				local roof, jump = c.pads[roofI], c.pads[jumpI]
				local jumpAt = jump.cf.Position + Vector3.new(0, 3, 0)
				local a = v.approach
				if not pos then
					return a, "approach"
				end
				if Rules.onPad(roof, pos) then
					return jumpAt, "jump"
				end
				if Vector2.new(pos.X - a.X, pos.Z - a.Z).Magnitude < Rules.Client.ApproachFlat and math.abs(pos.Y - a.Y) < Rules.Client.ApproachUp then
					return jumpAt, "jump"
				end
				if pos.Y >= roof.cf.Position.Y - K.Below then
					for i = roofI, #c.pads do
						local pad = c.pads[i]
						local lp = pad.cf:PointToObjectSpace(pos)
						if math.abs(lp.X) <= pad.size.X / 2 + K.Pad and math.abs(lp.Z) <= pad.size.Z / 2 + K.Pad then
							return nil, "person"
						end
					end
				end
				return a, "approach"
			end
		end
	end
	return nil, nil
end

return Rules
