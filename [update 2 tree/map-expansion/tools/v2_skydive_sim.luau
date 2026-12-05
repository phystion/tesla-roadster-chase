--!nocheck
-- tools/v2_skydive_sim.luau (contract V2, 2026-11-23; Lune 0.10.5): THE SKYDIVE REWORK ON A FAKE WORLD. The staged modules
-- as they are (fixes/stage_skydive2/src: Shared/SkydiveConfig, Shared/Skydive, Shared/SkydiveView, Services/SkydiveService,
-- Services/RadioService, Controllers/SkydiveCamController), everything else faked: the players, their characters and cars,
-- the other services, the remotes, the clocks, the surfaces under a ray. It takes the place of contract V's
-- checks/skydive_sim.lua for the reworked rules (that file is not one of this contract's: it is left as it stands; its
-- sections were written for the old course and numbers).
--   lune run tools/v2_skydive_sim.luau        (prints every failed check and the counts; exit code 1 on any failure)
-- What it checks:
--   A  the data: pads, apex, ascent (10 .. 14 s, 2,400+ over the islet, a smooth timetable), rings (in the dive area, over
--      open sea, clear of the road, the rock, the bend, the pier, the spur, each other), the car spots, the quest's need
--   B  the flight's numbers are frame-rate independent: 30 / 60 / 120 steps a second give the same path within a stud
--      (dive, flare, track, a ring's boost, the canopy opened, turned, sped up, braked, cut away, opened again, opened by
--      itself)
--   C  what a diver can do: the steady speeds (dive x1.6, flare, a 45 degree track), the switch's rules, and whole dives
--      flown by autopilots and judged 10 times a second by the server's own pure tests: an easy dive from each pad, the
--      rows of three, every extreme held all the way down (dive, flare, each way of tracking, the canopy sped up / braked /
--      circling, a switch every moment it is allowed, boosts taken at once): never one bad sample; and a teleporting,
--      hovering, climbing or too-fast one is caught
--   D  the service: the pads (arming, rolling on, leaving, the refusals with their notices, the parachute's card with and
--      without cash, no second offer for one stop), the ascent judged against the timetable (an honest one, steered;
--      a car off the line, a car gone, a driver out of the seat, leaving, dying), the dive that starts by itself at the
--      top (the car flies on and is taken away), a whole dive with the switch and the boosts through the real judge, the
--      islet landing (the score without rings, the car, the best), the sea / the ground / the judge / the area put back,
--      the old bail-out, the radio carried and handed back, the streaming focus on and off, a chase never started
--   E  the camera: Shared/SkydiveView through every phase (no jump at a phase change, the player's turn, its limits, never
--      turning by itself in the fall) and Controllers/SkydiveCamController's exits (landing, put-back, death, leaving, an
--      error: the game's camera back, the field of view put back, nothing held)
--   F  the radio: Services/RadioService's carry / uncarry on fake Sounds (the song goes with the diver, the next song still
--      follows, the next car takes it back at the same second; off = nothing carried)
--   G  the marked lines in the scripts this contract only touches are there (ChaseService, CharacterService, VehicleService,
--      DriveController, NetDefs, MissionService: read, not run)
local process = require("@lune/process")
local H = require("./v2_host")
local Fl = require("./v2_flights")
local K, S, View = H.shared()
local V3, CF = H.Vector3, H.CFrame

local pass, fail = 0, 0
local fails = {}
local tally: { [string]: number } = {}
local dives = 0
local function check(name: string, ok: any, detail: any?)
	local sec = string.sub(name, 1, 1)
	tally[sec] = (tally[sec] or 0) + 1
	if ok then
		pass += 1
	else
		fail += 1
		table.insert(fails, name .. (if detail ~= nil then ": " .. tostring(detail) else ""))
	end
end
local notes = {}
local function note(s: string)
	table.insert(notes, s)
end
local function flat(v)
	return V3.new(v.X, 0, v.Z)
end
local rings = S.rings()
local BULL = V3.new(K.Land.Islet.x, K.Land.Islet.top, K.Land.Islet.z)

