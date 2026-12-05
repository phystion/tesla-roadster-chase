--!nocheck
-- tools/v3_skydive_sim.luau (contract V3, 2026-11-26; Lune 0.10.5): SKYDIVE 3 ON A FAKE WORLD. The staged modules as they are
-- (fixes/stage_skydive3/src: Shared/SkydiveConfig, Shared/Skydive, Services/SkydiveService, Services/RadioService, the
-- skydive part of Services/MissionService), everything else faked: the players, their characters and cars, the other
-- services, the remotes, the clocks, the surfaces under a ray. From tools/v2_skydive_sim.luau (its host: tools/v2_host.luau).
--   "C:/Users/physt/Desktop/Roblox Games/+1 Jump Verity/world2-work/tools/lune.exe" run tools/v3_skydive_sim.luau
--   (prints every failed check, the notes and the counts; exit code 1 on any failure)
-- What it checks:
--   A  the data: the course (15 lying flat in one winding line, 3 upright round the islet, every ring in the dive area and
--      over open sea, 120+ clear of the road, the rock, the bend, the pier, the spur, none on top of another; the line's
--      steps; the canopy's glide slopes), Need 10 = a majority, the pads (pad 1 before the bouncer), the bouncer's spot,
--      the dive's start, the car spots, the SKYDIVE 3 block's numbers as the coordinator staged them
--   B  the flight is frame-rate independent (30 / 60 / 120 steps a second: the same path within a stud)
--   C  THE RINGS: three autopilots through the real Skydive.step, judged 10 times a second by the server's own pure tests
--      (perfect = steers at the next ring; average = 0.35 s late, 70 % stick; sloppy = 0.6 s late, 50 % stick, misses its
--      first ring on purpose): >= 16, >= 13, >= 10 of 18 and a landing on the islet, never one bad sample; the average and
--      sloppy pilots again with their lag and stick 15 % either way (nine each); every extreme held all the way down never
--      struck; cheats caught
--   D  the service: the intro from a talk (cut "full" once, then "run") and from each pad ("bounce", "jets"); the take at
--      Intro.Fade (car away, radio carried, body held); the timings (no dive before Cuts - Early, no skip for "full" or
--      before SkipAfter, a skip then the dive at once, HoldMax by itself); the focus at the hold; the dive's start (the
--      apex, the facing, the speed, the attributes, the vest, the islet car, the "start" payload); a whole dive through the
--      real judge; the islet landing (need, enough, SkyCar); getting into the car; the wait running out; the refusals;
--      every clean-up path (a death, a reset, a leave and another system at every stage, the put-back): nothing left; a
--      second start while one is ending; the old way in (EXIT in the jump zone) still working
--   E  the skydive part of MissionService (skyReset + skydiveEvent, cut from the staged file and run on fakes): the rings,
--      a short landing, an enough landing (the ping on the car, the clear only when the car is driven), the put-back
--   F  the radio (the staged RadioService on fakes): carried at the take, the islet car's spawn mid-dive does NOT take it,
--      handBack puts the same song and second into the car; outside a skydive a new car takes it back as before
--   G  the marked lines in the services that change by hunks (read, not run)
local process = require("@lune/process")
local H = require("./v2_host")
H.ST = H.WORK .. "fixes/stage_skydive3/src/"
H.PRE = H.WORK .. "fixes/stage_skydive3/pre/src/"
local K, S = H.shared(H.ST)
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
	local W = K.World
	check("A the skydive is on", K.Enabled == true)
	check("A 18 rings", #rings == 18, #rings)
	check("A the quest needs 10: a majority of the 18", K.Mission.Need == 10 and K.Mission.Need * 2 > #rings)
	local flatOnes, upright = 0, 0
	for i, r in rings do
		if math.abs(r.cf.LookVector.Y) > 0.99 then
			flatOnes += 1
			check(("A ring %d lies flat and is one of the first fifteen"):format(i), i <= 15)
		elseif math.abs(r.cf.LookVector.Y) < 0.01 then
			upright += 1
		end
	end
	check("A fifteen rings lie flat (fallen through), three stand upright (flown through)", flatOnes == 15 and upright == 3)
	-- the line: each ring 140 under the last, 40 across, turning; the first 90 along the start way from the apex
	local worstStep, worstDrop = 0, 0
	for i = 2, 15 do
		worstStep = math.max(worstStep, math.abs(flat(rings[i].pos - rings[i - 1].pos).Magnitude - K.Course.Step))
		worstDrop = math.max(worstDrop, math.abs((rings[i - 1].pos.Y - rings[i].pos.Y) - K.Course.Drop))
	end
	check("A the free-fall line: every ring Course.Drop under the last and Course.Step across", worstStep < 1e-3 and worstDrop < 1e-3, ("%.4f / %.4f"):format(worstStep, worstDrop))
	local first = flat(rings[1].pos - K.Launch.Apex)
	check("A ring 1 is Course.Lead along the dive's start way from the apex", math.abs(first.Magnitude - K.Course.Lead) < 1e-3 and first.Unit:Dot(S.courseDir()) > 0.999)
	-- it winds: the heading at the end is Turn x 14 degrees left of the start
	local h1 = flat(rings[2].pos - rings[1].pos).Unit
	local h15 = flat(rings[15].pos - rings[14].pos).Unit
	local turned = math.deg(S.signedAngle(h1, h15))
	check("A the line turns left all the way down (a winding line, no stack)", math.abs(turned + K.Course.Turn * 13) < 0.5, turned)
	-- the canopy's three: round the islet's east side, each facing along the circle, a fair glide from one to the next
	for k = 16, 18 do
		local r = rings[k]
		local b = S.bullDist(r.pos)
		check(("A ring %d stands on the circle round the islet"):format(k), math.abs(b - K.Course.Canopy[k - 15].r) < 1e-3, b)
	end
	for k = 16, 17 do
		local a, b = rings[k], rings[k + 1]
		-- the arc between (on the circle) and the drop
		local ra = flat(a.pos - BULL).Unit
		local rb = flat(b.pos - BULL).Unit
		local ang = math.abs(S.signedAngle(ra, rb))
		local arc = ang * K.Course.Canopy[k - 15].r
		local slope = (a.pos.Y - b.pos.Y) / arc
		local C = K.Canopy
		check(("A the glide from ring %d to %d: steeper than the plain canopy, gentler than the sped-up one"):format(k, k + 1),
			slope > C.Down / C.Forward and slope < C.SpeedDown / C.SpeedForward, ("%.3f over %.0f"):format(slope, arc))
		note(("canopy ring %d -> %d: %.0f studs round, %.0f down: a glide of %.3f (plain %.3f, sped up %.3f)"):format(k, k + 1, arc, a.pos.Y - b.pos.Y, slope,
			C.Down / C.Forward, C.SpeedDown / C.SpeedForward))
	end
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
	check("A the lowest free-fall ring is over the cut-away's floor", rings[15].pos.Y > K.Canopy.CutMinY)
	check("A the free-fall boost is 45 (on a 40-stud line a 70 push threw the body past the next ring)", K.Rings.Boost.FallSpeed == 45)
	-- the pads, the bouncer, the start, the cars
	local L = K.Launch
	local p1, p2 = L.Pads[1], L.Pads[2]
	check("A pad 1 lies on the runway", math.abs(p1.pos.X - W.Runway.x) + p1.r <= W.Runway.half and p1.pos.Z - p1.r >= W.Runway.z0 and p1.pos.Z + p1.r <= W.Runway.z1
		and math.abs(p1.pos.Y - W.Street) < 0.01)
	local B = K.Intro.Bouncer
	check("A pad 1 is in front of the bouncer's footprint (38 long, centred at Intro.Bouncer.Centre)", p1.pos.Z + p1.r < B.Centre.Z - 37.95 / 2, p1.pos.Z + p1.r)
	check("A the bouncer stands at the runway's end, on its top", math.abs(B.Centre.X - W.Runway.x) < 0.01 and math.abs(B.Centre.Y - W.Street) < 0.01
		and B.Centre.Z + 37.95 / 2 <= W.Runway.z1 + 0.5)
	check("A the bouncer's mat: MatUp = its 4.06 slab top less Sink", math.abs(B.MatUp - (4.06 - B.Sink)) < 0.01 and math.abs(B.Mat.Y - (W.Street + B.MatUp)) < 0.01)
	local d2 = S.bullDist(p2.pos)
	check("A pad 2 lies on the islet's flat top, off the target", d2 + p2.r <= K.Land.Islet.r and d2 - p2.r >= 38 + 4 and math.abs(p2.pos.Y - K.Land.Islet.top) < 0.01, d2)
	local pos, vel, look = S.diveStart()
	check("A the dive starts 3 over the apex, facing the course's way, Launch.EndSpeed flat", (pos - (L.Apex + V3.new(0, 3, 0))).Magnitude < 1e-3
		and look:Dot(S.courseDir()) > 0.9999 and math.abs(vel.Magnitude - L.EndSpeed) < 1e-3 and math.abs(vel.Y) < 1e-6)
	check("A the course's way is pad 1's launch way", S.courseDir():Dot(S.launchDir(1)) > 0.9999)
	local ci = S.carGround("islet")
	check("A the islet car stands on the flat top off the target, facing pad 2", S.bullDist(ci.Position) < K.Land.Islet.r - 12 and S.bullDist(ci.Position) > 50
		and ci.LookVector:Dot(flat(p2.pos - ci.Position).Unit) > 0.99)
	local cr = S.carGround("runway")
	check("A the runway car stands 200+ before pad 1, facing it", cr.Position.Z < p1.pos.Z - 200 and cr.LookVector:Dot(flat(p1.pos - cr.Position).Unit) > 0.99,
		p1.pos.Z - cr.Position.Z)
	local I = K.Intro
	check("A the SKYDIVE 3 block's numbers as staged", I.Cuts.full == 17 and I.Cuts.run == 9 and I.Cuts.bounce == 7 and I.Cuts.jets == 6 and I.Early == 0.75
		and I.SkipAfter == 0.5 and I.HoldMax == 25 and I.Fade == 0.3 and I.CarWait == 120 and I.Vest.Name == "SkyVest" and I.Vest.Template == "LifeJacket")
	check("A the stream focus is on (the hold and the high dive)", K.Stream.Enabled == true and K.Stream.FocusBelow < L.Apex.Y)
	note(("the course: ring 1 at (%.0f, %.0f, %.0f) ... ring 15 at (%.0f, %.0f, %.0f); canopy rings (%.0f, %.0f, %.0f), (%.0f, %.0f, %.0f), (%.0f, %.0f, %.0f)"):format(
		rings[1].pos.X, rings[1].pos.Y, rings[1].pos.Z, rings[15].pos.X, rings[15].pos.Y, rings[15].pos.Z, rings[16].pos.X, rings[16].pos.Y, rings[16].pos.Z,
		rings[17].pos.X, rings[17].pos.Y, rings[17].pos.Z, rings[18].pos.X, rings[18].pos.Y, rings[18].pos.Z))
end

---------------------------------------------------------------------------------------------------------------------
-- B  FRAME-RATE INDEPENDENCE (the step is SKYDIVE 2's; the boost's number changed)
---------------------------------------------------------------------------------------------------------------------
do
	local function run(hz: number, T: number)
		local pos, vel, look = S.diveStart()
		local d = S.newDive(pos, vel, look, true)
		local N, E = V3.new(0, 0, -1), V3.new(1, 0, 0)
		local n = math.floor(T * hz + 0.5)
		for k = 0, n - 1 do
			local t = k / hz
			if math.abs(t - 6) < 1e-6 or math.abs(t - 15) < 1e-6 then
				S.boost(d)
			end
			if math.abs(t - 12) < 1e-6 and S.canOpen(d) then
				S.open(d)
			elseif math.abs(t - 18) < 1e-6 and S.canCut(d) then
				S.cut(d)
			end
			local inp
			if t < 3 then
				inp = { move = N, look = N }
			elseif t < 6 then
				inp = { move = E, look = N }
			elseif t < 9 then
				inp = { move = -N, look = N }
			elseif t < 12 then
				inp = { move = (N + E).Unit, look = N }
			elseif t < 18 then
				inp = { turn = 0.7, drive = if t < 15 then 1 else -1 }
			else
				inp = { move = E, look = E }
			end
			S.step(d, inp, 1 / hz)
		end
		return d
	end
	local a, b, c = run(30, 24), run(60, 24), run(120, 24)
	local worst = math.max((a.p - b.p).Magnitude, (b.p - c.p).Magnitude, (a.p - c.p).Magnitude)
	check("B 30 / 60 / 120 Hz: the same path within a stud (dive, track, flare, boosts, open, turns, cut away)", worst < 1, worst)
end

---------------------------------------------------------------------------------------------------------------------
-- C  THE RINGS: THREE AUTOPILOTS
---------------------------------------------------------------------------------------------------------------------
-- A pilot sees the dive `lag` s late (its own history), pushes the stick at most `stick` of the way, steers at the next
-- free-fall ring (giving one up it can no longer reach, as a player looks on to the next), opens at OPEN_Y (or the canopy
-- opens itself), flies the canopy's rings (each from its approach side), then lands: straight in on a glide it can make,
-- weaving either side of the line in when a little high, flying away and back when far too high. missFirst: it aims 120
-- studs beside ring 1 (a sure miss) and joins the line from ring 2 with no boost.
local OPEN_Y, LEAD = 300, 250
local function makePilot(opts)
	local lag, stick, missFirst = opts.lag or 0, opts.stick or 1, opts.missFirst == true
	local hist = {}
	local mode = "in"
	local C = K.Canopy
	local function fallTo(d, target)
		local to = flat(target - d.p)
		local sink = math.max(-d.v.Y, 20)
		local tgo = math.max((d.p.Y - target.Y) / sink, 0.05)
		local drift = d.coast * (K.Fall.TauCoast * (1 - math.exp(-tgo / K.Fall.TauCoast))) + d.boost * (K.Rings.Boost.FallTau * (1 - math.exp(-tgo / K.Rings.Boost.FallTau)))
			+ d.steer * (K.Fall.TauSteer * (1 - math.exp(-tgo / K.Fall.TauSteer)))
		local need = to - drift
		local nd = need.Magnitude
		if nd < 1e-3 then
			return { move = V3.new(0, 0, 0), look = d.heading }
		end
		local u = need / nd
		local look = V3.new(-u.Z, 0, u.X) -- (the camera turned so the way to go is sideways: a pure track)
		local side = math.clamp((nd / tgo) / K.Fall.Track, 0, 1)
		return { move = u * (side * stick), look = look }
	end
	return function(d, got)
		table.insert(hist, { t = d.t, d = table.clone(d) })
		while #hist > 240 do
			table.remove(hist, 1)
		end
		local seen = d
		if lag > 0 then
			seen = hist[1].d
			for k = #hist, 1, -1 do
				if hist[k].t <= d.t - lag then
					seen = hist[k].d
					break
				end
			end
		end
		if d.phase == "fall" then
			local target
			for i = 1, 15 do
				local r = rings[i]
				if not got[i] and seen.p.Y > r.pos.Y - 6 then
					target = r.pos
					if missFirst and i == 1 then
						local nx = rings[2].pos - rings[1].pos
						target = r.pos + V3.new(-nx.Z, 0, nx.X).Unit * 120
						break
					end
					local to = flat(target - seen.p)
					local tgo = math.max((seen.p.Y - r.pos.Y) / math.max(-seen.v.Y, 20), 0.05)
					if i < 15 and to.Magnitude - 30 > (K.Fall.Track * stick * 1.15) * tgo + 40 then
						continue -- (out of reach: the next one)
					end
					break
				end
			end
			if target then
				return fallTo(seen, target), nil
			elseif seen.p.Y <= OPEN_Y then
				return nil, "open"
			end
			local r = rings[16]
			local aim = r.pos - r.cf.LookVector * LEAD
			return fallTo(seen, V3.new(aim.X, OPEN_Y, aim.Z)), nil
		end
		local ringIdx
		for i = 16, 18 do
			local r = rings[i]
			local before = -(seen.p - r.pos):Dot(r.cf.LookVector)
			local dR = flat(r.pos - seen.p).Magnitude
			if not got[i] and before > -5 and seen.p.Y - r.pos.Y > dR * (C.Down / C.Forward) * 0.8 - 12 then
				ringIdx = i
				break
			end
		end
		if ringIdx then
			local r = rings[ringIdx]
			local face = flat(r.cf.LookVector).Unit
			local before = -(seen.p - r.pos):Dot(face)
			local aim = if before > 20 then r.pos - face * (before * 0.5) else r.pos + face * 30
			local dist = math.max(flat(r.pos - seen.p).Magnitude, 1)
			local plain, fast = C.Down / C.Forward, C.SpeedDown / C.SpeedForward
			local slope = (seen.p.Y - r.pos.Y) / dist
			return { turn = math.clamp(S.signedAngle(seen.heading, flat(aim - seen.p).Unit) * 2.5, -1, 1) * stick,
				drive = math.clamp((slope - plain) / (fast - plain), 0, 1) * stick }, nil
		end
		-- the landing
		local to = flat(BULL - seen.p)
		local dist = math.max(to.Magnitude, 1)
		local h = S.heightOver(seen.p)
		local fwdB = C.Forward + (C.BrakeForward - C.Forward) * stick
		local steep = (C.Down + (C.BrakeDown - C.Down) * stick) / fwdB
		local plain = C.Down / C.Forward
		local rT = C.Forward / math.rad(C.Turn * stick)
		local need = h - 4
		local uCost = (1.5 * math.pi * rT + 2 * lag * C.Forward) * plain
		if mode == "in" and need > dist * steep * 3.5 + 12 then
			mode = "out"
		elseif mode == "out" and need - uCost <= dist * steep * 2.5 then
			mode = "in"
		end
		local want, drive
		if mode == "out" then
			want, drive = -to / dist, 0
		elseif need > dist * steep then
			local ang = math.acos(math.clamp(steep / (need / dist), math.cos(math.rad(75)), 1))
			local sign = if math.floor(seen.t / 4) % 2 == 0 then 1 else -1
			want, drive = S.rotate(to / dist, ang * sign), -1
		else
			want = to / dist
			drive = if h <= 7 then -1 else -math.clamp((need / dist - plain) / (steep - plain), 0, 1)
		end
		return { turn = math.clamp(S.signedAngle(seen.heading, want) * 2.5, -1, 1) * stick, drive = drive * stick }, nil
	end
end

-- one dive from the intro's start, judged 10 times a second by the server's own pure tests; the boost on the judge's word
local function fly(pilot, opts)
	opts = opts or {}
	local pos, vel, look = S.diveStart()
	if opts.start then
		pos, vel = opts.start.pos, opts.start.vel
	end
	local d = S.newDive(pos, vel, look, opts.start == nil)
	local dt = 1 / (opts.hz or 60)
	local got, list = {}, {}
	local prevJ, prevJT, nextJ = d.p, 0, 0.1
	local samples = { { t = 0, y = d.p.Y } }
	local run, worst, bad = 0, 0, {}
	local carry, carryAt, launch = flat(vel).Magnitude, 0, vel.Magnitude
	local lastRing
	local res = { opens = 0, cuts = 0 }
	while d.t < K.Judge.MaxTime do
		local inp, sw = pilot(d, got)
		if sw == "open" and S.canOpen(d) then
			S.open(d)
			res.opens += 1
		elseif sw == "cut" and S.canCut(d) then
			S.cut(d)
			res.cuts += 1
			carry, carryAt = S.cutCarry(), d.t
		end
		S.step(d, inp, dt)
		if opts.cheat then
			opts.cheat(d)
		end
		if d.t >= nextJ then
			nextJ += 0.1
			local ok, why = S.plausibleStep(prevJ, d.p, d.t - prevJT, d.t, carry, launch, if lastRing then d.t - lastRing else nil, d.t - carryAt)
			if ok then
				for _, i in S.crossed(prevJ, d.p, got) do
					got[i] = true
					table.insert(list, i)
					lastRing = d.t
					S.boost(d)
				end
			end
			table.insert(samples, { t = d.t, y = d.p.Y })
			while #samples > 2 and d.t - samples[1].t > K.Judge.Window + 0.5 do
				table.remove(samples, 1)
			end
			if not ok or not S.sinking(samples, d.t, 0) then
				run += 1
				table.insert(bad, ("%s at t %.1f"):format(why or "hover", d.t))
			else
				run = 0
			end
			worst = math.max(worst, run)
			prevJ, prevJT = d.p, d.t
			if not S.inArea(d.p) then
				res.landed = "area"
				break
			end
		end
		local where = S.classify(d.p, nil)
		if where then
			res.landed = where
			break
		end
	end
	dives += 1
	table.sort(list)
	res.got, res.list, res.count, res.strikes, res.bad, res.t, res.pos = got, list, #list, worst, bad, d.t, d.p
	return res
end

local PILOTS = {
	{ name = "perfect", lag = 0, stick = 1, want = 16 },
	{ name = "average", lag = 0.35, stick = 0.7, want = 13 },
	{ name = "sloppy", lag = 0.6, stick = 0.5, missFirst = true, want = 10 },
}
local results = {}
do
	for _, o in PILOTS do
		local r = fly(makePilot(o))
		results[o.name] = r
		check(("C the %s pilot: %d+ of 18"):format(o.name, o.want), r.count >= o.want, r.count)
		check(("C the %s pilot: lands on the islet"):format(o.name), r.landed == "islet", tostring(r.landed) .. (" %.0f from the bull's-eye"):format(S.bullDist(r.pos)))
		check(("C the %s pilot: never one bad sample in the judge's eyes"):format(o.name), r.strikes == 0, table.concat(r.bad, "; "))
		if o.missFirst then
			check("C the sloppy pilot really missed its first ring", not r.got[1])
		end
		note(("%-8s pilot (%.2f s late, %d %% stick%s): %2d of 18 [%s], %s %.0f from the bull's-eye, %.0f s"):format(o.name, o.lag, o.stick * 100,
			if o.missFirst then ", misses ring 1" else "", r.count, table.concat(r.list, " "), tostring(r.landed), S.bullDist(r.pos), r.t))
	end
	-- the two human pilots again with their lag and stick 15 % either way
	for _, o in { PILOTS[2], PILOTS[3] } do
		local worstN, landed, n = 99, 0, 0
		for _, lf in { 0.85, 1, 1.15 } do
			for _, sf in { 0.93, 1, 1.07 } do -- (stick 0.65 / 0.70 / 0.75 for the average one; 0.47 / 0.50 / 0.53 the sloppy one)
				local r = fly(makePilot({ lag = o.lag * lf, stick = o.stick * sf, missFirst = o.missFirst }))
				n += 1
				worstN = math.min(worstN, r.count)
				if r.landed == "islet" then
					landed += 1
				end
			end
		end
		-- (the contract's bar is the ring count; the landing of a nudged pilot is reported, not judged: a 50 % canopy turn
		-- circles 131 studs wide, more than the islet's 110, so a late, weak pilot that arrives high can miss it)
		check(("C the %s pilot with its lag and stick nudged (9 runs): never under %d of 18"):format(o.name, o.want), worstN >= o.want, ("worst %d"):format(worstN))
		note(("%-8s pilot nudged (lag x0.85 .. 1.15, stick x0.93 .. 1.07): worst %d of 18, %d / %d on the islet"):format(o.name, worstN, landed, n))
	end
	-- every extreme held all the way down: never struck
	local N, E = V3.new(0, 0, -1), V3.new(1, 0, 0)
	local dirs = { N = N, NE = (N + E).Unit, E = E, SE = (E - N).Unit, S = -N, SW = (-N - E).Unit, W = -E, NW = (N - E).Unit }
	local struck = {}
	for name, dir in dirs do
		for kind, pilot in {
			dive = function() return { move = dir, look = dir } end,
			track = function() return { move = dir, look = V3.new(-dir.Z, 0, dir.X) } end,
			flare = function() return { move = -dir, look = dir } end,
		} do
			local r = fly(pilot)
			if r.strikes > 0 then
				table.insert(struck, kind .. " " .. name .. ": " .. r.bad[1])
			end
		end
	end
	for name, pilot in {
		hands = function() return nil end,
		brakeCircle = function(d) return { turn = 1, drive = -1 }, if d.phase == "fall" then "open" else nil end,
		fastCircle = function(d) return { turn = -1, drive = 1 }, if d.phase == "fall" then "open" else nil end,
		switcher = function(d)
			local inp = if d.phase == "fall" then { move = S.rotate(N, d.t * 0.7), look = N } else { turn = 1, drive = 1 }
			return inp, if d.phase == "fall" then (if S.canOpen(d) and d.t > 1 then "open" else nil) else (if S.canCut(d) then "cut" else nil)
		end,
	} do
		local r = fly(pilot)
		if r.strikes > 0 then
			table.insert(struck, name .. ": " .. r.bad[1])
		end
	end
	check("C every extreme held all the way down (dive / track / flare 8 ways, hands off, circling, a switch whenever allowed): never struck", #struck == 0,
		table.concat(struck, "; "))
	-- cheats, by the judge's own tests
	local p = V3.new(2650, 2000, 3900)
	local function step(to, dt, t, boostAge)
		return S.plausibleStep(p, to, dt, t, 30, 30, boostAge, t)
	end
	check("C a 400-stud jump in a tenth of a second is a teleport (inside the grace too)", select(2, step(p + V3.new(300, -260, 0), 0.1, 0.5)) == "teleport")
	check("C twice the track speed is too fast", select(2, step(p + V3.new(30, -8, 0), 0.1, 20)) == "fast")
	check("C climbing is refused", select(2, step(p + V3.new(0, 3, 0), 0.1, 20)) == "rise")
	local hover = {}
	for k = 0, 20 do
		table.insert(hover, { t = 10 + k / 10, y = 2000 })
	end
	check("C hovering is caught by the sink test", S.sinking(hover, 12, 0) == false)
end

---------------------------------------------------------------------------------------------------------------------
-- THE FAKE WORLD (D, F)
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
-- a fake Instance: attributes, a parent, children found by their Parent field (any object made here)
local registry = {}
local function inst(class: string, name: string?)
	local o = { ClassName = class, Name = name or class, attrs = {}, Parent = nil, Destroying = signal(), Ended = signal(), destroyed = false }
	table.insert(registry, o)
	function o:IsA(c)
		return c == class or (c == "BasePart" and (class == "Part" or class == "MeshPart")) or (c == "Instance")
	end
	function o:SetAttribute(k, v) self.attrs[k] = v end
	function o:GetAttribute(k) return self.attrs[k] end
	function o:GetChildren()
		local out = {}
		for _, x in registry do
			if x.Parent == self and not x.destroyed then
				table.insert(out, x)
			end
		end
		return out
	end
	function o:FindFirstChild(n)
		for _, x in registry do
			if x.Parent == self and not x.destroyed and x.Name == n then
				return x
			end
		end
		return nil
	end
	function o:FindFirstChildOfClass(c)
		for _, x in registry do
			if x.Parent == self and not x.destroyed and x.ClassName == c then
				return x
			end
		end
		return nil
	end
	function o:FindFirstChildWhichIsA() return nil end
	function o:GetDescendants()
		local out = {}
		local function walk(p)
			for _, x in registry do
				if x.Parent == p and not x.destroyed then
					table.insert(out, x)
					walk(x)
				end
			end
		end
		walk(self)
		return out
	end
	function o:Destroy()
		self.destroyed = true
		self.Destroying:Fire()
		for _, x in self:GetDescendants() do
			x.destroyed = true
		end
		self.Parent = nil
	end
	function o:Stop() self.IsPlaying = false end
	function o:Play() self.IsPlaying = true end
	return o
end
local FakeEnum = {
	RaycastFilterType = { Exclude = "Exclude", Include = "Include" },
	Material = { Water = "Water", Sand = "Sand", Concrete = "Concrete" },
	RollOffMode = { InverseTapered = "InverseTapered" },
}
local FakeRaycastParams = { new = function() return { FilterDescendantsInstances = {}, FilterType = "Exclude", IgnoreWater = false, RespectCanCollide = false } end }

-- the lifejacket template (three parts, its pivot = the fitting frame) as the builder leaves it
local function vestTemplate()
	local m = inst("Model", "LifeJacket")
	local parts = {}
	for i, sz in { V3.new(2.12, 2.10, 1.16), V3.new(2.16, 1.39, 1.24), V3.new(1.46, 1.31, 0.54) } do
		local p = inst("MeshPart", "Part" .. i)
		p.Size, p.CFrame, p.Anchored = sz, CF.new(0, 0, 0), true
		p.Parent = m
		table.insert(parts, p)
	end
	m.PrimaryPart = parts[1]
	local function setup(model)
		function model:ScaleTo(s) model.scaled = s end
		function model:PivotTo(cf)
			for _, p in model:GetDescendants() do
				if p.ClassName == "MeshPart" then
					p.CFrame = cf
				end
			end
		end
		function model:Clone()
			local c = inst("Model", model.Name)
			for _, p in model:GetDescendants() do
				local q = inst(p.ClassName, p.Name)
				q.Size, q.CFrame, q.Anchored = p.Size, p.CFrame, p.Anchored
				q.Parent = c
			end
			setup(c)
			return c
		end
	end
	setup(m)
	return m
end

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
	local W = K.World
	local ws = inst("Workspace", "Workspace")
	ws.serverT = 5000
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
		if math.abs(origin.X - 2033) <= 30 and math.abs(origin.Z - 4690) <= 60 then
			try(W.Street, "Concrete", "Sidewalk") -- (Cloud Nine's avenue by JETT's kiosk)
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
	local profiles, cars, driving, missions, radio = {}, {}, {}, {}, {}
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
		car.Parent = ws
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
			c.destroyed = true
			cars[p] = nil
		end
		driving[p] = nil
	end
	function VS:spawn(p, ground)
		self:despawn(p)
		local c = mkCar(p, ground.Position + V3.new(0, 2.2, 0), ground.LookVector)
		table.insert(VS.spawned, { player = p, at = ground, skydive = p.attrs.Skydive })
		return c
	end
	local CSv = {}
	function CSv:isDriving(p) return driving[p] == true and cars[p] ~= nil end
	function CSv:rideOf(p) return if driving[p] then cars[p] else nil end
	function CSv:unseat(p) driving[p] = nil end
	function CSv:seat(p, car) driving[p] = true; return true end
	function CSv:root(p) return p.Character and p.Character:FindFirstChild("HumanoidRootPart") end
	function CSv:placeBeside() end
	local Chase = {}
	function Chase:isChased(p) return (p.attrs.Heat or 0) > 0 end
	function Chase:heatOf(p) return p.attrs.Heat or 0 end
	function Chase:setMode(p) p.attrs.Heat = 0 end
	local MS = { skydiveEvent = function(p, kind, data) table.insert(missions, { player = p, kind = kind, data = data }) end }
	local RSv = {}
	function RSv:carry(p) table.insert(radio, { "carry", p }) return true end
	function RSv:uncarry(p) table.insert(radio, { "uncarry", p }) end
	function RSv:handBack(p, car) table.insert(radio, { "handBack", p, car }) end
	local svcs = { DataService = DS, VehicleService = VS, CharacterService = CSv, ChaseService = Chase, MissionService = MS, RadioService = RSv }
	local scriptObj = {
		Name = "SkydiveService",
		Parent = {
			FindFirstChild = function(_, n) return if svcs[n] then { __svc = n } else nil end,
			Parent = { FindFirstChild = function(_, n) return if n == "Lib" then { FindFirstChild = function(_, m) return if m == "Notices" then { __lib = "Notices" } else nil end } else nil end },
		},
	}
	-- ReplicatedStorage: Shared (required by token) and RoadsterAssets.SkyProps.LifeJacket
	local RSto = inst("ReplicatedStorage", "ReplicatedStorage")
	local assets = inst("Folder", "RoadsterAssets")
	assets.Parent = RSto
	local skyProps = inst("Folder", "SkyProps")
	skyProps.Parent = assets
	local template = vestTemplate()
	template.Parent = skyProps
	function RSto:WaitForChild(n)
		if n == "Shared" then
			return { WaitForChild = function(_, m) return { __shared = m } end }
		end
		return self:FindFirstChild(n)
	end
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
				return RSto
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
	local JETT = V3.new(2033, W.Street + 3, 4690)
	local function newCharacter(p, at)
		local char = inst("Model", "Character")
		local root = inst("Part", "HumanoidRootPart")
		root.Position, root.CFrame, root.AssemblyLinearVelocity, root.Anchored = at, CF.new(at), V3.new(0, 0, 0), false
		root.Parent = char
		local torso = inst("Part", "UpperTorso")
		torso.Size, torso.CFrame = V3.new(2, 1.6, 1), CF.new(at + V3.new(0, 1, 0))
		torso.Parent = char
		local hum = inst("Humanoid", "Humanoid")
		hum.Health = 100
		hum.Parent = char
		function char:PivotTo(cf) root.Position = cf.Position; root.CFrame = cf; torso.CFrame = cf end
		char.Parent = ws
		p.Character = char
		return char
	end
	local function mkPlayer(cash: number, chute: boolean, seen: boolean?)
		uid += 1
		local p = inst("Player", "P" .. uid)
		p.UserId = uid
		p.Parent = Players
		p.CharacterRemoving = signal()
		newCharacter(p, JETT)
		profiles[p] = { cash = cash, skydive = { chute = chute, dives = 0, best = 0, hint = false, seen = seen == true } }
		table.insert(players, p)
		Players.PlayerAdded:Fire(p)
		return p
	end
	local function rootOf(p) return p.Character and p.Character:FindFirstChild("HumanoidRootPart") end
	local function tick(n: number?)
		for _ = 1, n or 1 do
			T.now += 0.1
			runDue()
			SD.tick(T.now)
		end
	end
	local function tickTo(t: number) -- (to an os.clock moment)
		while T.now < t - 1e-9 do
			tick(1)
		end
	end
	local function hasVest(p) return p.Character ~= nil and p.Character:FindFirstChild(K.Intro.Vest.Name) ~= nil end
	-- NOTHING LEFT: no skydive attribute, the focus the body's, the root free, no vest, no state in the service
	local ATTRS = { "Skydive", "SkyPaint", "SkyIntro", "SkyCar", "SkyRide", "SkyPad", "SkyArm", "SkyT0", "SkyOff" }
	local function nothingLeft(p, name: string)
		local left = {}
		for _, a in ATTRS do
			if p.attrs[a] ~= nil then
				table.insert(left, a)
			end
		end
		local r = rootOf(p)
		if r and r.Anchored then
			table.insert(left, "root anchored")
		end
		if p.ReplicationFocus ~= nil then
			table.insert(left, "focus")
		end
		if hasVest(p) then
			table.insert(left, "SkyVest")
		end
		if SD.debug(p) ~= nil then
			table.insert(left, "service state")
		end
		check(("D %s: nothing of the skydive is left"):format(name), #left == 0, table.concat(left, ", "))
	end
	local function kinds(p)
		local k = {}
		for _, m in missions do
			if m.player == p then
				k[m.kind] = (k[m.kind] or 0) + 1
			end
		end
		return k
	end
	local function lastMission(p, kind)
		for i = #missions, 1, -1 do
			if missions[i].player == p and missions[i].kind == kind then
				return missions[i].data
			end
		end
		return nil
	end

	-- a dive flown by a pilot through the real judge: the root follows the rules; the server's "ring" is the boost
	local function dive(p, pilot, opts)
		opts = opts or {}
		local root = rootOf(p)
		local st = sent(p, "Skydive", "start")
		local s0 = st[#st]
		local d = opts.d or S.newDive(s0.pos, s0.vel, s0.look, true)
		local got = {}
		local seenMsgs = #net.log
		local steps = 0
		local out = { rings = 0 }
		while p.attrs.Skydive == "Fall" or p.attrs.Skydive == "Canopy" do
			local inp, sw = pilot(d, got)
			if sw == "open" and S.canOpen(d) then
				S.open(d)
				net.handlers.Skydive(p, "open")
			end
			local was = d.phase
			S.step(d, inp, 1 / 60)
			if was == "fall" and d.phase == "canopy" and sw ~= "open" then
				net.handlers.Skydive(p, "open")
			end
			if opts.cheat then
				opts.cheat(d)
			end
			if opts.lateUntil and d.t < opts.lateUntil then
				root.Position = opts.lateAt -- (the client has not had the server's move yet: its body still where it was)
			else
				root.Position = d.p
			end
			root.AssemblyLinearVelocity = d.v
			steps += 1
			if steps % 6 == 0 then
				tick(1)
				for k = seenMsgs + 1, #net.log do
					local m = net.log[k]
					if m.player == p and m.name == "Skydive" and m.args[1] == "ring" then
						got[m.args[2].index] = true
						S.boost(d)
						out.rings += 1
					end
				end
				seenMsgs = #net.log
			end
			if opts.stopAt and d.t >= opts.stopAt then
				break
			end
			if steps > 60 * 600 then
				break
			end
		end
		out.d = d
		return out
	end

	---------------------------------------------------------------- the intro from JETT: the long cut, the take, the hold, the dive
	local a = mkPlayer(0, true)
	local carA = mkCar(a, JETT + V3.new(-12, -0.8, 0), V3.new(0, 0, 1)) -- (parked by the kiosk; the player on foot)
	local ok, why = SD:intro(a, "talk")
	local it = sent(a, "Skydive", "intro")[1]
	check("D from a talk, on foot, the first time: the intro starts, cut \"full\", no skip", ok == true and it ~= nil and it.cut == "full" and it.skip == false and it.pad == nil, why)
	check("D the intro's payload: t0 = SkyIntro = the server time, the apex", it ~= nil and it.t0 == a.attrs.SkyIntro and it.t0 == ws:GetServerTimeNow()
		and (it.apex - K.Launch.Apex).Magnitude < 1e-6)
	check("D the long cut is shown once: profile.skydive.seen set", profiles[a].skydive.seen == true)
	check("D before the fade nothing is taken (the screen is not black yet)", cars[a] == carA and not rootOf(a).Anchored)
	local c0 = T.now
	tickTo(c0 + K.Intro.Fade + 0.05)
	check("D Intro.Fade s in: the car away, the body held where it stands (anchored), the focus still the body's", cars[a] == nil and rootOf(a).Anchored == true
		and (rootOf(a).Position - JETT).Magnitude < 1e-6 and a.ReplicationFocus == nil)
	check("D on foot: the radio is not carried (it was not playing to anyone in the seat)", #radio == 0)
	net.handlers.Skydive(a, "dive")
	net.handlers.Skydive(a, "skip")
	check("D a \"dive\" during the film and a \"skip\" of the long cut: both refused", SD.debug(a) and SD.debug(a).intro == true and a.attrs.Skydive == nil)
	net.handlers.Skydive(a, "open")
	net.handlers.Skydive(a, "cut")
	net.handlers.Skydive(a, "land")
	check("D the dive's own messages do nothing in an intro", SD.debug(a).intro == true)
	tickTo(c0 + K.Intro.Cuts.full - K.Intro.Early - 0.15)
	net.handlers.Skydive(a, "dive")
	check("D a \"dive\" just before Cuts - Early: still refused", a.attrs.Skydive == nil and a.attrs.SkyIntro ~= nil)
	tickTo(c0 + K.Intro.Cuts.full - K.Intro.Early + 0.05)
	net.handlers.Skydive(a, "ready")
	check("D \"ready\" at the hold: the focus moves to the ground far below", a.ReplicationFocus ~= nil and (a.ReplicationFocus.CFrame.Position - K.Stream.Focus).Magnitude < 1e-6)
	local spawnsBefore = #VS.spawned
	net.handlers.Skydive(a, "dive")
	local st = sent(a, "Skydive", "start")[1]
	local pos, vel, look = S.diveStart()
	check("D \"dive\" from Cuts - Early on: the dive starts (Skydive = Fall, SkyIntro gone, SkyPaint the car's)", a.attrs.Skydive == "Fall" and a.attrs.SkyIntro == nil
		and a.attrs.SkyPaint == "red")
	check("D the body at the apex + 3, facing the course, EndSpeed flat; the root free", (rootOf(a).Position - pos).Magnitude < 1e-6 and not rootOf(a).Anchored
		and (rootOf(a).AssemblyLinearVelocity - vel).Magnitude < 1e-6 and rootOf(a).CFrame.LookVector:Dot(look) > 0.999)
	check("D the \"start\" payload: intro = true, auto = true, the start's numbers, 18 rings, the first dive's hint", st ~= nil and st.intro == true and st.auto == true
		and (st.pos - pos).Magnitude < 1e-6 and st.total == 18 and st.hint == true)
	check("D the lifejacket is on the real body (a SkyVest Model: massless, welded, no collisions)", hasVest(a) and (function()
		local v = a.Character:FindFirstChild("SkyVest")
		local okv = true
		for _, x in v:GetDescendants() do
			if x.ClassName == "MeshPart" and (x.Anchored ~= false or x.Massless ~= true or x.CanCollide ~= false or x.CanQuery ~= false or x.CanTouch ~= false) then
				okv = false
			end
		end
		local welds = 0
		for _, x in registry do
			if x.ClassName == "Weld" and not x.destroyed and x.Part0 == a.Character:FindFirstChild("UpperTorso") and x.Parent and x.Parent.Parent == v then
				welds += 1
			end
		end
		return okv and welds == 3
	end)())
	check("D the player's car is put on the islet NOW (while Skydive is set: the radio stays with the diver)", #VS.spawned == spawnsBefore + 1
		and (VS.spawned[#VS.spawned].at.Position - S.carGround("islet").Position).Magnitude < 1e-6 and VS.spawned[#VS.spawned].skydive == "Fall" and cars[a] ~= nil)
	check("D the quest heard the dive begin (bail)", kinds(a).bail == 1)
	check("D the profile counts the dive", profiles[a].skydive.dives == 1 and profiles[a].skydive.hint == true)
	-- the whole dive: the perfect pilot through the real judge
	local res = dive(a, makePilot({ lag = 0, stick = 1 }))
	local e = sent(a, "Skydive", "end")[1]
	check("D a whole dive through the real judge: never judged out, lands on the islet", e ~= nil and e.result == "islet", e and e.result)
	check("D the islet car was not taken for \"another system took the player\"", kinds(a).putback == nil)
	check("D \"end\" adds need = 10 and enough", e ~= nil and e.need == 10 and e.enough == (e.rings >= 10) and e.rings == res.rings, e and e.rings)
	check("D the judge counted as many rings as the flight passed in C (16+)", e ~= nil and e.rings >= 16, e and e.rings)
	check("D after the landing: SkyCar = true, Skydive / SkyPaint gone, the focus the body's, the vest still on", a.attrs.SkyCar == true and a.attrs.Skydive == nil
		and a.attrs.SkyPaint == nil and a.ReplicationFocus == nil and hasVest(a))
	local land = lastMission(a, "land")
	check("D the quest heard the landing with enough and the car's place (its ping)", land ~= nil and land.enough == true and land.car ~= nil
		and (land.car - (S.carGround("islet").Position + V3.new(0, 2.2, 0))).Magnitude < 1e-6)
	check("D the car still waits on the islet (not placed again)", #VS.spawned == spawnsBefore + 1 and cars[a] ~= nil)
	tick(30)
	check("D on foot by the car: the wait goes on (SkyCar stays, nothing told yet)", a.attrs.SkyCar == true and kinds(a).car == nil)
	driving[a] = true -- (the game's own ENTER)
	tick(1)
	local carEv = lastMission(a, "car")
	check("D driving their own car: SkyCar cleared, the quest told (car, enough)", a.attrs.SkyCar == nil and carEv ~= nil and carEv.enough == true and carEv.why == "car")
	check("D ... the radio handed back by name into that car", radio[#radio][1] == "handBack" and radio[#radio][3] == cars[a])
	nothingLeft(a, "after an islet landing and getting into the car")
	check("D no warning from the service in all that", #warns == 0, warns[1])

	---------------------------------------------------------------- JETT again: the short cut, the skip, then a death mid-dive
	driving[a] = nil
	rootOf(a).Position = JETT
	ok = SD:intro(a, "talk")
	it = sent(a, "Skydive", "intro")[2]
	check("D from a talk, later: cut \"run\", skip allowed", ok == true and it.cut == "run" and it.skip == true)
	c0 = T.now
	net.handlers.Skydive(a, "skip")
	check("D a skip before SkipAfter: refused", SD.debug(a).skipped == false)
	tickTo(c0 + K.Intro.SkipAfter + 0.05)
	net.handlers.Skydive(a, "skip")
	check("D a skip after SkipAfter: accepted, the car taken at once, the hold's focus", SD.debug(a).skipped == true and cars[a] == nil and rootOf(a).Anchored
		and a.ReplicationFocus ~= nil)
	net.handlers.Skydive(a, "dive")
	check("D after an accepted skip the dive starts at once", a.attrs.Skydive == "Fall" and #sent(a, "Skydive", "start") == 2)
	dive(a, makePilot({ lag = 0, stick = 1 }), { stopAt = 6 })
	rootOf(a).Parent.FindFirstChildOfClass(rootOf(a).Parent, "Humanoid").Health = 0
	tick(1)
	check("D a death mid-dive: dropped by the next pass (the quest told putback)", kinds(a).putback == 1)
	a.CharacterRemoving:Fire()
	newCharacter(a, V3.new(0, 10, 0))
	nothingLeft(a, "a death mid-dive")

	---------------------------------------------------------------- pad 1: bounce, the radio carried, the hold running out by itself
	local b = mkPlayer(0, true, true)
	local pad1, pad2 = K.Launch.Pads[1], K.Launch.Pads[2]
	local function onPad(p, pad)
		local car = mkCar(p, pad.pos + V3.new(2, 2.2, -1), V3.new(0, 0, 1))
		driving[p] = true
		rootOf(p).Position = car.PrimaryPart.Position + V3.new(-1.3, 0.5, 0)
		return car
	end
	onPad(b, pad1)
	tick(12)
	it = sent(b, "Skydive", "intro")[1]
	check("D a car stopped a second on pad 1: the intro, cut \"bounce\", pad 1, skip allowed", it ~= nil and it.cut == "bounce" and it.pad == 1 and it.skip == true)
	check("D ... the pad's arming ring is gone (SkyPad / SkyArm)", b.attrs.SkyPad == nil and b.attrs.SkyArm == nil)
	local nRadio = #radio
	tick(4)
	check("D the take on the pad: the radio carried (seated), out of the seat, the car away, held", #radio == nRadio + 1 and radio[#radio][1] == "carry" and driving[b] == nil
		and cars[b] == nil and rootOf(b).Anchored)
	local cb = SD.debug(b)
	tickTo(T.now + K.Intro.Cuts.bounce + K.Intro.HoldMax + 0.5)
	check("D nobody pressed SKY DIVE: the dive starts by itself HoldMax s after the hold", b.attrs.Skydive == "Fall" and #sent(b, "Skydive", "start") == 1 and cb.intro == true)
	-- the client not at the apex yet for half a second (the server moved its character): not struck
	-- hands off: the canopy opens itself, the dive ends off the islet: the put-back
	dive(b, function() return nil end)
	local eb = sent(b, "Skydive", "end")[1]
	check("D hands off: put back (the sea, the area or the pier road)", eb ~= nil and (eb.result == "sea" or eb.result == "area" or eb.result == "ground"), eb and eb.result)
	check("D the put-back's fade first, the vest still on under it", #sent(b, "Mission", "fall") == 1 and b.attrs.Skydive == "Back")
	tick(5)
	check("D the put-back: the car at the runway's head, the player in it, the radio handed back", driving[b] == true
		and (cars[b].PrimaryPart.Position - (S.carGround("runway").Position + V3.new(0, 2.2, 0))).Magnitude < 1e-6 and radio[#radio][1] == "handBack")
	nothingLeft(b, "a put-back")
	-- the client late with the server's move: its body still at JETT's for 0.6 s after the start, then at the apex
	local late = mkPlayer(0, true, true)
	SD:intro(late, "talk")
	tick(6)
	net.handlers.Skydive(late, "skip")
	net.handlers.Skydive(late, "dive")
	local apexAt = rootOf(late).Position
	rootOf(late).Position = JETT
	tick(6)
	check("D the body still at JETT's 0.6 s after the start (the client catching up): not judged, no strike", late.attrs.Skydive == "Fall" and SD.debug(late).strikes == 0)
	rootOf(late).Position = apexAt
	dive(late, makePilot({}))
	check("D ... then the dive is judged as any: on the islet", sent(late, "Skydive", "end")[1] ~= nil and sent(late, "Skydive", "end")[1].result == "islet",
		sent(late, "Skydive", "end")[1] and sent(late, "Skydive", "end")[1].result)
	local stuck = mkPlayer(0, true, true)
	SD:intro(stuck, "talk")
	tick(6)
	net.handlers.Skydive(stuck, "skip")
	net.handlers.Skydive(stuck, "dive")
	rootOf(stuck).Position = JETT
	tick(40)
	check("D a client that never gets there (still at JETT's 4 s on): judged from SETTLE_T on: put back", stuck.attrs.Skydive == "Back" or stuck.attrs.Skydive == nil,
		stuck.attrs.Skydive)
	tick(6)
	nothingLeft(stuck, "a client that never reached the apex")
	---------------------------------------------------------------- pad 2: jets
	local c = mkPlayer(0, true, true)
	onPad(c, pad2)
	tick(12)
	it = sent(c, "Skydive", "intro")[1]
	check("D a car stopped on pad 2 (the islet): cut \"jets\", pad 2", it ~= nil and it.cut == "jets" and it.pad == 2)
	tick(1)
	net.handlers.Skydive(c, "dive")
	check("D the jets cut: no dive before its Cuts - Early either", c.attrs.Skydive == nil)

	---------------------------------------------------------------- calling the intro off: race, a death before / after the take, a leave
	tick(3)
	check("D (the take happened on pad 2)", SD.debug(c).taken == true and cars[c] == nil)
	c.attrs.RaceState = "Lobby"
	tick(1)
	check("D a race taking the player mid-intro: \"introEnd\" (taken); no car put down by the skydive (the race places the player)", #sent(c, "Skydive", "introEnd") == 1
		and sent(c, "Skydive", "introEnd")[1].why == "taken" and cars[c] == nil)
	c.attrs.RaceState = nil
	nothingLeft(c, "an intro called off by a race")
	local dd = mkPlayer(0, true, true)
	SD:intro(dd, "talk")
	dd.CharacterRemoving:Fire()
	check("D a reset during the fade (before the take): introEnd (gone), no car put back", sent(dd, "Skydive", "introEnd")[1] ~= nil and sent(dd, "Skydive", "introEnd")[1].why == "gone")
	newCharacter(dd, JETT)
	tick(5)
	nothingLeft(dd, "a reset before the take")
	SD:intro(dd, "talk")
	tick(6)
	check("D (the take happened)", SD.debug(dd).taken == true and rootOf(dd).Anchored)
	local heldRoot = rootOf(dd)
	dd.Character:FindFirstChildOfClass("Humanoid").Health = 0
	tick(1)
	check("D a death after the take: introEnd, the old root unanchored", #sent(dd, "Skydive", "introEnd") == 2 and heldRoot.Anchored == false)
	dd.CharacterRemoving:Fire()
	newCharacter(dd, JETT)
	nothingLeft(dd, "a death after the take")
	local lv = mkPlayer(0, true, true)
	SD:intro(lv, "talk")
	tick(5)
	local lvRoot = rootOf(lv)
	Players.PlayerRemoving:Fire(lv)
	table.remove(players, table.find(players, lv))
	lv.Parent = nil
	tick(3)
	check("D leaving mid-intro: no state left, the root not held", SD.debug(lv) == nil and lvRoot.Anchored == false)

	---------------------------------------------------------------- the refusals (from a talk), each with its notice; nothing set
	local baseline = SD.debugCount()
	local function refuse(name: string, key: string, set: (any) -> (), already: number?)
		local p = mkPlayer(0, true, true)
		set(p)
		local before = p.attrs.SkyIntro
		local okR, whyR = SD:intro(p, "talk")
		check(("D an intro %s: refused (%s), the notice \"%s\", nothing set"):format(name, tostring(whyR), key), okR == false and noticed(p, key) == 1
			and p.attrs.SkyIntro == before and #sent(p, "Skydive", "intro") == (already or 0))
		p.attrs.Heat, p.attrs.RaceState, p.attrs.TutorialActive, p.attrs.Cuffed = nil, nil, nil, nil
	end
	refuse("in a chase", "chase", function(p) p.attrs.Heat = 2 end)
	refuse("in a race", "racing", function(p) p.attrs.RaceState = "Lobby" end)
	refuse("in the tutorial", "tutorial", function(p) p.attrs.TutorialActive = true end)
	refuse("cuffed", "arrest", function(p) p.attrs.Cuffed = true end)
	refuse("with a passenger in the car", "busy", function(p)
		local car = mkCar(p, JETT + V3.new(-8, 0, 0))
		local seat = inst("Seat", "PassengerSeat")
		seat.Occupant = {}
		seat.Parent = car
	end)
	refuse("in a second intro", "busy", function(p) SD:intro(p, "talk") end, 1)
	local np = mkPlayer(90000, false)
	local okN, whyN = SD:intro(np, "talk")
	check("D an intro without a parachute: refused (chute), nothing set", okN == false and whyN == "chute" and np.attrs.SkyIntro == nil)
	local qp = mkPlayer(0, true, true)
	qp.attrs.MissionId = "chiprun"
	onPad(qp, pad1)
	tick(12)
	check("D on a pad in another quest: no intro, the notice \"quest\" once", #sent(qp, "Skydive", "intro") == 0 and noticed(qp, "quest") == 1)
	local fp = mkPlayer(10000, false)
	onPad(fp, pad1)
	tick(12)
	check("D on a pad without a parachute: the pad's card (offer), no intro", #sent(fp, "Skydive", "offer") == 1 and #sent(fp, "Skydive", "intro") == 0)
	profiles[fp].cash = 30000
	net.handlers.Skydive(fp, "buy")
	check("D BUY with the cash: bought once, the intro (bounce) in the same press", profiles[fp].cash == 30000 - K.Shop.Price and profiles[fp].skydive.chute == true
		and #sent(fp, "Skydive", "intro") == 1 and sent(fp, "Skydive", "intro")[1].cut == "bounce")
	note(("refusals: the service's state count %d before, %d after"):format(baseline, SD.debugCount()))

	---------------------------------------------------------------- a short landing, the wait running out; a second start while one ends
	local w = mkPlayer(0, true, true)
	SD:intro(w, "talk")
	tick(6)
	net.handlers.Skydive(w, "skip")
	net.handlers.Skydive(w, "dive")
	-- straight for the islet, no ring sought: few rings
	local toIslet = function(d)
		if d.phase == "fall" then
			if d.p.Y < 700 then
				return nil, "open"
			end
			return { move = V3.new(0, 0, 0), look = d.heading }, nil
		end
		local to = flat(BULL - d.p)
		local h = S.heightOver(d.p)
		if h > to.Magnitude * 0.13 + 6 then
			return { turn = 1, drive = -1 }, nil
		end
		return { turn = math.clamp(S.signedAngle(d.heading, to.Unit) * 2.5, -1, 1), drive = if h < 7 then -1 else 0 }, nil
	end
	dive(w, toIslet)
	local ew = sent(w, "Skydive", "end")[1]
	check("D a dive that skips the rings and lands on the islet: enough = false", ew ~= nil and ew.result == "islet" and ew.enough == false and ew.rings < 10,
		ew and (ew.result .. " " .. tostring(ew.rings)))
	check("D ... SkyCar is set all the same (back in the car to drive on)", w.attrs.SkyCar == true)
	local okBusy = SD:intro(w, "talk")
	check("D a new intro while the car is owed: refused (busy)", okBusy == false)
	tickTo(T.now + K.Intro.CarWait + 0.2)
	local cw = lastMission(w, "car")
	check("D not in the car after Intro.CarWait s: SkyCar cleared, the vest off, the quest told (wait, not enough)", w.attrs.SkyCar == nil and cw ~= nil and cw.why == "wait"
		and cw.enough == false)
	nothingLeft(w, "the wait running out")
	local lw = mkPlayer(0, true, true)
	SD:intro(lw, "talk")
	tick(6)
	net.handlers.Skydive(lw, "skip")
	net.handlers.Skydive(lw, "dive")
	dive(lw, makePilot({ lag = 0.35, stick = 0.7 }))
	check("D (the average pilot through the real judge: islet)", lw.attrs.SkyCar == true, sent(lw, "Skydive", "end")[1] and sent(lw, "Skydive", "end")[1].result)
	lw.CharacterRemoving:Fire()
	local cl = lastMission(lw, "car")
	check("D a reset while the car is owed: SkyCar cleared, the quest told (gone, with its enough)", lw.attrs.SkyCar == nil and cl ~= nil and cl.why == "gone"
		and cl.enough == (sent(lw, "Skydive", "end")[1].rings >= 10))
	newCharacter(lw, V3.new(0, 10, 0))
	nothingLeft(lw, "a reset while the car is owed")
	-- a second start while a put-back is under way
	local pb = mkPlayer(0, true, true)
	SD:intro(pb, "talk")
	tick(6)
	net.handlers.Skydive(pb, "skip")
	net.handlers.Skydive(pb, "dive")
	dive(pb, function() return { move = V3.new(0, 0, -1), look = V3.new(0, 0, -1) } end)
	check("D (dived north into the sea: the put-back's fade under way)", pb.attrs.Skydive == "Back")
	local okPb = SD:intro(pb, "talk")
	check("D a new intro during the put-back: refused (busy)", okPb == false)
	tick(5)
	nothingLeft(pb, "a put-back from an intro dive")

	---------------------------------------------------------------- another system takes the player mid-dive: a race
	local rc = mkPlayer(0, true, true)
	SD:intro(rc, "talk")
	tick(6)
	net.handlers.Skydive(rc, "skip")
	net.handlers.Skydive(rc, "dive")
	dive(rc, makePilot({}), { stopAt = 4 })
	rc.attrs.RaceState = "Lobby"
	tick(1)
	rc.attrs.RaceState = nil
	nothingLeft(rc, "a race taking the player mid-dive")

	---------------------------------------------------------------- the old way in, kept
	local o = mkPlayer(0, true, true)
	local oc = mkCar(o, V3.new(2000, 430, 5300), V3.new(0, 0, 1))
	driving[o] = true
	check("D the old bail-out: refused on the runway (not in the zone)", select(2, SD:canBail(o, oc)) == "zone")
	oc.PrimaryPart.Position = V3.new(2000, 440, 5450)
	oc.PrimaryPart.AssemblyLinearVelocity = V3.new(0, 5, 120)
	check("D the old bail-out: taken in the air in the jump zone, the vest on", SD:canBail(o, oc) == true and SD:bail(o, oc) == true and o.attrs.Skydive == "Fall"
		and cars[o] == nil and hasVest(o))
	check("D ... its start is not an automatic one, nor an intro's", sent(o, "Skydive", "start")[1].auto == false and sent(o, "Skydive", "start")[1].intro == nil)
	local okO = SD:intro(o, "talk")
	check("D an intro mid-dive: refused (busy)", okO == false)
	local edge = mkPlayer(0, true, true)
	local ec = mkCar(edge, V3.new(2000, 400, 5500), V3.new(0, 0, 1))
	driving[edge] = true
	ec.PrimaryPart.AssemblyLinearVelocity = V3.new(0, -40, 100)
	tick(1)
	check("D the edge (SKYDIVE 2b): a car falling in the jump zone bails by itself", edge.attrs.Skydive == "Fall")
	note(("the service: %d remote messages, %d notices, %d cars placed in section D, %d mission events"):format(#net.log, #notices, #VS.spawned, #missions))
end

---------------------------------------------------------------------------------------------------------------------
-- E  THE SKYDIVE PART OF MissionService (skyReset + skydiveEvent, cut out of the staged file, run on fakes)
---------------------------------------------------------------------------------------------------------------------
do
	local src = H.read(H.ST .. "Server/Services/MissionService.lua")
	local a0 = string.find(src, "local function skyReset", 1, true)
	local b0 = string.find(src, "\n---------------------------------------------------------------------------------------------------------------------\n-- Climbs armed", a0, true)
	check("E the skydive block cut out of MissionService", a0 ~= nil and b0 ~= nil)
	if a0 and b0 then
		local chunk = "local states, Config, Net, complete, startPayload, MissionService = ...\n" .. string.sub(src, a0, b0) .. "\nreturn MissionService\n"
		chunk = string.gsub(chunk, "player: Player", "player")
		chunk = string.gsub(chunk, "a: Active", "a")
		chunk = string.gsub(chunk, "kind: string, data: any%?", "kind, data")
		chunk = string.gsub(chunk, "resend: boolean", "resend")
		local luau = require("@lune/luau")
		local states = {}
		local fired = {}
		local completed = 0
		local Config = { Missions = { leapoffaith = { kind = "skydive", need = 10 } } }
		local Net = { fire = function(_, name, kind, data) table.insert(fired, { name, kind, data }) end }
		local function startPayload(a, _m) return { id = a.id, pingAt = a.approach } end
		local function complete(_, st)
			completed += 1
			st.active = nil
		end
		local env = H.env({})
		local fn = luau.load(chunk, { debugName = "MissionService(skydive)", environment = env })
		local MS = fn(states, Config, Net, complete, startPayload, {})
		local p = { attrs = {} }
		function p:SetAttribute(k, v) self.attrs[k] = v end
		local PAD1 = K.Launch.Pads[1].pos
		local function fresh()
			local a = { id = "leapoffaith", kind = "skydive", points = {}, got = {}, count = 0, goal = 10, ring = 1, approach = PAD1 }
			for i = 1, 18 do
				a.points[i] = rings[i].pos
			end
			states[p] = { active = a }
			return a
		end
		local a = fresh()
		MS.skydiveEvent(p, "bail")
		for i = 1, 9 do
			MS.skydiveEvent(p, "ring", { index = i })
		end
		MS.skydiveEvent(p, "ring", { index = 3 })
		check("E nine rings counted once each (a ring twice counts once)", a.count == 9 and p.attrs.MissionGot == 9)
		local n0 = #fired
		MS.skydiveEvent(p, "land", { rings = 9, enough = false, car = V3.new(2200, 3, 3252) })
		check("E a landing with 9: no clear, the rings start again (the start message resent, its ping pad 1)", completed == 0 and a.count == 0 and #fired == n0 + 1
			and fired[#fired][2] == "start" and (fired[#fired][3].pingAt - PAD1).Magnitude < 1e-6)
		for i = 1, 12 do
			MS.skydiveEvent(p, "ring", { index = i })
		end
		local carAt = V3.new(2200, 2.6, 3252)
		MS.skydiveEvent(p, "land", { rings = 12, enough = true, car = carAt })
		check("E a landing with 12: NOT cleared yet (the car first)", completed == 0 and a.carWait == true and states[p].active == a)
		check("E ... the quest's ping moves to the car (the start message, its approach the car), the next try's ping is pad 1 again",
			fired[#fired][2] == "start" and (fired[#fired][3].pingAt - carAt).Magnitude < 1e-6 and (a.approach - PAD1).Magnitude < 1e-6)
		MS.skydiveEvent(p, "car", { enough = true, why = "car" })
		check("E in the car: the clear (its pay and thanks are complete()'s, as every quest)", completed == 1 and states[p].active == nil)
		a = fresh()
		for i = 1, 10 do
			MS.skydiveEvent(p, "ring", { index = i })
		end
		MS.skydiveEvent(p, "land", { rings = 10, enough = true, car = carAt })
		MS.skydiveEvent(p, "car", { enough = true, why = "wait" })
		check("E the wait running out after an enough landing: cleared anyway", completed == 2)
		a = fresh()
		MS.skydiveEvent(p, "car", { enough = true, why = "car" })
		check("E a \"car\" with no enough landing before it: nothing", completed == 2 and states[p].active == a)
		for i = 1, 10 do
			MS.skydiveEvent(p, "ring", { index = i })
		end
		MS.skydiveEvent(p, "land", { rings = 10, enough = true, car = carAt })
		MS.skydiveEvent(p, "putback", { why = "sea" })
		MS.skydiveEvent(p, "car", { enough = true, why = "car" })
		check("E a put-back between the landing and the car: the wait is off, no clear", completed == 2 and a.carWait == nil and a.count == 0)
		states[p] = { active = { id = "chiprun", kind = "deliver", points = {}, got = {}, count = 0, goal = 1 } }
		MS.skydiveEvent(p, "car", { enough = true })
		check("E another quest is never touched", completed == 2)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- F  THE RADIO (the staged RadioService on fakes)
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
	local realSpawn = fakeTask.spawn
	fakeTask.spawn = function() end
	local RS = H.run(H.ST .. "Server/Services/RadioService.lua", env)
	RS:Init()
	RS:Start()
	fakeTask.spawn = realSpawn
	local p = inst("Player", "R")
	p.UserId = 7
	table.insert(players, p)
	local char = inst("Model", "Character")
	local root = inst("Part", "HumanoidRootPart")
	root.Parent = char
	p.Character = char
	local current = nil
	local function newCar()
		if current and not current.destroyed then
			current:Destroy() -- (VehicleService:spawn takes the old car away first: one car a player)
		end
		local car = inst("Model", "Roadster_7")
		car.Parent = true
		car.PrimaryPart = inst("Part", "Chassis")
		car.attrs.Owner = 7
		current = car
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
	handlers.RadioPower(p, true)
	local snd = soundOf(car1.PrimaryPart)
	snd.TimePosition = 42.5
	check("F the take carries the playing radio into the body", RS:carry(p) == true and snd.Parent == root and snd.IsPlaying)
	car1:Destroy()
	p.attrs.SkyIntro = 5000
	p.attrs.Skydive = "Fall" -- (the dive started)
	local isletCar = newCar() -- (the islet's car, put down at the dive's start)
	check("F the islet car spawning mid-dive does NOT take the carried radio: the song plays on in the body", snd.Parent == root and snd.IsPlaying and not snd.destroyed
		and soundOf(isletCar.PrimaryPart) ~= nil and soundOf(isletCar.PrimaryPart).IsPlaying ~= true)
	p.attrs.SkyIntro, p.attrs.Skydive, p.attrs.SkyCar = nil, nil, true -- (landed: the car owed)
	snd.TimePosition = 61
	local again = newCar() -- (a CALL CAR while the car is owed: still held)
	check("F while SkyCar is set a new car does not take it either", snd.Parent == root and not snd.destroyed)
	p.attrs.SkyCar = nil
	RS:handBack(p, again)
	local snd2 = soundOf(again.PrimaryPart)
	check("F handBack: the same song at the same second in the car, the carried Sound gone", snd2 ~= nil and snd2.IsPlaying and snd2.SoundId == snd.SoundId
		and snd2.TimePosition == 61 and again.attrs.RadioOn == true and snd.destroyed)
	RS:handBack(p, again)
	check("F handBack with nothing carried: nothing happens", soundOf(again.PrimaryPart) == snd2 and snd2.IsPlaying)
	check("F outside a skydive: carry, then a new car takes it back by itself (as before)", RS:carry(p) == true and (function()
		local car4 = newCar()
		local s4 = soundOf(car4.PrimaryPart)
		return s4 ~= nil and s4.IsPlaying and s4.SoundId == snd2.SoundId
	end)())
end

---------------------------------------------------------------------------------------------------------------------
-- G  THE MARKED LINES IN THE SERVICES THAT CHANGE BY HUNKS (read, not run)
---------------------------------------------------------------------------------------------------------------------
do
	local function has(rel: string, ...: string)
		local src = H.read(H.ST .. rel)
		for _, needle in { ... } do
			check(("G %s holds: %s"):format(rel, string.sub(needle, 1, 80)), string.find(src, needle, 1, true) ~= nil)
		end
	end
	has("Server/Services/ChaseService.lua",
		'if player:GetAttribute("Skydive") ~= nil or player:GetAttribute("SkyRide") ~= nil or player:GetAttribute("SkyIntro") ~= nil then',
		'(player:GetAttribute("Skydive") ~= nil or player:GetAttribute("SkyRide") ~= nil or player:GetAttribute("SkyIntro") ~= nil) then')
	has("Server/Services/CharacterService.lua",
		'return player:GetAttribute("Skydive") ~= nil or player:GetAttribute("SkyRide") ~= nil or player:GetAttribute("SkyIntro") ~= nil',
		'if player:GetAttribute("SkyRide") ~= nil or player:GetAttribute("SkyIntro") ~= nil then',
		'if diving(player) then -- SKYDIVE 3 2026-11-26: no ENTER')
	has("Server/Services/ActivityService.lua", 'or p:GetAttribute("SkyRide") or p:GetAttribute("SkyIntro") then')
	has("Server/Services/VehicleService.lua", 'or player:GetAttribute("Skydive") ~= nil or player:GetAttribute("SkyIntro") ~= nil) then', "local function skyBusy(player: Player): boolean")
	has("Server/Services/MissionService.lua", "skyIntro(player) -- SKYDIVE 3 2026-11-26: the intro right after the accept", "skyIntro(player) -- SKYDIVE 3 2026-11-26: LEAP OF FAITH's own card",
		'elseif kind == "car" then', "a.approach = K.Launch.Pads[1].pos", "carWait: boolean?")
	has("Server/Services/RadioService.lua", "function RadioService:handBack(player: Player, car: Model?)", "local function skyHolds(player: Player): boolean")
	has("Shared/NetDefs.lua", 'Skydive = { rate = 6, args = { "string" } },', '("intro", { cut = "full" | "run" | "bounce" | "jets"')
	-- every staged file (S's) compiles; every pre file is untouched (= the project's src as staged)
	local luau = require("@lune/luau")
	for _, rel in { "Shared/SkydiveConfig.lua", "Shared/Skydive.lua", "Shared/NetDefs.lua", "Server/Services/SkydiveService.lua", "Server/Services/MissionService.lua",
		"Server/Services/CharacterService.lua", "Server/Services/ChaseService.lua", "Server/Services/ActivityService.lua", "Server/Services/VehicleService.lua",
		"Server/Services/RadioService.lua" } do
		local okC, err = pcall(luau.compile, H.read(H.ST .. rel))
		check("G compiles: " .. rel, okC, err)
	end
	for _, rel in { "build/66b_quests_skydive.lua", "build/81_skydive_launch.lua" } do
		local okC, err = pcall(luau.compile, H.read(H.WORK .. "fixes/stage_skydive3/" .. rel))
		check("G compiles: " .. rel, okC, err)
	end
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
print(("v3_skydive_sim: %d passed, %d failed"):format(pass, fail))
if fail > 0 then
	process.exit(1)
end