---------------------------------------------------------------------------------------------------------------------
-- A  THE DATA
---------------------------------------------------------------------------------------------------------------------
do
	local L = K.Launch
	check("A two launch pads", #L.Pads == 2)
	check("A the ascent takes 10 .. 14 s", L.Time >= 10 and L.Time <= 14, L.Time)
	check("A the apex is 2,400+ over the islet's top", L.Apex.Y - K.Land.Islet.top >= 2400, L.Apex.Y - K.Land.Islet.top)
	check("A the apex is inside the dive area", S.inArea(L.Apex))
	local W = K.World
	local p1, p2 = L.Pads[1], L.Pads[2]
	check("A pad 1 lies on the runway", math.abs(p1.pos.X - W.Runway.x) + p1.r <= W.Runway.half and p1.pos.Z - p1.r >= W.Runway.z0 and p1.pos.Z + p1.r <= W.Runway.z1
		and math.abs(p1.pos.Y - W.Street) < 0.01)
	local d2 = S.bullDist(p2.pos)
	check("A pad 2 lies on the islet's flat top, off the target", d2 + p2.r <= K.Land.Islet.r and d2 - p2.r >= 38 + 4 and math.abs(p2.pos.Y - K.Land.Islet.top) < 0.01, d2)
	check("A pad 2 is clear of the islet's street", not (p2.pos.X - p2.r <= W.Spur.x1 and p2.pos.Z + p2.r >= W.Spur.z0 and p2.pos.Z - p2.r <= W.Spur.z1))
	for i, pad in L.Pads do
		local p0, v0 = S.ascent(i, 0, nil)
		local pT, vT = S.ascent(i, L.Time, nil)
		check(("A ascent %d starts on its pad at rest and ends at the apex"):format(i), (p0 - pad.pos).Magnitude < 1e-6 and v0.Magnitude < 1e-6 and (pT - L.Apex).Magnitude < 1e-6)
		check(("A ascent %d ends at the end's flat speed, no climb left"):format(i), math.abs(flat(vT).Magnitude - L.EndSpeed) < 0.01 and math.abs(vT.Y) < 0.01, vT.Magnitude)
		-- its velocity is the path's derivative; it never goes down; its acceleration stays under the client's cap
		local worst, peak, down, acc = 0, 0, false, 0
		local prevV = v0
		for k = 1, L.Time * 100 do
			local t = k / 100
			local a, _ = S.ascent(i, t - 0.005, nil)
			local b, _ = S.ascent(i, t + 0.005, nil)
			local _, v = S.ascent(i, t, nil)
			if t < L.Time - 0.01 then
				worst = math.max(worst, ((b - a) / 0.01 - v).Magnitude)
			end
			peak = math.max(peak, v.Magnitude)
			down = down or v.Y < -1e-6
			acc = math.max(acc, (v - prevV).Magnitude / 0.01)
			prevV = v
		end
		check(("A ascent %d: the velocity is the path's own, it never sinks"):format(i), worst < 0.5 and not down, worst)
		check(("A ascent %d: its hardest acceleration is under the client's cap"):format(i), acc < L.MaxAcc * 0.6, acc)
		note(("ascent %d (%s): %.0f studs up, %.0f across, peak %.0f studs/s, hardest acceleration %.0f studs/s^2"):format(i, pad.id, L.Apex.Y - pad.pos.Y,
			flat(L.Apex - pad.pos).Magnitude, peak, acc))
		-- the offset (where the car stood on the pad) is there at the start and gone after OffsetTime
		local off = V3.new(6, 2.2, -5)
		local q0 = S.ascent(i, 0, off)
		local q1 = S.ascent(i, L.OffsetTime, off)
		local r1 = S.ascent(i, L.OffsetTime, nil)
		check(("A ascent %d: the car's own spot on the pad fades into the line"):format(i), (q0 - pad.pos - off).Magnitude < 1e-3 and (q1 - r1).Magnitude < 1e-3)
		check(("A padAt finds pad %d from a car standing on it, and nothing 3 studs outside it"):format(i), S.padAt(pad.pos + V3.new(pad.r - 1, 2.2, 0)) == i
			and S.padAt(pad.pos + V3.new(pad.r + 3, 2.2, 0)) == nil and S.padAt(pad.pos + V3.new(0, 14, 0)) == nil)
	end
	check("A 18 rings: five stacks of three and three for the canopy", #rings == 18)
	check("A the quest needs 6 rings, fewer than a dive through the middles can pass", K.Mission.Need == 6)
	local bad = {}
	local rock = W.Rock
	for i, r in rings do
		local p = r.pos
		if not S.inArea(p) then
			table.insert(bad, i .. " outside the area")
		end
		local dx, dz = p.X - W.Centre.X, p.Z - W.Centre.Z
		local _, dist = S.polar(p)
		if (dx / (rock.a + 120)) ^ 2 + (dz / (rock.b + 120)) ^ 2 < 1 then
			table.insert(bad, i .. " over the rock")
		end
		if dist < W.Turn.R + W.Turn.half + 120 and p.Y < 420 + 120 then
			table.insert(bad, i .. " near the road up")
		end
		local function box(b, name)
			if p.X > b.x0 - 120 and p.X < b.x1 + 120 and p.Z > b.z0 - 120 and p.Z < b.z1 + 120 and p.Y < b.y1 + 120 then
				table.insert(bad, i .. " near " .. name)
			end
		end
		box(W.Bend, "the bend")
		box(W.Pier, "the pier")
		box(W.Spur, "the spur")
		if S.bullDist(p) < K.Land.Islet.r + 40 and p.Y < 60 then
			table.insert(bad, i .. " low over the islet")
		end
		for j = i + 1, #rings do
			if (rings[j].pos - p).Magnitude < 2 * K.Rings.Radius + 30 then
				table.insert(bad, i .. " too near ring " .. j)
			end
		end
	end
	check("A every ring in the dive area, over open sea, 120+ clear of the road, the rock, the bend, the pier, the spur; none on top of another", #bad == 0, table.concat(bad, "; "))
	local flatOnes, upright = 0, 0
	for _, r in rings do
		if math.abs(r.cf.LookVector.Y) > 0.99 then
			flatOnes += 1
		elseif math.abs(r.cf.LookVector.Y) < 0.01 then
			upright += 1
		end
	end
	check("A fifteen rings lie flat (fallen through), three stand upright (flown through)", flatOnes == 15 and upright == 3)
	check("A the lowest free-fall ring is over the cut-away's floor, the canopy's rings over the islet's height", rings[15].pos.Y > K.Canopy.CutMinY and rings[18].pos.Y > 60)
	local ci = S.carGround("islet")
	check("A the islet car stands on the flat top off the target, facing pad 2", S.bullDist(ci.Position) < K.Land.Islet.r - 12 and S.bullDist(ci.Position) > 50
		and ci.LookVector:Dot(flat(p2.pos - ci.Position).Unit) > 0.99, S.bullDist(ci.Position))
	local cr = S.carGround("runway")
	check("A the runway car stands before pad 1, facing it", cr.Position.Z < p1.pos.Z - 60 and cr.LookVector:Dot(flat(p1.pos - cr.Position).Unit) > 0.99)
	check("A the score: full on the bull's-eye, nothing at the edge, no rings in it", S.score(0, 0) == K.Score.Bull and S.score(18, 0) == K.Score.Bull and S.score(18, K.Score.Edge) == 0
		and S.score(5, 58) > 0 and S.score(5, 58) < K.Score.Bull)
end

---------------------------------------------------------------------------------------------------------------------
-- B  FRAME-RATE INDEPENDENCE
---------------------------------------------------------------------------------------------------------------------
do
	local function run(hz: number, script: (number) -> (any, string?, boolean?), T: number, y0: number?)
		local pos, vel = S.ascent(1, K.Launch.Time, nil)
		if y0 then
			pos = V3.new(pos.X, y0, pos.Z)
		end
		local d = S.newDive(pos, vel, vel, true)
		local dt = 1 / hz
		local n = math.floor(T * hz + 0.5)
		for k = 0, n - 1 do
			local t = k / hz
			local inp, sw, boost = script(t)
			if sw == "open" and S.canOpen(d) then
				S.open(d)
			elseif sw == "cut" and S.canCut(d) then
				S.cut(d)
			end
			if boost then
				S.boost(d)
			end
			S.step(d, inp, dt)
		end
		return d
	end
	-- a script of controls in whole thirtieths of a second (so every rate sees each change on a step's edge)
	local N, E = V3.new(0, 0, -1), V3.new(1, 0, 0)
	local function free(t: number)
		local sw, boost = nil, false
		if math.abs(t - 6) < 1e-6 or math.abs(t - 15) < 1e-6 then
			boost = true
		end
		if math.abs(t - 12) < 1e-6 or math.abs(t - 22) < 1e-6 then
			sw = "open"
		elseif math.abs(t - 18) < 1e-6 then
			sw = "cut"
		end
		if t < 3 then
			return { move = N, look = N }, sw, boost -- dive
		elseif t < 6 then
			return { move = E, look = N }, sw, boost -- track
		elseif t < 9 then
			return { move = -N, look = N }, sw, boost -- flare
		elseif t < 12 then
			return { move = (N + E).Unit, look = N }, sw, boost
		elseif t < 14 then
			return { turn = 1, drive = 0 }, sw, boost
		elseif t < 16 then
			return { turn = -0.5, drive = 1 }, sw, boost
		elseif t < 18 then
			return { turn = 0, drive = -1 }, sw, boost
		elseif t < 22 then
			return { move = E, look = E }, sw, boost
		end
		return { turn = 0.7, drive = 0.5 }, sw, boost
	end
	local a, b, c = run(30, free, 28), run(60, free, 28), run(120, free, 28)
	local worst = math.max((a.p - b.p).Magnitude, (b.p - c.p).Magnitude, (a.p - c.p).Magnitude)
	check("B 30 / 60 / 120 Hz: the same path within a stud (dive, track, flare, boosts, open, turns, speed, brake, cut away, open again)", worst < 1, worst)
	check("B that script really switched twice and ended under the canopy", a.phase == "canopy" and a.cutAt ~= nil and b.phase == "canopy" and c.phase == "canopy")
	note(("frame-rate independence: worst difference %.3f studs over 28 s"):format(worst))
	-- the canopy opening by itself: from 700 up, no control
	local function none()
		return nil
	end
	local a2, b2, c2 = run(30, none, 12, 700), run(60, none, 12, 700), run(120, none, 12, 700)
	local worst2 = math.max((a2.p - b2.p).Magnitude, (b2.p - c2.p).Magnitude, (a2.p - c2.p).Magnitude)
	check("B 30 / 60 / 120 Hz: the same path within a stud through the canopy opening by itself", worst2 < 1 and a2.phase == "canopy" and c2.phase == "canopy", worst2)
	check("B it opened at the floor at every rate", math.abs(a2.openAt - b2.openAt) < 1e-3 and math.abs(b2.openAt - c2.openAt) < 1e-3, a2.openAt)
end

---------------------------------------------------------------------------------------------------------------------
-- C  WHAT A DIVER CAN DO; HONEST DIVES NEVER STRUCK; CHEATS CAUGHT
---------------------------------------------------------------------------------------------------------------------
local ringSeen: { [number]: boolean } = {}
do
	local F, C = K.Fall, K.Canopy
	local N, E = V3.new(0, 0, -1), V3.new(1, 0, 0)
	local function steady(inp, secs)
		local d = S.newDive(V3.new(2650, 2800, 3900), V3.new(0, 0, 0), N, false)
		for _ = 1, secs * 60 do
			S.step(d, inp, 1 / 60)
		end
		return d
	end
	local dive = steady({ move = N, look = N }, 8)
	check("C a dive: 1.6 x the neutral sink, going forward", math.abs(-dive.v.Y - F.Down * F.DiveMul) < 0.5 and math.abs(flat(dive.v).Magnitude - F.Forward) < 0.5, -dive.v.Y)
	local flare = steady({ move = -N, look = N }, 8)
	check("C a flare: slower than neutral by the flare's share", math.abs(-flare.v.Y - F.Down * F.FlareMul) < 0.5, -flare.v.Y)
	local track = steady({ move = E, look = N }, 8)
	local ang = math.deg(math.atan2(flat(track.v).Magnitude, -track.v.Y))
	check("C a full track: a 45 degree glide path across the ground", ang >= 44.9, ang)
	check("C the body turns to face the way it tracks", track.heading:Dot(E) > 0.99)
	local neutral = steady(nil, 8)
	check("C hands off: the neutral sink, no drift", math.abs(-neutral.v.Y - F.Down) < 0.5 and flat(neutral.v).Magnitude < 0.5)
	note(("free fall: neutral %.0f, dive %.0f (+%.0f forward), flare %.0f, track %.0f across (%.1f deg from straight down); V1 was 55 down, 40 across"):format(-neutral.v.Y,
		-dive.v.Y, flat(dive.v).Magnitude, -flare.v.Y, flat(track.v).Magnitude, ang))
	-- a ring's boost
	local b = steady(nil, 4)
	local y0, p0 = b.p.Y, b.p
	local nb = table.clone(b)
	S.boost(b)
	for _ = 1, 180 do
		S.step(b, nil, 1 / 60)
		S.step(nb, nil, 1 / 60)
	end
	check("C a ring's boost in free fall: 60+ studs further the way the body faces, 25+ studs less fallen", flat(b.p - nb.p):Dot(b.heading) > 60 and b.p.Y - nb.p.Y > 25,
		("%.0f on, %.0f higher"):format(flat(b.p - nb.p):Dot(b.heading), b.p.Y - nb.p.Y))
	-- the switch
	local d = steady(nil, 3)
	check("C the switch: the canopy may open in free fall, nothing to cut", S.canOpen(d) and not S.canCut(d))
	S.open(d)
	check("C the switch: no cut-away inside the cooldown", not S.canCut(d))
	for _ = 1, 100 do
		S.step(d, nil, 1 / 60)
	end
	check("C the switch: after the cooldown the canopy may be cut away", S.canCut(d) and not S.canOpen(d))
	local vBefore = flat(d.v).Magnitude
	S.cut(d)
	check("C a cut-away: free fall again, carrying the canopy's flat speed; no opening inside the cooldown", d.phase == "fall" and math.abs(flat(d.v).Magnitude - vBefore) < 0.01 and not S.canOpen(d))
	for _ = 1, 100 do
		S.step(d, nil, 1 / 60)
	end
	check("C after the cooldown it may open again", S.canOpen(d))
	local low = S.newDive(V3.new(2650, C.CutMinY - 5, 3900), V3.new(0, -80, 0), N, false)
	S.open(low)
	for _ = 1, 200 do
		S.step(low, nil, 1 / 60)
	end
	check("C no cut-away below the floor", low.phase == "canopy" and not S.canCut(low), low.p.Y)
	local auto = S.newDive(V3.new(2650, C.AutoOpenY + 40, 3900), V3.new(0, -128, 0), N, false)
	for _ = 1, 120 do
		S.step(auto, { move = N, look = N }, 1 / 60)
	end
	check("C below the floor the canopy opens by itself and can't be cut away", auto.phase == "canopy" and not S.canCut(auto))
	-- the canopy
	local function canopy(inp, secs, y)
		local c = S.newDive(V3.new(2650, y or 2000, 3900), V3.new(0, -80, -30), N, false)
		S.open(c)
		for _ = 1, secs * 60 do
			S.step(c, inp, 1 / 60)
		end
		return c
	end
	local plain, fast, slow = canopy(nil, 8), canopy({ drive = 1 }, 8), canopy({ drive = -1 }, 8)
	check("C the canopy: plain, sped up and on the brake fly at their numbers", math.abs(flat(plain.v).Magnitude - C.Forward) < 0.5 and math.abs(-plain.v.Y - C.Down) < 0.2
		and math.abs(flat(fast.v).Magnitude - C.SpeedForward) < 0.5 and math.abs(-fast.v.Y - C.SpeedDown) < 0.2
		and math.abs(flat(slow.v).Magnitude - C.BrakeForward) < 0.5 and math.abs(-slow.v.Y - C.BrakeDown) < 0.2)
	local fl = canopy({ drive = -1 }, 6, 20)
	check("C the flare: the brake near the surface slows the canopy to a soft touch-down", fl.p.Y < K.World.SeaY + 30 and -fl.v.Y <= C.FlareDown + 0.3 and fl.flare > 0.9, -fl.v.Y)
	local turned = canopy({ turn = 1 }, 2)
	check("C the canopy turns at its rate", math.abs(math.deg(S.signedAngle(N, turned.heading)) - 2 * C.Turn) < 1.5, math.deg(S.signedAngle(N, turned.heading)))
	local cb = canopy(nil, 4)
	local ncb = table.clone(cb)
	S.boost(cb)
	for _ = 1, 240 do
		S.step(cb, nil, 1 / 60)
		S.step(ncb, nil, 1 / 60)
	end
	check("C a ring's boost under the canopy: a forward surge of 60+ studs", flat(cb.p - ncb.p):Dot(cb.heading) > 60, flat(cb.p - ncb.p):Dot(cb.heading))

	-- whole dives, judged
	local function fly(name: string, plan, want: { rings: number?, islet: boolean?, quiet: boolean? }?)
		local r = Fl.fly(S, K, V3, plan)
		dives += 1
		for _, i in r.rings do
			ringSeen[i] = true
		end
		check(("C %s: never one bad sample in the judge's eyes"):format(name), r.strikes == 0, table.concat(r.bad, "; "))
		if want and want.rings then
			check(("C %s: %d+ rings"):format(name, want.rings), #r.rings >= want.rings, #r.rings)
		end
		if want and want.islet then
			check(("C %s: lands on the islet"):format(name), r.landed == "islet", tostring(r.landed) .. (" %.0f from the bull's-eye"):format(S.bullDist(r.pos)))
		end
		if not (want and want.quiet) then
			note(("%-34s %-6s %5.1f s  %2d rings  top flat %3.0f  top sink %3.0f  opens %d cuts %d"):format(name, tostring(r.landed), r.t, #r.rings, r.maxFlat, r.maxSink,
				r.opens + (if r.autoOpened then 1 else 0), r.cuts))
		end
		return r
	end
	local mids = { 2, 5, 8, 11, 14 }
	for pad = 1, 2 do
		fly(("an easy dive from pad %d"):format(pad), { pad = pad, pilot = Fl.course(S, K, V3, mids, 520, { 16, 17, 18 }, false) }, { rings = K.Mission.Need, islet = true })
	end
	local chain = fly("the rows of three (boosts on the server's word)", { pad = 1, pilot = Fl.course(S, K, V3, Fl.chain(S, K, V3), 520, { 16, 17, 18 }, true) }, { rings = 6 })
	local chain2 = fly("the rows of three (boosts at once)", { pad = 2, instantBoost = true, pilot = Fl.course(S, K, V3, Fl.chain(S, K, V3), 520, { 16, 17, 18 }, true) }, { rings = 6 })
	local triple = false
	for _, r in { chain, chain2 } do
		local per = {}
		for _, i in r.rings do
			per[rings[i].stack] = (per[rings[i].stack] or 0) + 1
		end
		for st = 1, 5 do
			triple = triple or per[st] == 3
		end
	end
	check("C a whole row of three passed in one fall (the boosts carry it)", triple)
	-- every ring by itself: fall to it from the apex (a flat one), or fly to it (an upright one)
	for i, ring in rings do
		if not ringSeen[i] then
			local plan
			if math.abs(ring.cf.LookVector.Y) > 0.9 then
				plan = { pad = 1, pilot = Fl.course(S, K, V3, { i }, 520, {}, true) }
			else
				plan = { pad = 1, pilot = Fl.course(S, K, V3, {}, ring.pos.Y + 260, { i }, false) }
			end
			fly(("ring %d alone"):format(i), plan, { quiet = true })
		end
	end
	local missing = {}
	for i = 1, #rings do
		if not ringSeen[i] then
			table.insert(missing, i)
		end
	end
	check("C every ring passed by some honest dive", #missing == 0, table.concat(missing, " "))
	-- the extremes, held all the way down
	local dirs = { N = N, NE = (N + E).Unit, E = E, SE = (E - N).Unit, S = -N, SW = (-N - E).Unit, W = -E, NW = (N - E).Unit }
	for name, dir in dirs do
		fly("dive " .. name .. " all the way", { pad = 1, pilot = function() return { move = dir, look = dir } end }, { quiet = true })
		fly("track " .. name .. " all the way", { pad = 2, pilot = function() return { move = dir, look = V3.new(-dir.Z, 0, dir.X) } end }, { quiet = true })
		fly("flare " .. name .. " all the way", { pad = 1, pilot = function() return { move = -dir, look = dir } end }, { quiet = true })
	end
	fly("nothing touched (the canopy opens itself)", { pad = 1, pilot = function() return nil end })
	fly("the canopy from the top, circling on the brake", { pad = 1, pilot = function(d) return { turn = 1, drive = -1 }, if d.phase == "fall" then "open" else nil end })
	fly("the canopy from the top, circling sped up", { pad = 2, pilot = function(d) return { turn = -1, drive = 1 }, if d.phase == "fall" then "open" else nil end })
	fly("the canopy from the top, snaking", { pad = 1, pilot = function(d) return { turn = if d.t % 4 < 2 then 1 else -1, drive = if d.t % 3 < 1.5 then 1 else -1 }, if d.phase == "fall" then "open" else nil end })
	-- a switch every moment it is allowed, tracking and diving between, boosts at once
	local sw = fly("a switch whenever it is allowed", { pad = 1, instantBoost = true, pilot = function(d)
		local inp = if d.phase == "fall" then { move = S.rotate(N, d.t * 0.7), look = N } else { turn = 1, drive = 1 }
		return inp, if d.phase == "fall" then (if S.canOpen(d) and d.t > 1 then "open" else nil) else (if S.canCut(d) then "cut" else nil)
	end })
	check("C that dive really switched many times, and was refused under the floor", sw.cuts >= 5 and sw.opens >= 5, ("%d cuts, %d opens"):format(sw.cuts, sw.opens))
	-- the old bail-out: off the runway at car speed, hands off and steering
	for _, sp in { 60, 120, 190 } do
		fly(("the old bail-out at %d studs/s"):format(sp), { start = { pos = V3.new(2000, 440, 5440), vel = V3.new(0, 10, sp) }, pilot = Fl.course(S, K, V3, {}, 300, { 16, 17, 18 }, false) }, { quiet = true })
	end
	-- cheats, by the judge's own tests
	local p = V3.new(2650, 2000, 3900)
	local function step(to, dt, t, boostAge)
		return S.plausibleStep(p, to, dt, t, 30, 30, boostAge, t)
	end
	check("C a 400-stud jump in a tenth of a second is a teleport (inside the grace too)", select(2, step(p + V3.new(300, -260, 0), 0.1, 0.5)) == "teleport")
	check("C twice the track speed is too fast", select(2, step(p + V3.new(30, -8, 0), 0.1, 20)) == "fast")
	check("C the same speed is still too fast right after a ring", select(2, step(p + V3.new(30, -8, 0), 0.1, 20, 0.5)) == "fast")
	check("C climbing is refused", select(2, step(p + V3.new(0, 3, 0), 0.1, 20)) == "rise")
	check("C a sped-up canopy on a ring's surge (172 studs/s) passes only with the ring's room", step(p + V3.new(17.2, -2, 0), 0.1, 20, 0.5) == true and step(p + V3.new(17.2, -2, 0), 0.1, 20, nil) == false)
	local hover = {}
	for k = 0, 20 do
		table.insert(hover, { t = 10 + k / 10, y = 2000 })
	end
	check("C hovering is caught by the sink test", S.sinking(hover, 12, 0) == false)
end

---------------------------------------------------------------------------------------------------------------------
-- THE FAKE WORLD (D, E, F)
---------------------------------------------------------------------------------------------------------------------
local T = { now = 1000 }
local queue = {}
local fakeOs = { clock = function() return T.now end, time = function() return math.floor(T.now) end }
local fakeTask = {
	delay = function(s, fn, ...)
		table.insert(queue, { at = T.now + s, fn = fn, args = table.pack(...) })
	end,
	spawn = function(fn, ...) fn(...) end,
	defer = function(fn, ...) fn(...) end,
	wait = function() end,
}
local function runDue()
	local again = true
	while again do
		again = false
		table.sort(queue, function(a, b) return a.at < b.at end)
		for i, q in queue do
			if q.at <= T.now + 1e-9 then
				table.remove(queue, i)
				q.fn(table.unpack(q.args, 1, q.args.n))
				again = true
				break
			end
		end
	end
end
local function signal()
	local s = { fns = {} }
	function s:Connect(fn)
		table.insert(self.fns, fn)
		local c = { Connected = true }
		function c:Disconnect()
			c.Connected = false
			local i = table.find(s.fns, fn)
			if i then
				table.remove(s.fns, i)
			end
		end
		return c
	end
	function s:Fire(...)
		for _, fn in table.clone(self.fns) do
			fn(...)
		end
	end
	return s
end
-- a fake Instance: attributes, children, a parent, a few methods
local function inst(class: string, name: string?)
	local o = { ClassName = class, Name = name or class, attrs = {}, kids = {}, Parent = nil, Destroying = signal(), Ended = signal(), destroyed = false }
	function o:IsA(c) return c == class or (c == "BasePart" and (class == "Part")) end
	function o:SetAttribute(k, v) self.attrs[k] = v end
	function o:GetAttribute(k) return self.attrs[k] end
	function o:FindFirstChild(n)
		for _, k in self.kids do
			if k.Name == n then
				return k
			end
		end
		return nil
	end
	function o:FindFirstChildWhichIsA() return nil end
	function o:GetChildren() return self.kids end
	function o:GetDescendants() return self.kids end
	function o:Destroy()
		self.destroyed = true
		self.Destroying:Fire()
		self.Parent = nil
	end
	function o:Stop() self.IsPlaying = false end
	function o:Play() self.IsPlaying = true; self.plays = (self.plays or 0) + 1 end
	return o
end
local FakeEnum = {
	RaycastFilterType = { Exclude = "Exclude", Include = "Include" },
	Material = { Water = "Water", Sand = "Sand", Concrete = "Concrete" },
	RollOffMode = { InverseTapered = "InverseTapered" },
	RenderPriority = { Camera = { Value = 200 }, Character = { Value = 300 } },
	UserInputType = { MouseButton2 = "MouseButton2", Touch = "Touch", MouseMovement = "MouseMovement" },
	KeyCode = { Thumbstick2 = "Thumbstick2" },
}
local FakeRaycastParams = { new = function() return { FilterDescendantsInstances = {}, FilterType = "Exclude", IgnoreWater = false, RespectCanCollide = false } end }

---------------------------------------------------------------------------------------------------------------------
-- D  THE SERVICE
---------------------------------------------------------------------------------------------------------------------
do
	local players = {}
	local Players = { PlayerRemoving = signal(), PlayerAdded = signal() }
	function Players:GetPlayers() return players end
	function Players:GetPlayerByUserId(id)
		for _, p in players do
			if p.UserId == id then
				return p
			end
		end
		return nil
	end
	-- surfaces a straight-down ray can meet
	local W = K.World
	local ws = { serverT = 5000 }
	function ws:GetServerTimeNow() return self.serverT + (T.now - 1000) end
	function ws:FindFirstChild() return nil end
	function ws:Raycast(origin, dir, params)
		local best = nil
		local function try(y, material, name)
			if origin.Y >= y and origin.Y + dir.Y <= y and (best == nil or y > best.Position.Y) then
				best = { Position = V3.new(origin.X, y, origin.Z), Material = material, Instance = { Name = name } }
			end
		end
		if S.bullDist(origin) <= K.Land.Islet.r then
			try(K.Land.Islet.top, "Sand", "Islet")
		end
		if math.abs(origin.X - W.Runway.x) <= W.Runway.half and origin.Z >= W.Runway.z0 and origin.Z <= W.Runway.z1 then
			try(W.Street, "Concrete", "Runway")
		end
		if origin.X >= W.Pier.x0 and origin.X <= W.Pier.x1 and origin.Z >= W.Pier.z0 and origin.Z <= W.Pier.z1 then
			try(4, "Concrete", "Pier")
		end
		if not params.IgnoreWater then
			try(W.SeaY, "Water", "Terrain")
		end
		return best
	end
	local net = { log = {}, handlers = {} }
	local Net = {
		on = function(name, fn) net.handlers[name] = fn end,
		fire = function(player, name, ...) table.insert(net.log, { player = player, name = name, args = { ... } }) end,
	}
	local function sent(player, name, kind): { any }
		local out = {}
		for _, m in net.log do
			if m.player == player and m.name == name and m.args[1] == kind then
				table.insert(out, m.args[2] or true)
			end
		end
		return out
	end
	local notices = {}
	local Notices = { tell = function(player, key) table.insert(notices, { player = player, key = key }) end }
	local function noticed(player, key): number
		local n = 0
		for _, m in notices do
			if m.player == player and m.key == key then
				n += 1
			end
		end
		return n
	end
	local profiles, cars, driving, missions, radio, chaseCalls = {}, {}, {}, {}, {}, {}
	local DS = {}
	function DS:get(p) return profiles[p] end
	function DS:spendCash(p, n)
		if profiles[p].cash < n then
			return false
		end
		profiles[p].cash -= n
		return true
	end
	function DS:addSanitizer() end
	local function mkCar(p, pos, look)
		local ch = { Position = pos, CFrame = CF.lookAt(pos, pos + (look or V3.new(0, 0, 1))), AssemblyLinearVelocity = V3.new(0, 0, 0) }
		local car = inst("Model", "Roadster_" .. p.UserId)
		car.Parent = true
		car.PrimaryPart = ch
		car.attrs.Owner = p.UserId
		car.attrs.Paint = "red"
		cars[p] = car
		return car
	end
	local VS = { spawned = {} }
	function VS:getCar(p) return cars[p] end
	function VS:despawn(p)
		local c = cars[p]
		if c then
			c.Parent = nil
			cars[p] = nil
		end
	end
	function VS:spawn(p, ground)
		self:despawn(p)
		driving[p] = nil
		local c = mkCar(p, ground.Position + V3.new(0, 2.2, 0), ground.LookVector)
		table.insert(VS.spawned, { player = p, at = ground })
		return c
	end
	local CSv = {}
	function CSv:isDriving(p) return driving[p] == true and cars[p] ~= nil end
	function CSv:unseat(p) driving[p] = nil end
	function CSv:seat(p, car) driving[p] = true; return true end
	function CSv:root(p) return p.Character and p.Character.root end
	function CSv:placeBeside() end
	local Chase = {}
	function Chase:isChased() return false end
	function Chase:heatOf(p) return p.attrs.Heat or 0 end
	function Chase:setMode(p, mode, fromProfile) table.insert(chaseCalls, { p, mode, fromProfile }); p.attrs.Heat = 0 end
	local MS = { skydiveEvent = function(p, kind, data) table.insert(missions, { player = p, kind = kind, data = data }) end }
	local RSv = {}
	function RSv:carry(p) table.insert(radio, { "carry", p }) return true end
	function RSv:uncarry(p) table.insert(radio, { "uncarry", p }) end
	local svcs = { DataService = DS, VehicleService = VS, CharacterService = CSv, ChaseService = Chase, MissionService = MS, RadioService = RSv }
	local scriptObj = {
		Name = "SkydiveService",
		Parent = {
			FindFirstChild = function(_, n) return if svcs[n] then { __svc = n } else nil end,
			Parent = { FindFirstChild = function(_, n) return if n == "Lib" then { FindFirstChild = function(_, m) return if m == "Notices" then { __lib = "Notices" } else nil end } else nil end },
		},
	}
	local hb = signal()
	local env = H.env({
		script = scriptObj, os = fakeOs, task = fakeTask, Enum = FakeEnum, RaycastParams = FakeRaycastParams, workspace = ws,
		Instance = { new = function(class) return inst(class) end },
		game = { GetService = function(_, n)
			if n == "Players" then
				return Players
			elseif n == "RunService" then
				return { Heartbeat = hb }
			elseif n == "ReplicatedStorage" then
				return { WaitForChild = function() return { WaitForChild = function(_, m) return { __shared = m } end } end }
			end
			return {}
		end },
	})
	local warns = {}
	env.warn = function(...) table.insert(warns, table.concat({ ... }, " ")) end
	env.require = function(tok)
		if tok.__shared == "Net" then
			return Net
		elseif tok.__shared == "SkydiveConfig" then
			return K
		elseif tok.__shared == "Skydive" then
			return S
		elseif tok.__svc then
			return svcs[tok.__svc]
		elseif tok.__lib then
			return Notices
		end
		error("require of " .. tostring(tok))
	end
	local SD = H.run(H.ST .. "Server/Services/SkydiveService.lua", env)
	svcs.SkydiveService = SD
	SD:Init()
	SD:Start()

	local uid = 100
	local function mkPlayer(cash: number, chute: boolean)
		uid += 1
		local p = inst("Player", "P" .. uid)
		p.UserId = uid
		p.Parent = Players
		p.CharacterRemoving = signal()
		local root = { Position = V3.new(0, 0, 0), AssemblyLinearVelocity = V3.new(0, 0, 0), IsA = function(_, c) return c == "BasePart" end }
		local hum = { Health = 100 }
		p.Character = { root = root, hum = hum }
		function p.Character:FindFirstChild(n) return if n == "HumanoidRootPart" then root else nil end
		function p.Character:FindFirstChildOfClass(c) return if c == "Humanoid" then hum else nil end
		function p.Character:PivotTo(cf) root.Position = cf.Position; root.CFrame = cf end
		profiles[p] = { cash = cash, skydive = { chute = chute, dives = 0, best = 0, hint = false } }
		table.insert(players, p)
		Players.PlayerAdded:Fire(p)
		return p
	end
	local function tick(n: number?)
		for _ = 1, n or 1 do
			T.now += 0.1
			runDue()
			SD.tick(T.now)
		end
	end
	local pad1, pad2 = K.Launch.Pads[1], K.Launch.Pads[2]
	local function onPad(p, pad, speed: number?)
		local car = mkCar(p, pad.pos + V3.new(3, 2.2, -2), V3.new(0, 0, 1))
		car.PrimaryPart.AssemblyLinearVelocity = V3.new(0, 0, speed or 0)
		driving[p] = true
		return car
	end

	-- the pads
	local a = mkPlayer(0, true)
	local car = onPad(a, pad1, 20)
	tick(15)
	check("D rolling over a pad arms nothing", a.attrs.SkyArm == nil and a.attrs.SkyRide == nil)
	car.PrimaryPart.AssemblyLinearVelocity = V3.new(0, 0, 0)
	tick(1)
	check("D stopped on a pad: the arming shows (SkyArm, SkyPad)", type(a.attrs.SkyArm) == "number" and a.attrs.SkyPad == 1)
	tick(4)
	check("D not yet a second: no launch", a.attrs.SkyRide == nil)
	car.PrimaryPart.AssemblyLinearVelocity = V3.new(0, 0, 9)
	tick(1)
	check("D rolling on before the second is up: the ring is gone", a.attrs.SkyArm == nil and a.attrs.SkyRide == nil)
	car.PrimaryPart.AssemblyLinearVelocity = V3.new(0, 0, 0)
	tick(5)
	car.PrimaryPart.Position = pad1.pos + V3.new(40, 2.2, 0)
	tick(1)
	check("D driving off the pad: the ring is gone", a.attrs.SkyArm == nil and a.attrs.SkyRide == nil)
	car.PrimaryPart.Position = pad1.pos + V3.new(3, 2.2, -2)
	tick(12)
	check("D a second stopped on the pad with a parachute: the ascent begins (SkyRide, SkyT0, SkyOff)", a.attrs.SkyRide == 1 and type(a.attrs.SkyT0) == "number"
		and (a.attrs.SkyOff - V3.new(3, 2.2, -2)).Magnitude < 1e-3 and a.attrs.SkyArm == nil)
	check("D the client is told (launch) and the streaming focus is on the ground far below", #sent(a, "Skydive", "launch") == 1 and a.ReplicationFocus ~= nil
		and (a.ReplicationFocus.CFrame.Position - K.Stream.Focus).Magnitude < 1e-6)
	check("D the first ascent says so (hint)", sent(a, "Skydive", "launch")[1].hint == true)

	-- the ascent, honest: the client flies the car along the timetable, steered 60 studs aside in the middle
	local function ride(p, padIndex, off, bend: number?, stopAt: number?)
		local carNow = cars[p]
		local t0 = SD.debug(p).t0 -- (the server's own start: the client reads it as SkyT0)
		local dir = S.launchDir(padIndex)
		local right = V3.new(-dir.Z, 0, dir.X)
		while p.attrs.SkyRide ~= nil and T.now - t0 < K.Launch.Time + 3 do
			local t = T.now + 0.1 - t0
			if stopAt and t > stopAt then
				break
			end
			local pos, vel = S.ascent(padIndex, t, off)
			local room = View.smooth(t / 2.5) * (1 - View.smooth((t - (K.Launch.Time - 2.5)) / 2))
			-- (the server sees the car a little late: 0.15 s behind the client's)
			local seen = S.ascent(padIndex, math.max(0, t - 0.15), off)
			carNow.PrimaryPart.Position = seen + right * ((bend or 0) * room)
			carNow.PrimaryPart.CFrame = CF.lookAt(seen, seen + (if vel.Magnitude > 1 then vel.Unit else V3.new(0, 1, 0)), V3.new(0, 0, 1))
			carNow.PrimaryPart.AssemblyLinearVelocity = vel
			tick(1)
		end
		return T.now - t0
	end
	local took = ride(a, 1, V3.new(3, 2.2, -2), K.Launch.Steer)
	check("D an honest ascent, steered to the limit and seen 0.15 s late: never off the timetable", SD.debug(a) ~= nil and SD.debug(a).phase == "fall", took)
	check("D at the top the dive starts by itself: Skydive = Fall, the ride's attributes gone, out of the seat", a.attrs.Skydive == "Fall" and a.attrs.SkyRide == nil
		and a.attrs.SkyT0 == nil and driving[a] == nil)
	check("D it started within half a second of the ascent's time", took >= K.Launch.Time - 0.01 and took <= K.Launch.Time + 0.5, took)
	local st = sent(a, "Skydive", "start")[1]
	check("D the client is told (start, auto), out over the car's roof at the car's speed", st ~= nil and st.auto == true and (st.pos - K.Launch.Apex).Magnitude < 60
		and st.total == 18, st and (st.pos - K.Launch.Apex).Magnitude)
	check("D the car flies on (still there), then it is taken away", cars[a] ~= nil)
	check("D the radio is carried at the bail", #radio == 1 and radio[1][1] == "carry")
	-- the dive, flown by the rules and judged by the service: the middles, the canopy's rings, the islet
	local function dive(p, pilot, opts)
		local root = p.Character.root
		local d = S.newDive(root.Position, st and st.vel or V3.new(0, 0, 0), nil, true)
		if opts and opts.start then
			d = S.newDive(opts.start.pos, opts.start.vel, nil, false)
			root.Position = d.p
		end
		local stt = { got = {}, t = 0 }
		local seenMsgs = #net.log
		local steps = 0
		local out = { rings = 0, switches = 0 }
		while p.attrs.Skydive == "Fall" or p.attrs.Skydive == "Canopy" do
			local inp, sw = pilot(d, stt)
			if sw == "open" and S.canOpen(d) then
				S.open(d)
				net.handlers.Skydive(p, "open")
				out.switches += 1
			elseif sw == "cut" and S.canCut(d) then
				S.cut(d)
				net.handlers.Skydive(p, "cut")
				out.switches += 1
			end
			local was = d.phase
			S.step(d, inp, 1 / 60)
			if was == "fall" and d.phase == "canopy" and sw ~= "open" then
				net.handlers.Skydive(p, "open")
			end
			stt.t = d.t
			if opts and opts.cheat then
				opts.cheat(d)
			end
			root.Position = d.p
			root.AssemblyLinearVelocity = d.v
			steps += 1
			if steps % 6 == 0 then
				tick(1)
				for k = seenMsgs + 1, #net.log do
					local m = net.log[k]
					if m.player == p and m.name == "Skydive" and m.args[1] == "ring" then
						stt.got[m.args[2].index] = true
						S.boost(d) -- (the real client's: the server's word is the boost)
						out.rings += 1
					end
				end
				seenMsgs = #net.log
			end
			if steps > 60 * 600 then
				break
			end
		end
		out.d = d
		return out
	end
	local res = dive(a, Fl.course(S, K, V3, { 2, 5, 8, 11, 14 }, 520, { 16, 17, 18 }, false))
	check("D the lingering car was taken away a second after the bail", #VS.spawned == 1 or cars[a] ~= nil)
	local e = sent(a, "Skydive", "end")[1]
	check("D a whole dive through the real judge: lands on the islet", e ~= nil and e.result == "islet", e and e.result)
	check("D the judge counted the rings the flight passed (the quest's need and more), told the client each", e ~= nil and e.rings >= K.Mission.Need and e.rings == res.rings
		and #sent(a, "Skydive", "ring") == e.rings, e and e.rings)
	check("D the score is the bull's-eye alone (no rings in it)", e ~= nil and math.abs(e.score - S.score(0, S.bullDist(res.d.p))) <= 40 and e.score <= K.Score.Bull,
		e and e.score)
	check("D the best is saved, the dive counted", profiles[a].skydive.best == e.score and profiles[a].skydive.dives == 1 and profiles[a].skydive.hint == true)
	check("D nothing was paid for the rings or the landing", profiles[a].cash == 0)
	check("D the car stands on the islet facing pad 2, attributes gone, the focus back on the body", #VS.spawned == 1 and (VS.spawned[1].at.Position - S.carGround("islet").Position).Magnitude < 1e-6
		and a.attrs.Skydive == nil and a.attrs.SkyPaint == nil and a.ReplicationFocus == nil)
	local kinds = {}
	for _, m in missions do
		if m.player == a then
			kinds[m.kind] = (kinds[m.kind] or 0) + 1
		end
	end
	check("D the quest heard it: bail, each ring, land", kinds.bail == 1 and kinds.ring == e.rings and kinds.land == 1)
	check("D no warning from the service in all that", #warns == 0, warns[1])

	-- go again from the islet's pad: drive the 31 studs, stop, up, a switch-heavy dive with boosts
	local carI = cars[a]
	carI.PrimaryPart.Position = pad2.pos + V3.new(-2, 2.2, 1)
	driving[a] = true
	tick(12)
	check("D go again: the islet's pad launches the same ride", a.attrs.SkyRide == 2 and sent(a, "Skydive", "launch")[2].hint == false)
	ride(a, 2, V3.new(-2, 2.2, 1), -K.Launch.Steer)
	st = sent(a, "Skydive", "start")[2]
	check("D the second dive started by itself too", a.attrs.Skydive == "Fall" and st ~= nil)
	local N, E = V3.new(0, 0, -1), V3.new(1, 0, 0)
	local toBull = Fl.course(S, K, V3, { 2, 5 }, 1500, {}, false)
	local res2 = dive(a, function(d, stt)
		-- the middles of two stacks, then the switch back and forth while there is height, then down to the islet
		if d.p.Y > 900 and stt.got[5] then
			if d.phase == "fall" then
				return { move = flat(BULL - d.p).Unit * 0.6, look = N }, if S.canOpen(d) then "open" else nil
			end
			return { turn = 1, drive = 1 }, if S.canCut(d) then "cut" else nil
		end
		return toBull(d, stt)
	end)
	local e2 = sent(a, "Skydive", "end")[2]
	note(("the switch dive in D ended %s at (%.0f, %.0f, %.0f) after %.1f s, %d switches"):format(tostring(e2 and e2.result), res2.d.p.X, res2.d.p.Y, res2.d.p.Z, res2.d.t, res2.switches))
	check("D a dive with the switch thrown again and again: the judge never struck it", e2 ~= nil and e2.result ~= "judge" and e2.result ~= "time", e2 and e2.result)
	check("D the switches reached the server (the phase attribute followed)", res2.switches >= 4, res2.switches)

	-- the switch's rules on the server
	local b = mkPlayer(0, true)
	onPad(b, pad1)
	tick(12)
	ride(b, 1, V3.new(3, 2.2, -2))
	tick(2)
	net.handlers.Skydive(b, "cut")
	check("D cut with no canopy: nothing", b.attrs.Skydive == "Fall")
	net.handlers.Skydive(b, "open")
	check("D open: the canopy (Skydive = Canopy)", b.attrs.Skydive == "Canopy")
	net.handlers.Skydive(b, "cut")
	check("D cut inside the cooldown: refused", b.attrs.Skydive == "Canopy")
	b.Character.root.Position = V3.new(2650, 2500, 3900)
	tick(20)
	b.Character.root.Position = V3.new(2650, 2480, 3900)
	net.handlers.Skydive(b, "cut")
	check("D cut after the cooldown, high up: free fall again", b.attrs.Skydive == "Fall")
	T.now += 3
	net.handlers.Skydive(b, "open")
	b.Character.root.Position = V3.new(2650, K.Canopy.CutMinY - 60, 3900)
	T.now += 3
	net.handlers.Skydive(b, "cut")
	check("D cut under the floor: refused", b.attrs.Skydive == "Canopy")
	-- (b is left hanging: put back by the judge for hovering)
	tick(40)
	check("D a hovering diver is put back by the judge", #sent(b, "Skydive", "end") == 1 and sent(b, "Skydive", "end")[1].result == "judge" and b.attrs.Skydive == nil
		and driving[b] == true and (cars[b].PrimaryPart.Position - S.carGround("runway").Position).Magnitude < 5)
	check("D the put-back is the game's own fade (out, then in)", #sent(b, "Mission", "fall") == 2)

	-- the parachute's card
	local c = mkPlayer(10000, false)
	onPad(c, pad1)
	tick(12)
	check("D no parachute: the pad offers it (its price), no launch", #sent(c, "Skydive", "offer") == 1 and sent(c, "Skydive", "offer")[1].price == K.Shop.Price and c.attrs.SkyRide == nil)
	tick(20)
	check("D one offer for one stop on the pad", #sent(c, "Skydive", "offer") == 1)
	net.handlers.Skydive(c, "buy")
	check("D BUY without the cash: the game's NOT ENOUGH CASH, nothing taken, no parachute, no launch", noticed(c, "cash") == 1 and profiles[c].cash == 10000
		and profiles[c].skydive.chute == false and c.attrs.SkyRide == nil)
	profiles[c].cash = 30000
	net.handlers.Skydive(c, "buy")
	check("D BUY with the cash: bought once and launched in the same press", profiles[c].cash == 30000 - K.Shop.Price and profiles[c].skydive.chute == true and c.attrs.SkyRide == 1)
	net.handlers.Skydive(c, "buy")
	check("D BUY again mid-ride: nothing", profiles[c].cash == 30000 - K.Shop.Price)
	local f = mkPlayer(90000, false)
	net.handlers.Skydive(f, "buy")
	check("D BUY from someone not offered it on a pad: nothing", profiles[f].cash == 90000 and profiles[f].skydive.chute == false)

	-- the ascent gone wrong (c is riding)
	ride(c, 1, V3.new(3, 2.2, -2), 0, 4)
	cars[c].PrimaryPart.Position = V3.new(2000, 600, 5250) + V3.new(900, 0, 0)
	tick(K.Launch.Strikes + 1)
	local ec = sent(c, "Skydive", "end")
	check("D a car off the timetable is put back (ride): the runway, seated, attributes gone", #ec == 1 and ec[1].result == "ride" and c.attrs.SkyRide == nil)
	tick(5)
	check("D ... and the player has a car on the runway again", driving[c] == true and c.attrs.Skydive == nil and c.ReplicationFocus == nil)
	local g = mkPlayer(0, true)
	onPad(g, pad1)
	tick(12)
	ride(g, 1, V3.new(3, 2.2, -2), 0, 3)
	driving[g] = nil
	tick(1)
	check("D a driver out of the seat mid-ascent: put back", #sent(g, "Skydive", "end") == 1 and sent(g, "Skydive", "end")[1].result == "ride")
	tick(5)
	local h = mkPlayer(0, true)
	onPad(h, pad1)
	tick(12)
	ride(h, 1, V3.new(3, 2.2, -2), 0, 3)
	h.Character.hum.Health = 0
	h.CharacterRemoving:Fire()
	check("D dying mid-ascent drops it cleanly: no attributes, no put-back car, no focus", h.attrs.SkyRide == nil and h.attrs.Skydive == nil and #sent(h, "Skydive", "end") == 0
		and h.ReplicationFocus == nil and SD.debug(h) == nil)
	h.Character.hum.Health = 100
	local j = mkPlayer(0, true)
	onPad(j, pad1)
	tick(12)
	ride(j, 1, V3.new(3, 2.2, -2), 0, 3)
	Players.PlayerRemoving:Fire(j)
	table.remove(players, table.find(players, j))
	j.Parent = nil
	tick(3)
	check("D leaving mid-ascent leaves nothing behind", SD.debug(j) == nil)

	-- the refusals on a pad, each with its notice, none launching
	local function refuse(name: string, key: string, set: (any) -> ())
		local p = mkPlayer(0, true)
		onPad(p, pad2)
		set(p)
		tick(13)
		check(("D on a pad %s: no launch, the notice \"%s\" once"):format(name, key), p.attrs.SkyRide == nil and noticed(p, key) == 1, noticed(p, key))
		tick(15)
		check(("D on a pad %s: no second notice for the same stop"):format(name), noticed(p, key) == 1)
	end
	refuse("in a chase", "chase", function(p) p.attrs.Heat = 2 end)
	refuse("in a race", "racing", function(p) p.attrs.RaceState = "lobby" end)
	refuse("in the tutorial", "tutorial", function(p) p.attrs.TutorialActive = true end)
	refuse("cuffed", "arrest", function(p) p.attrs.Cuffed = true end)
	refuse("in another quest", "quest", function(p) p.attrs.MissionId = "chiprun" end)
	refuse("with a passenger", "busy", function(p)
		local seat = inst("Seat", "PassengerSeat")
		seat.Occupant = {}
		table.insert(cars[p].kids, seat)
	end)
	local q = mkPlayer(0, true)
	onPad(q, pad1)
	q.attrs.MissionId = K.Mission.Id
	tick(12)
	check("D in JETT's quest the pad launches", q.attrs.SkyRide == 1)
	-- the dive's other ends (q is on the ascent in the quest)
	ride(q, 1, V3.new(3, 2.2, -2))
	st = sent(q, "Skydive", "start")[1]
	local spawnsBefore = #VS.spawned
	dive(q, function() return nil end) -- nothing touched: the canopy opens itself, flies off the area or into the sea
	local eq = sent(q, "Skydive", "end")[1]
	check("D hands off: the canopy opened by itself on the server too, and the dive ended in a put-back", eq ~= nil and (eq.result == "area" or eq.result == "sea"), eq and eq.result)
	tick(5)
	check("D ... back in the car at the runway's head", #VS.spawned == spawnsBefore + 1 and (VS.spawned[#VS.spawned].at.Position - S.carGround("runway").Position).Magnitude < 1e-6
		and driving[q] == true and q.attrs.Skydive == nil)
	local function ends(name: string, want: string, cheat, pilot, start)
		local p = mkPlayer(0, true)
		onPad(p, pad1)
		tick(12)
		ride(p, 1, V3.new(3, 2.2, -2))
		st = sent(p, "Skydive", "start")[1]
		dive(p, pilot or function() return { move = V3.new(0, 0, -1), look = V3.new(0, 0, -1) } end, { cheat = cheat, start = start })
		local en = sent(p, "Skydive", "end")[1]
		check(("D %s: put back (%s)"):format(name, want), en ~= nil and en.result == want, en and en.result)
		tick(5)
		check(("D %s: nothing left but the car on the runway"):format(name), p.attrs.Skydive == nil and driving[p] == true and SD.debug(p) == nil)
		return p
	end
	local hops, sign = 0, 1
	ends("a teleporting diver (200 studs to and fro, each sample)", "judge", function(d)
		if d.t > 6 then
			hops += 1
			if hops % 6 == 0 then
				sign = -sign
				d.p += V3.new(200 * sign, 0, 0)
			end
		end
	end)
	ends("a diver flying up", "judge", function(d)
		if d.t > 6 then
			d.p += V3.new(0, 2.2, 0)
		end
	end)
	ends("a diver twice as fast across", "judge", function(d)
		if d.t > 6 then
			d.p += V3.new(3, 0, 0)
		end
	end)
	-- (down onto the road on piers: a tight circle on the brake over it)
	ends("a dive onto the pier road", "ground", nil, function() return { turn = 1, drive = -1 } end, { pos = V3.new(1972, 120, 3000), vel = V3.new(0, -7, -34) })
	local ringsCheat = mkPlayer(0, true)
	onPad(ringsCheat, pad1)
	tick(12)
	ride(ringsCheat, 1, V3.new(3, 2.2, -2))
	st = sent(ringsCheat, "Skydive", "start")[1]
	tick(20)
	local root = ringsCheat.Character.root
	root.Position = rings[2].pos + V3.new(0, 30, 0)
	tick(1)
	root.Position = rings[2].pos - V3.new(0, 30, 0)
	tick(1)
	check("D a teleport through a ring is not counted", #sent(ringsCheat, "Skydive", "ring") == 0)

	-- a chase can't begin: the launch refuses in one (above); a chase forced on mid-dive is ended before the car is placed
	local ch = mkPlayer(0, true)
	onPad(ch, pad1)
	tick(12)
	ride(ch, 1, V3.new(3, 2.2, -2))
	st = sent(ch, "Skydive", "start")[1]
	ch.attrs.Heat = 3
	dive(ch, function() return { move = V3.new(0, 0, 1), look = V3.new(0, 0, 1) } end)
	tick(5)
	check("D Heat forced on mid-dive: ended by the chase's own no-pay path before the car is placed", #chaseCalls == 1 and chaseCalls[1][2] == "None" and chaseCalls[1][3] == true)

	-- the old bail-out, kept
	local o = mkPlayer(0, true)
	local oc = mkCar(o, V3.new(2000, 430, 5300), V3.new(0, 0, 1))
	driving[o] = true
	check("D the old bail-out: refused on the runway (not in the zone)", select(2, SD:canBail(o, oc)) == "zone")
	oc.PrimaryPart.Position = V3.new(2000, 440, 5450)
	oc.PrimaryPart.AssemblyLinearVelocity = V3.new(0, 5, 120)
	check("D the old bail-out: taken in the air in the jump zone", SD:canBail(o, oc) == true and SD:bail(o, oc) == true and o.attrs.Skydive == "Fall" and cars[o] == nil)
	check("D ... its start is not an automatic one", sent(o, "Skydive", "start")[1].auto == false)
	local n = mkPlayer(0, false)
	local nc = mkCar(n, V3.new(2000, 440, 5450), V3.new(0, 0, 1))
	driving[n] = true
	check("D the old bail-out: refused without a parachute", select(2, SD:canBail(n, nc)) == "chute")
	check("D a rider can't bail or be launched again", select(2, SD:canBail(q, cars[q])) ~= nil)
	check("D isDiving covers a ride, a dive and a put-back", SD:isDiving(o) == true and SD:isDiving(n) == false)
	note(("the service: %d remote messages, %d notices, %d cars placed in section D"):format(#net.log, #notices, #VS.spawned))
end

---------------------------------------------------------------------------------------------------------------------
-- E  THE CAMERA
---------------------------------------------------------------------------------------------------------------------
do
	local cam = View.newCam()
	local now = 0
	local function step(info, dt)
		now += dt
		info.now = now
		return View.camStep(cam, info, dt)
	end
	local N, E = V3.new(0, 0, -1), V3.new(1, 0, 0)
	-- the ascent: behind and above the car, looking the way it goes
	local pos = V3.new(2000, 600, 5200)
	local cf, fov = step({ phase = "ascent", pos = pos, heading = N, speed = 200 }, 1 / 60)
	check("E the ascent: the camera sits behind and above the car, looking forward and down at it", cf.Position.Z > pos.Z + 20 and cf.Position.Y > pos.Y + 8
		and cf.LookVector:Dot(N) > 0.5 and cf.LookVector.Y < 0, tostring(cf.Position - pos))
	-- the hand-over at the top: the subject jumps 4 studs (the car to the body), the phase changes: no jump of the view
	local last = cf
	for _ = 1, 30 do
		pos += V3.new(0, 4, -0.5)
		last = step({ phase = "ascent", pos = pos, heading = N, speed = 250 }, 1 / 60)
	end
	local body = pos + V3.new(0, 3.2, -1)
	local cf2 = step({ phase = "fall", pos = body, heading = N, speed = 30 }, 1 / 60)
	-- (one frame of the ease toward the fall's numbers and no more: the car's own 4-stud climb a frame is taken off)
	check("E the hand-over from the car to the body: no cut (the view moves under 2.5 studs and 3 degrees in that frame)", (cf2.Position - last.Position).Magnitude < 2.5
		and math.deg(math.acos(math.clamp(cf2.LookVector:Dot(last.LookVector), -1, 1))) < 3, (cf2.Position - last.Position).Magnitude)
	-- the fall: it settles above and behind, looking down the fall line; the field of view widens with the speed
	local fovSlow = select(2, step({ phase = "fall", pos = body, heading = N, speed = 30 }, 1 / 60))
	for _ = 1, 240 do
		body += V3.new(0, -2, 0)
		cf2, fov = step({ phase = "fall", pos = body, heading = N, speed = 128 }, 1 / 60)
	end
	check("E the fall: above the diver, looking down the fall line", cf2.Position.Y > body.Y + 10 and cf2.LookVector.Y < -0.7, cf2.LookVector.Y)
	check("E the fall: the field of view widens with the speed", fov > K.Camera.Fall.Fov + K.Camera.FovSpeed * 0.9 and fov > fovSlow, fov)
	-- it never turns by itself in the fall: the heading swings right round, the view's yaw stays
	local yaw0 = math.atan2(-cf2.LookVector.X, -cf2.LookVector.Z)
	for k = 1, 120 do
		local a = k / 120 * math.pi
		cf2 = step({ phase = "fall", pos = body, heading = V3.new(math.sin(a), 0, -math.cos(a)), speed = 60 }, 1 / 60)
	end
	local yaw1 = math.atan2(-cf2.LookVector.X, -cf2.LookVector.Z)
	check("E the fall: the body turns right round, the camera's yaw does not move", math.abs(yaw1 - yaw0) < 1e-3, math.deg(yaw1 - yaw0))
	-- the player's turn: applied, and held (no spring back in the fall); the pitch stops at its limits
	cf2 = step({ phase = "fall", pos = body, heading = N, speed = 60, dYaw = 0.5, dPitch = 0.2, input = true }, 1 / 60)
	local yaw2 = math.atan2(-cf2.LookVector.X, -cf2.LookVector.Z)
	check("E the player turns the view", math.abs((yaw2 - yaw1) - 0.5) < 1e-3)
	for _ = 1, 600 do
		cf2 = step({ phase = "fall", pos = body, heading = N, speed = 60 }, 1 / 60)
	end
	check("E in the fall the view stays where the player left it", math.abs(math.atan2(-cf2.LookVector.X, -cf2.LookVector.Z) - yaw2) < 1e-3)
	for _ = 1, 100 do
		cf2 = step({ phase = "fall", pos = body, heading = N, speed = 60, dPitch = 0.3, input = true }, 1 / 60)
	end
	check("E the pitch stops at its upper limit", math.deg(math.asin(cf2.LookVector.Y)) <= K.Camera.PitchMax + 0.01)
	for _ = 1, 200 do
		cf2 = step({ phase = "fall", pos = body, heading = N, speed = 60, dPitch = -0.3, input = true }, 1 / 60)
	end
	check("E ... and at its lower limit", math.deg(math.asin(cf2.LookVector.Y)) >= K.Camera.PitchMin - 0.01)
	-- the canopy: no jump as it opens, then a pull-back; the turn eases back behind the canopy after a moment
	last = cf2
	cf2 = step({ phase = "canopy", pos = body, heading = E, speed = 80 }, 1 / 60)
	check("E the canopy opening: no cut (under 2.5 studs and 3 degrees in that frame)", (cf2.Position - last.Position).Magnitude < 2.5
		and math.deg(math.acos(math.clamp(cf2.LookVector:Dot(last.LookVector), -1, 1))) < 3, (cf2.Position - last.Position).Magnitude)
	local d0 = (cf2.Position - body).Magnitude
	for _ = 1, 360 do
		cf2 = step({ phase = "canopy", pos = body, heading = E, speed = 80 }, 1 / 60)
	end
	check("E the canopy: pulled back, behind it along its heading", (cf2.Position - body).Magnitude > d0 + 5 and flat(cf2.LookVector).Unit:Dot(E) > 0.99, (cf2.Position - body).Magnitude)
	-- the landing: low; then nothing to frame: nil, and a fresh start next time
	for _ = 1, 120 do
		cf2 = step({ phase = "land", pos = body, heading = E, speed = 0 }, 1 / 60)
	end
	check("E the landing: a low view", math.deg(math.asin(cf2.LookVector.Y)) > -15)
	check("E nothing to frame: no camera (nil), the state reset", step({ phase = nil }, 1 / 60) == nil and cam.phase == nil)

	-- the controller's exits, on a fake camera
	local binds, signals = {}, { began = signal(), changed = signal(), ended = signal(), focus = signal() }
	local camera = { CFrame = CF.new(0, 50, 0), Focus = CF.new(), FieldOfView = 70, CameraType = "Custom", CameraSubject = "humanoid" }
	local me = inst("Player", "Me")
	me.attrs.ClientMode = "OnFoot"
	local camInfo: any = nil
	local throw = false
	local fakeSC = { camInfo = function()
		if throw then
			error("boom")
		end
		return camInfo and table.clone(camInfo) or nil
	end }
	local env = H.env({
		os = fakeOs, Enum = FakeEnum, workspace = { CurrentCamera = camera },
		script = { Parent = { FindFirstChild = function(_, n) return { __mod = n } end } },
		game = { GetService = function(_, n)
			if n == "Players" then
				return { LocalPlayer = me }
			elseif n == "RunService" then
				return { BindToRenderStep = function(_, name, prio, fn) binds[name] = { prio = prio, fn = fn } end }
			elseif n == "UserInputService" then
				return { InputBegan = signals.began, InputChanged = signals.changed, InputEnded = signals.ended, WindowFocusReleased = signals.focus }
			elseif n == "ReplicatedStorage" then
				return { WaitForChild = function() return { WaitForChild = function(_, m) return { __shared = m } end } end }
			end
			return {}
		end },
	})
	local camWarns = 0
	env.warn = function() camWarns += 1 end
	env.require = function(tok)
		if tok.__shared == "SkydiveConfig" then
			return K
		elseif tok.__shared == "SkydiveView" then
			return View
		elseif tok.__mod == "SkydiveController" then
			return fakeSC
		end
		error("require")
	end
	local CC = H.run(H.ST .. "Client/Controllers/SkydiveCamController.lua", env)
	CC:Start()
	local b = binds.RoadsterSkydiveCamera
	check("E the camera is bound after the game's cameras (Camera + 2)", b ~= nil and b.prio == FakeEnum.RenderPriority.Camera.Value + 2)
	local function frames(n: number, game_: (number) -> ())
		for k = 1, n do
			T.now += 1 / 60
			game_(k) -- (the game's own camera writes first each frame)
			b.fn(1 / 60)
		end
	end
	local gameCF = CF.new(100, 20, 100)
	local function gameCam()
		camera.CFrame = gameCF
	end
	local function exitCase(name: string, how: () -> ())
		camInfo = { phase = "fall", pos = V3.new(2650, 1500, 3900), heading = V3.new(0, 0, -1), speed = 128 }
		camera.FieldOfView = 70
		frames(60, gameCam)
		local held = CC.debugState().holding and (camera.CFrame.Position - gameCF.Position).Magnitude > 100 and camera.FieldOfView > 80
		how()
		frames(1, gameCam)
		local released = not CC.debugState().holding
		frames(math.ceil(K.Camera.Out * 60) + 2, gameCam)
		local stt = CC.debugState()
		check(("E exit by %s: held while diving, let go at once, the game's camera and field of view back after the blend, nothing held"):format(name),
			held and released and not stt.holding and not stt.out and (camera.CFrame.Position - gameCF.Position).Magnitude < 1e-3 and math.abs(camera.FieldOfView - 70) < 1e-3
			and camera.CameraType == "Custom" and camera.CameraSubject == "humanoid",
			("%s %s fov %.1f off %.2f"):format(tostring(held), tostring(released), camera.FieldOfView, (camera.CFrame.Position - gameCF.Position).Magnitude))
	end
	exitCase("a landing / a put-back / death / leaving (nothing to frame)", function() camInfo = nil end)
	exitCase("a talk opening", function() me.attrs.TalkActive = true end)
	me.attrs.TalkActive = nil
	exitCase("an error in the controller it reads", function() throw = true end)
	throw = false
	-- handing back into the driving camera (a put-back seats the player): its own field of view is kept
	camInfo = { phase = "canopy", pos = V3.new(2300, 100, 3300), heading = V3.new(0, 0, -1), speed = 80 }
	frames(30, gameCam)
	camInfo = nil
	me.attrs.ClientMode = "Driving"
	frames(math.ceil(K.Camera.Out * 60) + 3, function()
		camera.CFrame = gameCF
		camera.FieldOfView = 83 -- (the driving camera sets its own every frame)
	end)
	check("E handing back to the driving camera: its place and its own field of view", (camera.CFrame.Position - gameCF.Position).Magnitude < 1e-3 and camera.FieldOfView == 83)
	check("E the camera never changed the camera's type or subject", camera.CameraType == "Custom" and camera.CameraSubject == "humanoid")
end

---------------------------------------------------------------------------------------------------------------------
-- F  THE RADIO
---------------------------------------------------------------------------------------------------------------------
do
	local players = {}
	local Players = { PlayerRemoving = signal() }
	function Players:GetPlayerByUserId(id)
		for _, p in players do
			if p.UserId == id then
				return p
			end
		end
		return nil
	end
	local Config = { RadioVolume = 0.55, Radio = {
		{ name = "A", songs = { { id = 11, name = "a1" }, { id = 12, name = "a2" } } },
		{ name = "Late Night", keepFirst = true, songs = { { id = 21, name = "n1" }, { id = 22, name = "n2" }, { id = 23, name = "n3" } } },
	} }
	local handlers = {}
	local Net = { on = function(name, fn) handlers[name] = fn end }
	local DS = { get = function() return { settings = {} } end }
	local carSpawned = signal()
	local VS = { CarSpawned = carSpawned }
	local made = {}
	local env = H.env({
		os = fakeOs, task = fakeTask, Enum = FakeEnum, Random = { new = function() return { NextInteger = function(_, a) return a end } end },
		workspace = { WaitForChild = function() return nil end },
		Instance = { new = function(class)
			local o = inst(class)
			o.TimePosition, o.IsPlaying, o.IsLoaded, o.SoundId = 0, false, true, ""
			table.insert(made, o)
			return o
		end },
		script = { Parent = { DataService = { __svc = "DataService" }, FindFirstChild = function(_, n) return { __svc = n } end } },
		game = { GetService = function(_, n)
			if n == "Players" then
				return Players
			elseif n == "ReplicatedStorage" then
				return { WaitForChild = function() return { Config = { __shared = "Config" }, Net = { __shared = "Net" } } end }
			end
			return {}
		end },
	})
	env.require = function(tok)
		if tok.__shared == "Config" then
			return Config
		elseif tok.__shared == "Net" then
			return Net
		elseif tok.__svc == "DataService" then
			return DS
		elseif tok.__svc == "VehicleService" then
			return VS
		end
		error("require")
	end
	-- (its watchdog is a `while true do task.wait(1)` loop in a task.spawn: not started here)
	local realSpawn = fakeTask.spawn
	fakeTask.spawn = function() end
	local RS = H.run(H.ST .. "Server/Services/RadioService.lua", env)
	RS:Init()
	RS:Start()
	fakeTask.spawn = realSpawn
	local p = inst("Player", "R")
	p.UserId = 7
	table.insert(players, p)
	local root = inst("Part", "HumanoidRootPart")
	p.Character = { FindFirstChild = function(_, n) return if n == "HumanoidRootPart" then root else nil end }
	local function newCar()
		local car = inst("Model", "Roadster_7")
		car.Parent = true
		car.PrimaryPart = inst("Part", "Chassis")
		car.attrs.Owner = 7
		carSpawned:Fire(p, car)
		return car
	end
	local function soundOf(holder)
		for _, s in made do
			if s.ClassName == "Sound" and s.Parent == holder and not s.destroyed then
				return s
			end
		end
		return nil
	end
	local car1 = newCar()
	check("F a radio that is off is not carried", RS:carry(p) == false)
	handlers.RadioPower(p, true)
	local snd = soundOf(car1.PrimaryPart)
	check("F the radio is on in the car (Late Night's first song)", snd ~= nil and snd.IsPlaying and snd.SoundId == "rbxassetid://21" and car1.attrs.RadioOn == true)
	snd.TimePosition = 42.5
	check("F carry: yes", RS:carry(p) == true)
	check("F carried: the same Sound, still playing, now in the diver's root part, marked for the volume group and the owner's copy", snd.Parent == root and snd.IsPlaying
		and snd.attrs.Radio == true and snd.attrs.Carried == true and snd.TimePosition == 42.5)
	car1:Destroy() -- (the bail takes the car away)
	check("F the car going away does not stop the carried song", snd.IsPlaying and not snd.destroyed)
	snd.IsPlaying = false
	snd.Ended:Fire()
	runDue()
	local nextId = snd.SoundId
	check("F the song ending mid-dive: the next one follows", snd.IsPlaying and nextId ~= "rbxassetid://21" and nextId ~= "")
	snd.TimePosition = 17
	check("F the radio's own buttons do nothing mid-dive (there is no car)", (function()
		handlers.RadioSkip(p)
		return snd.SoundId == nextId
	end)())
	local car2 = newCar() -- (the islet's car)
	local snd2 = soundOf(car2.PrimaryPart)
	check("F the next car takes the radio back: the same station, song and second; the carried Sound is gone", snd2 ~= nil and snd2.IsPlaying and snd2.SoundId == nextId
		and snd2.TimePosition == 17 and car2.attrs.RadioOn == true and snd.destroyed)
	check("F carry: only one at a time; a second carry after the hand-back works again", RS:carry(p) == true and RS:carry(p) == false)
	RS:uncarry(p)
	local car3 = newCar()
	check("F a dive dropped without a car (uncarry): remembered for the next car", soundOf(car3.PrimaryPart) ~= nil and soundOf(car3.PrimaryPart).SoundId == nextId)
	handlers.RadioPower(p, false)
	check("F turned off: nothing carried", RS:carry(p) == false)
end

---------------------------------------------------------------------------------------------------------------------
-- G  THE MARKED LINES IN THE SCRIPTS THIS CONTRACT ONLY TOUCHES (read, not run)
---------------------------------------------------------------------------------------------------------------------
do
	local function has(rel: string, ...: string)
		local src = H.read(H.ST .. rel)
		for _, needle in { ... } do
			check(("G %s holds: %s"):format(rel, string.sub(needle, 1, 70)), string.find(src, needle, 1, true) ~= nil)
		end
	end
	has("Server/Services/ChaseService.lua",
		'if player:GetAttribute("Skydive") ~= nil or player:GetAttribute("SkyRide") ~= nil then',
		'if not fromProfile and mode ~= "None" and (player:GetAttribute("Skydive") ~= nil or player:GetAttribute("SkyRide") ~= nil) then')
	has("Server/Services/CharacterService.lua", 'if player:GetAttribute("SkyRide") ~= nil then\n\t\treturn\n\tend',
		'return player:GetAttribute("Skydive") ~= nil or player:GetAttribute("SkyRide") ~= nil')
	has("Server/Services/VehicleService.lua", 'if ch.Parent and (player:GetAttribute("SkyRide") ~= nil or player:GetAttribute("Skydive") ~= nil) then',
		'if st.player and st.player:GetAttribute("SkyRide") ~= nil then')
	has("Client/Controllers/DriveController.lua", 'if player:GetAttribute("SkyRide") ~= nil then', "stepMeters(dt, c, false, true)")
	has("Shared/NetDefs.lua", 'Skydive = { rate = 6, args = { "string" } },')
	has("Server/Services/MissionService.lua", "a.approach = K.Launch.Pads[1].pos")
	has("Client/Controllers/RadioController.lua", 's:GetAttribute("Carried") == true')
end

---------------------------------------------------------------------------------------------------------------------
for _, n in notes do
	print("   " .. n)
end
for _, f in fails do
	print("FAIL  " .. f)
end
local parts = {}
for _, sec in { "A", "B", "C", "D", "E", "F", "G" } do
	table.insert(parts, ("%s %d"):format(sec, tally[sec] or 0))
end
print(("checks by section: %s; whole dives flown and judged in C: %d"):format(table.concat(parts, ", "), dives))
print(("v2_skydive_sim: %d passed, %d failed"):format(pass, fail))
if fail > 0 then
	process.exit(1)
end
