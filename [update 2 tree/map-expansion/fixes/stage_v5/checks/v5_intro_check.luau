--!nocheck
-- fixes/stage_v5/checks/v5_intro_check.luau (V5 2026-11-28, job F of reports/V5_design.md; Lune 0.10.5): the films' check, carried
-- from fixes/stage_a2/checks/a2_intro_check.luau onto the stage fixes/stage_v5/src (a module the stage does not hold is read from
-- the project's src), every section of it kept where it still holds, the re-cut added. NOT Roblox: no engine, no parts; a
-- standard 5-stud R15 stands in for the player's avatar, the Roadster's bonnet as a plane, DriverPose's seat for the seat.
--   lune run "<MX>/fixes/stage_v5/checks/v5_intro_check.luau"      (prints each failed check and the counts; exit 1 on a fail)
-- V5 ROUND 3 2026-11-28 (reports/V5_F.md "ROUND 3"): SHOT G REWORKED (a real walk and sit, G = Clips.GetIn.Len s). This
-- check's numbers for G follow it: the cuts' lengths are taken from the shots (full = 17.0 + G, event = 5.6 + 17.0 + G: the
-- config's two rows are another writer's and are set to that here before the plans are made; a note says what the staged
-- file holds), section K re-written for the new G (its own check in depth: v5_g_check.luau), L8's G cues from the take's own
-- foot plants and moments, L7 "ids 0" forces the ids to 0 in this check's own copy of the config (they are filled now).
--   A  the sums (full 17.0 + G, event 5.6 + 17.0 + G, run / bounce / jets unchanged), the orders, S's Intro.Cuts
--   B  the car's path: continuous in every shot and across every cut but a new place (full G>B, event E2>E4)
--   C  the lens: never in the car or the castle, never through the castle, the car in frame in every outside shot
--   D  forward kinematics: the standing copy at A1|A2|A3|A4|G, THE SWAP (every limb part <= 0.05), the driver at every cut
--   E  the vest: continuous at its stages, on the torso from Settled (both cuts)
--   F  the castle: squash = squashAt(t - contact), 1 before, deepest 1 - Squash, 1 by SquashEnd
--   G  into the hold
--   H  sound rows: every fallback a CineSounds row, every sfx a SkydiveConfig.Sfx row
--   I  the sky (SKYDIVE 4's), unchanged
--   J  the event cut: E4 brakes to the runway's head, the convoy in E2 / E4 only, B .. the hold identical in every cut, the
--      streaming spots within FilmFocus's reach, the car >= 9 % of the frame in E2 / E4 / G
--   K  shot G: the walk clear of the car, the door's timing, the engine, who is shown when, the whole car in G's frame
--   L  the sound's flow (F18): levels continuous across cuts, no loop moves > 0.15 in 0.1 s, never silent, cues >= 0.05 s
--      after a cut, no one-shot restarted under its own tail, the id-0 fallbacks and the filled ids, the cue times of
--      reports/V5_sounds.md section 3
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local process = require("@lune/process")

local ROOT = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/"
local ST = ROOT .. "[update 2 tree/map-expansion/fixes/stage_v5/src/"
local SRC = ROOT .. "src/"

local V3r, CFr = roblox.Vector3, roblox.CFrame
local Vector3 = setmetatable({ xAxis = V3r.new(1, 0, 0), yAxis = V3r.new(0, 1, 0), zAxis = V3r.new(0, 0, 1), zero = V3r.new(0, 0, 0), one = V3r.new(1, 1, 1) }, { __index = V3r })
local function lookAt(at, target, up)
	local look = (target - at).Unit
	local right = look:Cross(up or V3r.new(0, 1, 0))
	if right.Magnitude < 1e-6 then
		right = look:Cross(V3r.new(0, 0, 1))
	end
	right = right.Unit
	return CFr.fromMatrix(at, right, right:Cross(look), -look)
end
local CFrame = setmetatable({ lookAt = lookAt, identity = CFr.new() }, { __index = CFr })
local V3, CF = Vector3.new, CFrame.new

local function read(p: string): string
	return (string.gsub(fs.readFile(p), "\r", ""))
end
local function typeofX(v: any): string
	local t = type(v)
	if t == "userdata" or t == "vector" then
		local okC, look = pcall(function() return v.LookVector end)
		if okC and look ~= nil then
			return "CFrame"
		end
		local okV, mag = pcall(function() return v.Magnitude end)
		if okV and type(mag) == "number" then
			return "Vector3"
		end
	end
	return t
end
local BASE = {
	math = math, string = string, table = table, pairs = pairs, ipairs = ipairs, next = next, type = type, tostring = tostring, tonumber = tonumber,
	select = select, pcall = pcall, error = error, assert = assert, setmetatable = setmetatable, getmetatable = getmetatable, print = print,
	unpack = unpack, os = os, typeof = typeofX, warn = function() end, Vector3 = Vector3, CFrame = CFrame, utf8 = utf8,
	Color3 = roblox.Color3, Vector2 = roblox.Vector2, UDim2 = roblox.UDim2,
}
local mods = {}
local function load(dir: string, name: string, envExtra: any?): any
	local key = dir .. name
	if mods[key] ~= nil and not envExtra then
		return mods[key]
	end
	local scriptObj = { Name = name, Parent = { WaitForChild = function(_, n) return { __name = n, __dir = dir } end, FindFirstChild = function(_, n) return { __name = n, __dir = dir } end } }
	local env = table.clone(BASE)
	env.script = scriptObj
	env.require = function(tok)
		return load(tok.__dir, tok.__name)
	end
	env.game = { GetService = function() return {} end }
	local path = dir .. name .. ".lua"
	if not fs.isFile(path) and string.sub(dir, 1, #ST) == ST then
		path = SRC .. string.sub(dir, #ST + 1) .. name .. ".lua"
	end
	local fn = luau.load(read(path), { debugName = name, environment = env })
	local m = fn()
	if not envExtra then
		mods[key] = m
	end
	return m
end
local K = load(ST .. "Shared/", "SkydiveConfig")
local CUTS_FILE = { full = K.Intro.Cuts.full, event = K.Intro.Cuts.event } -- V5 ROUND 3: as the staged config has them now
local Intro = load(ST .. "Shared/", "SkydiveIntro")
local Clips = Intro.Clips
-- V5 ROUND 3 2026-11-28: the two cuts with shot G, from the shots themselves
local G_LEN = Intro.Shots.G.len
K.Intro.Cuts.full = 17.0 + G_LEN
K.Intro.Cuts.event = 5.6 + 17.0 + G_LEN
local Rig = load(SRC .. "Shared/AdminAbuse/", "CineRig")
local DP = load(ST .. "Shared/", "DriverPose")
local Sky = load(ST .. "Shared/", "Skydive")
local SKY_RINGS = {}
local FIRST = nil
for i, r in Sky.rings() do
	if r.stage == "sky" then
		table.insert(SKY_RINGS, r)
		if not FIRST or (r.index or i) < (FIRST.index or 1e9) then
			FIRST = r
		end
	end
end
local RINGS = if FIRST then { FIRST.cf.Position } else nil

local pass, fail = 0, 0
local fails = {}
local function check(name: string, ok: any, detail: any?)
	if ok then
		pass += 1
	else
		fail += 1
		table.insert(fails, name .. (if detail ~= nil then "  (" .. tostring(detail) .. ")" else ""))
	end
end
local notes = {}
local function note(s: string)
	table.insert(notes, s)
end
local function vstr(v): string
	return ("(%.2f, %.2f, %.2f)"):format(v.X, v.Y, v.Z)
end
local RAD = math.rad

---------------------------------------------------------------------------------------------------------------------
-- a standard R15 (scale 1): joint C0 / C1 (rotations identity); legs added for THE SWAP (GUESS: Roblox's default R15's
-- rig attachments, rounded)
---------------------------------------------------------------------------------------------------------------------
local J = {
	Root = { "HumanoidRootPart", "LowerTorso", V3(0, -1, 0), V3(0, -0.2, 0) },
	Waist = { "LowerTorso", "UpperTorso", V3(0, 0.2, 0), V3(0, -0.8, 0) },
	Neck = { "UpperTorso", "Head", V3(0, 0.8, 0), V3(0, -0.5, 0) },
	RightShoulder = { "UpperTorso", "RightUpperArm", V3(1, 0.563, 0), V3(-0.5, 0.42, 0) },
	RightElbow = { "RightUpperArm", "RightLowerArm", V3(0, -0.334, 0), V3(0, 0.259, 0) },
	RightWrist = { "RightLowerArm", "RightHand", V3(0, -0.501, 0), V3(0, 0.125, 0) },
	LeftShoulder = { "UpperTorso", "LeftUpperArm", V3(-1, 0.563, 0), V3(0.5, 0.42, 0) },
	LeftElbow = { "LeftUpperArm", "LeftLowerArm", V3(0, -0.334, 0), V3(0, 0.259, 0) },
	LeftWrist = { "LeftLowerArm", "LeftHand", V3(0, -0.501, 0), V3(0, 0.125, 0) },
	RightHip = { "LowerTorso", "RightUpperLeg", V3(0.5, -0.2, 0), V3(0, 0.42, 0) },
	RightKnee = { "RightUpperLeg", "RightLowerLeg", V3(0, -0.333, 0), V3(0, 0.261, 0) },
	RightAnkle = { "RightLowerLeg", "RightFoot", V3(0, -0.547, 0), V3(0, 0.101, 0) },
	LeftHip = { "LowerTorso", "LeftUpperLeg", V3(-0.5, -0.2, 0), V3(0, 0.42, 0) },
	LeftKnee = { "LeftUpperLeg", "LeftLowerLeg", V3(0, -0.333, 0), V3(0, 0.261, 0) },
	LeftAnkle = { "LeftLowerLeg", "LeftFoot", V3(0, -0.547, 0), V3(0, 0.101, 0) },
}
local CHILD = {}
for name, j in J do
	CHILD[j[2]] = name
end
local LIMBS = {}
for _, j in J do
	table.insert(LIMBS, j[2])
end
table.sort(LIMBS)
-- V5 ROUND 3 2026-11-28: this body's joints as the controller hands them to the plan (ctx.set.chains / sizes: shot G's walk
-- and sit are solved for the body that plays them)
local CHAINS, SIZES = {}, { foot = V3(1, 0.3, 1), head = V3(1.2, 1.2, 1.2) }
for part, names in Clips.RigChains do
	local list = {}
	for _, n in names do
		table.insert(list, { CF(J[n][3]), n, CF(J[n][4]):Inverse() })
	end
	CHAINS[part] = list
end
-- a part's frame: root, the joints' angles from `anglesOf(jointName) -> CFrame` (Transform)
local function fkWith(part: string, root, anglesOf): any
	local chain = {}
	local p = part
	while p ~= "HumanoidRootPart" do
		local name = CHILD[p]
		table.insert(chain, 1, name)
		p = J[name][1]
	end
	local cf = root
	for _, name in chain do
		local j = J[name]
		cf = cf * CF(j[3]) * anglesOf(name) * CF(j[4]):Inverse()
	end
	return cf
end
local function clipAngles(clip, t, base)
	return function(name)
		local a = (base and base[name]) or CF()
		local tr = clip and clip.tracks[name]
		if tr then
			local rx, ry, rz = Rig.sample(tr, t)
			a = a * CFrame.Angles(RAD(rx), RAD(ry), RAD(rz))
		end
		return a
	end
end
local function fkPart(part: string, clip: any, t: number, root, base: any?): any
	return fkWith(part, root, clipAngles(clip, t, base))
end
-- the standing copy at film time t (the controller's makeFK): root by standRoot, the take by standClip
local function standFK(plan, part, t)
	local clip, ct = Intro.standClip(plan, t)
	return fkPart(part, clip, ct, Intro.standRoot(plan, t))
end
-- the seated copy at film time t (CineCast.seated + rig:play(plan.seat) + rig:place(car * rig.seat)): its seat = plan.seatSpec
local function seatFK(plan, part, t)
	local seat = plan.seatSpec
	local clip = plan.seat
	local tt = Clips.seatTime(clip, t)
	local root = Intro.car(plan, t).cf * seat.root
	local off = clip.tracks.Offset
	if off then
		local ox, oy, oz = Rig.sample(off, tt)
		root = root * CF(ox, oy, oz)
	end
	return fkPart(part, clip, tt, root, seat.base)
end
local GRIP = CF(0, -0.15, 0)

-- the seat: DriverPose's, a standard body (hip 1.0 under the root, thigh 0.5 thick): what CineCast gives a 5-stud R15
local SEAT = { root = DP.rootIn({ hipDrop = 1.0, thighHalf = 0.5, headUp = 2.2, r6 = false }, 1), base = DP.pose(false, DP.RECLINE, false) }

---------------------------------------------------------------------------------------------------------------------
-- the sets: "full" on a flat street by the kiosk (the player facing east), "event" FIXED at the runway's head (the car stays,
-- the copy and the vest move along its length); the Roadster's bonnet as a plane (RoadsterGeometry's hood line)
---------------------------------------------------------------------------------------------------------------------
local GROUND = 420.4
local function hoodY(x: number, z: number): number
	local zz = math.clamp((z + 8) / 4.4, 0, 1)
	return 1.45 + 1.6 * zz + 0.08 * math.clamp(math.abs(x) / 2.9, 0, 1)
end
local function makeSet(cut: string)
	local car0, body0
	if cut == "event" then
		car0 = Intro.eventSetCar()
		body0 = car0 * Intro.BodyInCar
	else
		local playerAt = V3(2026, GROUND, 4690)
		body0 = CFrame.lookAt(playerAt, playerAt + V3(1, 0, 0))
		car0 = body0 * Intro.BodyInCar:Inverse()
	end
	local set = { car = car0, body = body0, standY = 3, points = {}, chains = CHAINS, sizes = SIZES }
	local ctx = { apex = K.Launch.Apex, facing = Intro.facing(nil), set = set, rings = RINGS, seat = SEAT, convoy = 4 }
	local plan0 = Intro.plan(cut, ctx)
	local a0 = plan0.take
	local grip = (standFK(plan0, "RightHand", a0 + Clips.Times.Grab) * GRIP).Position
	local n = V3(0, 1, 0)
	local car = car0
	local rest
	for _ = 1, 3 do
		rest = Intro.vestRest(body0, grip, n, 1)
		local back = rest * V3(0, 0, Intro.Vest.Thick)
		local function f(dz)
			local l = (car0 * CF(0, 0, dz)):PointToObjectSpace(back)
			return l.Y - hoodY(l.X, l.Z)
		end
		local lo, hi = -3, 3
		local flo = f(lo)
		for _ = 1, 40 do
			local mid = (lo + hi) / 2
			local fm = f(mid)
			if (fm <= 0) == (flo <= 0) then
				lo, flo = mid, fm
			else
				hi = mid
			end
		end
		car = car0 * CF(0, 0, (lo + hi) / 2)
		local l = car:PointToObjectSpace(back)
		local e = 0.15
		local dx = (hoodY(l.X + e, l.Z) - hoodY(l.X - e, l.Z)) / (2 * e)
		local dz = (hoodY(l.X, l.Z + e) - hoodY(l.X, l.Z - e)) / (2 * e)
		n = car:VectorToWorldSpace(V3(-dx, 1, -dz).Unit)
	end
	rest = Intro.vestRest(body0, grip, n, 1)
	if cut == "event" then
		-- (the controller's fixed set: the car stays, the copy and the vest move back along it)
		local back = car0 * car:Inverse()
		set.body = back * body0
		rest = back * rest
		set.car = car0
	else
		set.car = car
	end
	set.vestRest = rest
	local plan1 = Intro.plan(cut, ctx)
	set.points = {
		vest = rest.Position,
		chest = standFK(plan1, "UpperTorso", a0 + 2.8).Position,
		waist = (standFK(plan1, "UpperTorso", a0 + Clips.Times.Click) * CF(0, -0.62, -0.62)).Position,
		head = standFK(plan1, "Head", a0 + 6.45).Position,
	}
	local backP = rest * V3(0, 0, Intro.Vest.Thick)
	local l = set.car:PointToObjectSpace(backP)
	check(("D %s: the vest lies on the bonnet (within 0.02)"):format(cut), math.abs(l.Y - hoodY(l.X, l.Z)) < 0.02, l.Y - hoodY(l.X, l.Z))
	check(("D %s: the vest's back is on the bonnet's plane"):format(cut), math.abs(l.X) < 2.9 and l.Z > -8 and l.Z < -3.6, vstr(l))
	if cut == "event" then
		local c = set.car.Position
		check("D event: the set's car is at Car.Runway, facing the bouncer", math.abs(c.X - K.Car.Runway.x) < 1e-6 and math.abs(c.Z - K.Car.Runway.z) < 1e-6
			and (set.car.LookVector - V3(0, 0, 1)).Magnitude < 1e-6, vstr(c))
		note(("event set: the copy moved %.2f along the car (the car fixed at the runway's head)"):format(car0:PointToObjectSpace(set.body.Position).Z - Intro.BodyInCar.Position.Z))
	end
	return ctx
end

---------------------------------------------------------------------------------------------------------------------
-- the plans
---------------------------------------------------------------------------------------------------------------------
local pad1 = K.Launch.Pads[1].pos
local pad2 = K.Launch.Pads[2].pos
local plans = {
	full = Intro.plan("full", makeSet("full")),
	run = Intro.plan("run", { apex = K.Launch.Apex, facing = Intro.facing(nil), rings = RINGS }),
	bounce = Intro.plan("bounce", { apex = K.Launch.Apex, facing = Intro.facing(1), start = CFrame.lookAt(V3(pad1.X + 1.5, pad1.Y, pad1.Z - 3), V3(pad1.X + 1.5, pad1.Y, pad1.Z + 10)), rings = RINGS }),
	jets = Intro.plan("jets", { apex = K.Launch.Apex, facing = Intro.facing(2), start = CFrame.lookAt(pad2, pad2 + V3(1, 0, 0.3)), rings = RINGS }),
	event = Intro.plan("event", makeSet("event")),
}
check("A the event cut found its road (no fallback)", plans.event.cut == "event" and plans.event.fellBack == nil, plans.event.fellBack)

-- A  the sums and the orders
local WANT = { full = 17.0 + G_LEN, event = 5.6 + 17.0 + G_LEN, run = 9.0, bounce = 7.0, jets = 6.0 } -- V5 ROUND 3 (were 20.2 / 25.8)
for _, cut in { "full", "event" } do
	if math.abs((CUTS_FILE[cut] or -1) - WANT[cut]) > 1e-6 then
		note(("TO SET: SkydiveConfig.Intro.Cuts.%s = %.2f (the staged file has %s; this check ran on %.2f)"):format(cut, WANT[cut], tostring(CUTS_FILE[cut]), WANT[cut]))
	end
end
for cut, plan in plans do
	local want = Intro.cutLength(cut)
	check(("A cut %s's shots add up to Intro.Cuts.%s (%.2f)"):format(cut, cut, want), math.abs(plan.length - want) < 1e-6, plan.length)
	check(("A cut %s is %.1f s (the design's; with shot G as it is now)"):format(cut, WANT[cut]), math.abs(plan.length - WANT[cut]) < 1e-6, plan.length)
	check(("A Intro.Cuts.%s is %.1f (set from the shots for this check where G changed it)"):format(cut, WANT[cut]), math.abs((K.Intro.Cuts[cut] or -1) - WANT[cut]) < 1e-6, K.Intro.Cuts[cut])
	check(("A cut %s has no D2 warning"):format(cut), plan.warn == nil, plan.warn)
	for _, s in plan.shots do
		check(("A %s %s has a job and a length > 0"):format(cut, s.id), type(s.job) == "string" and #s.job > 0 and s.len > 0)
	end
	local ids = {}
	for _, s in plan.shots do
		table.insert(ids, ("%s %.2f"):format(s.id, s.len))
	end
	note(("cut %-6s %5.2f s: %s"):format(cut, plan.length, table.concat(ids, ", ")))
end
local function order(p)
	local o = {}
	for _, s in p.shots do
		table.insert(o, s.id)
	end
	return table.concat(o, " ")
end
check("A full's order A1 A2 A3 A4 G B C D1 D2", order(plans.full) == "A1 A2 A3 A4 G B C D1 D2", order(plans.full))
check("A event's order E2 E4 A1 A2 A3 A4 G B C D1 D2", order(plans.event) == "E2 E4 A1 A2 A3 A4 G B C D1 D2", order(plans.event))
check("A run / bounce / jets unchanged", order(plans.run) == "B C D1 D2" and order(plans.bounce) == "Cb D1 D2" and order(plans.jets) == "C2 D1 D2")
local sums = Intro.sums()
for cut, row in sums do
	check(("A SkydiveIntro.sums() %s: the plan's length = Intro.Cuts"):format(cut), math.abs(row[1] - row[2]) < 1e-6, ("%s / %s"):format(tostring(row[1]), tostring(row[2])))
end
check("A E1 / E3 gone from the shots and the lenses", Intro.Shots.E1 == nil and Intro.Shots.E3 == nil and Intro.Cam.E1 == nil and Intro.Cam.E3 == nil
	and Intro.ScreenFace == nil and Clips.Call == nil and Intro.N.Event.E1 == nil and Intro.N.Event.E3 == nil and Intro.N.EventRun == nil)

-- B  the car's path
local DT = 1 / 240
for cut, plan in plans do
	local prev = nil
	local worst, worstAt = 0, nil
	local cutJumps = {}
	local peak = 0
	for i = 0, math.floor((plan.length + 1.5) / DT) do
		local t = i * DT
		local st = Intro.car(plan, t)
		if prev and prev.shown and st.shown then
			local d = (st.centre - prev.st.centre).Magnitude
			local _, i0 = Intro.shotAt(plan, prev.t)
			local _, i1 = Intro.shotAt(plan, t)
			local pair = plan.shots[i0].id .. ">" .. plan.shots[i1].id
			-- (a new place: full's G>B (the player's spot -> the runway), the event's E2>E4 (the rock -> the avenue))
			local scene = (cut == "full" and pair == "G>B") or pair == "E2>E4"
			if not scene and t < plan.length then
				peak = math.max(peak, d / DT)
			end
			local allow = math.max(prev.st.vel.Magnitude, st.vel.Magnitude) * DT * 1.5 + 0.05
			local bad = d > allow
			if i0 == i1 or t >= plan.length then
				if bad and d > worst then
					worst, worstAt = d, ("%s at %.3f: %.3f over %.3f"):format(plan.shots[i1].id, t, d, allow)
				end
			else
				table.insert(cutJumps, { pair, d, bad and not scene, allow })
			end
		end
		prev = { t = t, st = st, shown = st.shown }
	end
	check(("B cut %s: the car's path has no jump inside a shot"):format(cut), worst == 0, worstAt)
	local parts = {}
	for _, j in cutJumps do
		check(("B cut %s: the car continuous across %s (or a new place)"):format(cut, j[1]), not j[3], ("%.2f studs, %.2f allowed"):format(j[2], j[4]))
		table.insert(parts, ("%s %.2f"):format(j[1], j[2]))
	end
	note(("cut %-6s car: peak %.0f studs/s; steps at the cuts: %s"):format(cut, peak, table.concat(parts, ", ")))
	if plan.ev.contact then
		local C = plan.byId.C or plan.byId.Cb
		check(("B cut %s: the contact and the release are inside the bounce shot"):format(cut), plan.ev.contact > C.t and plan.ev.release < C.t + C.len)
		local st = Intro.car(plan, plan.ev.contact)
		local front = st.cf * V3(0, 0, -Intro.N.FrontAxle)
		check(("B cut %s: the front wheels are at the mat's near edge at the contact"):format(cut), math.abs(front.Z - Intro.N.MatNear) < 0.05, front.Z)
	end
	local hold = Intro.car(plan, plan.length + 0.001)
	local roof = (hold.cf * V3(0, 4, 0)).Y
	check(("B cut %s: the dive's start (apex + 3) is over the hold car's roof"):format(cut), plan.apex.Y + 3 > roof + 1, roof)
end

-- C  the lens
local CASTLE_C = V3(2000, GROUND - K.Intro.Bouncer.Sink + 18.42 / 2, K.Intro.Bouncer.Centre.Z)
local CASTLE_H = V3(26.64 / 2, 18.42 / 2, 37.95 / 2)
local function inBox(p, cf, half)
	local l = cf:PointToObjectSpace(p)
	return math.abs(l.X) <= half.X and math.abs(l.Y) <= half.Y and math.abs(l.Z) <= half.Z
end
local function segHitsBox(a, b, centre, half)
	local tmin, tmax = 0, 1
	local d = b - a
	for _, ax in { "X", "Y", "Z" } do
		local lo, hi = centre[ax] - half[ax], centre[ax] + half[ax]
		local o, dd = a[ax], d[ax]
		if math.abs(dd) < 1e-9 then
			if o < lo or o > hi then
				return false
			end
		else
			local t1, t2 = (lo - o) / dd, (hi - o) / dd
			if t1 > t2 then
				t1, t2 = t2, t1
			end
			tmin, tmax = math.max(tmin, t1), math.min(tmax, t2)
			if tmin > tmax then
				return false
			end
		end
	end
	return true
end
local CAR_HALF = V3(3.9, 2.15, 8.1)
local function frameSize(cam, fov, p)
	local l = cam:PointToObjectSpace(p)
	local depth = -l.Z
	local tanV = math.tan(RAD(fov) / 2)
	local inF = depth > 0 and math.abs(l.Y / depth) <= tanV and math.abs(l.X / depth) <= tanV * 16 / 9
	return inF, if depth > 0 then 16 / (2 * depth * tanV) else 0
end
for cut, plan in plans do
	local insideCar, insideCastle, through, offFrame = {}, {}, {}, {}
	local holdSize, smallest = 0, math.huge
	local perShot = {}
	for i = 0, math.floor((plan.length + 3) / (1 / 60)) do
		local t = i / 60
		local cam, fov = Intro.camera(plan, t)
		local st = Intro.car(plan, t)
		local shot = Intro.shotAt(plan, t)
		local id = if t >= plan.length then "Hold" else shot.id
		local box = st.cf * CF(0, 2.15, 0)
		if st.shown and inBox(cam.Position, box, CAR_HALF) then
			local l = st.cf:PointToObjectSpace(cam.Position)
			local overHood = l.Z > -8 and l.Z < -3.6 and math.abs(l.X) < 2.9 and l.Y > hoodY(l.X, l.Z) + 0.6
			if not overHood then
				insideCar[id] = true
			end
		end
		if inBox(cam.Position, CF(CASTLE_C), CASTLE_H) then
			insideCastle[id] = true
		end
		if string.sub(id, 1, 1) == "A" and st.shown then
			local P = plan.ctx.set.points
			local target = if id == "A1" then P.vest elseif id == "A2" then P.chest elseif id == "A3" then P.waist else P.head
			for k = 1, 19 do
				local p = cam.Position:Lerp(target, k / 20)
				local l = st.cf:PointToObjectSpace(p)
				if math.abs(l.Z) < 8 and math.abs(l.X) < 3.8 then
					local top = if l.Z < -3.6 then hoodY(l.X, l.Z) + 0.05 else 4.1
					if l.Y < top and not (id == "A1" and k >= 18) then
						through[id .. " (the car's body)"] = true
					end
				end
			end
		end
		local outside = string.sub(id, 1, 1) ~= "A"
		if outside and st.shown then
			if segHitsBox(cam.Position, st.centre, CASTLE_C, CASTLE_H) and not inBox(st.centre, CF(CASTLE_C), CASTLE_H) then
				through[id] = true
			end
			local inF, size = frameSize(cam, fov, st.centre)
			local exits = (id == "C" or id == "Cb" or id == "C2") and t > shot.t + shot.len - 0.6
			if not inF and not exits then
				offFrame[id] = (offFrame[id] or 0) + 1
			end
			if id == "Hold" then
				holdSize = math.max(holdSize, size)
			end
			if inF then
				smallest = math.min(smallest, size)
				local ps = perShot[id]
				if not ps or size < ps.size then
					perShot[id] = { size = size, t = t }
				end
			end
		end
	end
	for id in insideCar do
		check(("C cut %s %s: the lens never inside the car"):format(cut, id), false)
	end
	for id in insideCastle do
		check(("C cut %s %s: the lens never inside the castle"):format(cut, id), false)
	end
	for id in through do
		check(("C cut %s %s: the lens never looks through the castle (or the car's body) at its subject"):format(cut, id), false)
	end
	for id, n in offFrame do
		check(("C cut %s %s: the car in frame in every outside shot"):format(cut, id), false, n .. " frames off")
	end
	check(("C cut %s: the lens checks ran"):format(cut), true)
	check(("C cut %s: the hold's car is big (>= 0.3 of the frame's height)"):format(cut), holdSize >= 0.3, holdSize)
	local rows = {}
	for _, s in plan.shots do
		local ps = perShot[s.id]
		if ps then
			table.insert(rows, ("%s %.1f %%"):format(s.id, ps.size * 100))
		end
	end
	note(("cut %-6s the car's smallest per outside shot: %s"):format(cut, table.concat(rows, "; ")))
end

-- D  forward kinematics
for _, cut in { "full", "event" } do
	local plan = plans[cut]
	local set = plan.ctx.set
	local a0 = plan.take
	local eps = 1 / 120
	local function standAll(t)
		local out = {}
		for _, name in LIMBS do
			out[name] = (standFK(plan, name, t)).Position
		end
		return out
	end
	local function worstMove(a, b)
		local w, at = 0, ""
		for name, p in a do
			local d = (p - b[name]).Magnitude
			if d > w then
				w, at = d, name
			end
		end
		return w, at
	end
	-- the standing copy across A1|A2, A2|A3, A3|A4 and A4|G (one take): every limb part <= 0.1 over 1/60 s
	for _, rel in { 2.2, 4.2, 6.0 } do
		local w, at = worstMove(standAll(a0 + rel - eps), standAll(a0 + rel + eps))
		check(("D %s: the standing body at the cut %.1f into the take: every part <= 0.1"):format(cut, rel), w <= 0.1, ("%.3f %s"):format(w, at))
	end
	local G = plan.byId.G
	local w, at = worstMove(standAll(G.t - eps), standAll(G.t + eps))
	check(("D %s: A4 -> G is one take (every part <= 0.1 across it)"):format(cut), w <= 0.1, ("%.3f %s"):format(w, at))
	-- THE SWAP: the standing copy's last frame against the seated copy's first, every limb part within 0.05
	local ts = plan.swap
	local worst, worstName = 0, ""
	for _, name in LIMBS do
		local a = standFK(plan, name, ts - 1e-4)
		local b = seatFK(plan, name, ts + 1e-4)
		local d = (a.Position - b.Position).Magnitude
		if d > worst then
			worst, worstName = d, name
		end
	end
	check(("D %s: THE SWAP at %.2f: every limb part of the two copies within 0.05"):format(cut, ts), worst <= 0.05, ("%.4f %s"):format(worst, worstName))
	note(("%s: the swap at %.2f s, the worst part %.4f studs (%s)"):format(cut, ts, worst, worstName))
	-- exactly the seat's pose at the swap (no rounding): the root and the joints
	local rs = Intro.standRoot(plan, ts)
	local seatRoot = set.car * plan.seatRoot
	check(("D %s: at the swap the standing root is the seat's root"):format(cut), (rs.Position - seatRoot.Position).Magnitude < 2e-3
		and (rs.LookVector - seatRoot.LookVector).Magnitude < 1e-4, vstr(rs.Position - seatRoot.Position))
	-- the driver's take at every cut it is on both sides of
	for i = 2, #plan.shots do
		local s0, s1 = plan.shots[i - 1], plan.shots[i]
		local t = s1.t
		if Intro.driverOn(plan, t - eps) and Intro.driverOn(plan, t + eps) and Intro.car(plan, t).shown then
			local function seatAt(x)
				local out = {}
				for _, name in { "Head", "RightHand", "LeftHand" } do
					out[name] = plan.ctx.set.car:PointToObjectSpace(seatFK(plan, name, x).Position)
				end
				return out
			end
			-- (in the car's own frame: the car may jump place at the cut, the body in it may not)
			local car0, car1 = Intro.car(plan, t - eps).cf, Intro.car(plan, t + eps).cf
			local wd = 0
			for _, name in { "Head", "RightHand", "LeftHand" } do
				local a = car0:PointToObjectSpace(seatFK(plan, name, t - eps).Position)
				local b = car1:PointToObjectSpace(seatFK(plan, name, t + eps).Position)
				wd = math.max(wd, (a - b).Magnitude)
			end
			check(("D %s %s>%s: the driver's head and hands move <= 0.1 across it (in the car)"):format(cut, s0.id, s1.id), wd <= 0.1, ("%.3f"):format(wd))
		end
	end
	-- the grab: the hand on the vest's strap; still over the grab
	local hand = (standFK(plan, "RightHand", a0 + Clips.Times.Grab) * GRIP).Position
	local grip = set.vestRest * Intro.Vest.Grip
	check(("D %s: at the grab the right hand is on the vest's strap (0.02)"):format(cut), (hand - grip).Magnitude < 0.02, (hand - grip).Magnitude)
	local h0 = (standFK(plan, "RightHand", a0 + 0.95) * GRIP).Position
	local h1 = (standFK(plan, "RightHand", a0 + 1.15) * GRIP).Position
	check(("D %s: the hand is still over the grab (0.95 .. 1.15)"):format(cut), (h0 - h1).Magnitude < 1e-4, (h0 - h1).Magnitude)
end
-- the default seat (no ctx.seat) is DriverPose's own
do
	local ctx = makeSet("full")
	ctx.seat = nil
	local p = Intro.plan("full", ctx)
	check("D the plan's default seat (no ctx.seat) is DriverPose's standard seat", (p.seatSpec.root.Position - SEAT.root.Position).Magnitude < 1e-9)
end

-- E  the vest's stages (both cuts)
for _, cut in { "full", "event" } do
	local plan = plans[cut]
	local a0 = plan.take
	local function fk(t)
		local hand = standFK(plan, "RightHand", t)
		return { hand = hand, grip = hand * GRIP, ut = standFK(plan, "UpperTorso", t) }
	end
	local T = Clips.Times
	local eps = 1 / 600
	for _, at in { T.Lift, T.Hang, T.Both, T.On, T.Settled } do
		local _, a = Intro.vest(plan, a0 + at - eps, fk, 1)
		local _, b = Intro.vest(plan, a0 + at + eps, fk, 1)
		local d = (a.Position - b.Position).Magnitude
		local r = math.deg(math.abs(select(2, (a.Rotation:Inverse() * b.Rotation):ToAxisAngle())))
		check(("E %s: the vest continuous at %.2f (<= 0.03 stud, <= 1 deg)"):format(cut, at), d <= 0.03 and r <= 1, ("%.3f / %.2f"):format(d, r))
	end
	check(("E %s: the vest is on the torso from Settled on (and through G)"):format(cut), Intro.vest(plan, a0 + T.Settled + 0.01, fk, 1) == "torso"
		and Intro.vest(plan, plan.byId.G.t + 1.0, fk, 1) == "torso")
	check(("E %s: the vest is on the bonnet before the lift"):format(cut), Intro.vest(plan, a0 + 0.5, fk, 1) == "car")
end

-- F  the castle
for cut, plan in plans do
	if plan.ev.contact then
		local c = plan.ev.contact
		local deepest, last = 1, nil
		local jump, same = 0, true
		for i = -50, 400 do
			local t = c + i / 200
			local k, w = Intro.squash(plan, t)
			local k2, w2 = Intro.squashAt(t - c)
			if k ~= k2 or w ~= w2 then
				same = false
			end
			deepest = math.min(deepest, k)
			if last then
				jump = math.max(jump, math.abs(k - last))
			end
			last = k
		end
		check(("F cut %s: squash(plan, t) = squashAt(t - contact)"):format(cut), same)
		check(("F cut %s: 1 before the contact"):format(cut), (Intro.squash(plan, c - 0.01)) == 1)
		check(("F cut %s: its deepest is 1 - Squash"):format(cut), math.abs(deepest - (1 - K.Intro.Bouncer.Squash)) < 0.01, deepest)
		check(("F cut %s: 1 again by SquashEnd"):format(cut), (Intro.squash(plan, c + Intro.N.SquashEnd + 0.01)) == 1)
		check(("F cut %s: no step over 0.04 in 1/200 s"):format(cut), jump < 0.04, jump)
	end
end
do
	local h, w = Intro.squashAt(-0.5)
	check("F squashAt(s < 0) = 1, 1", h == 1 and w == 1)
	local h2, w2 = Intro.squashAt(0 / 0)
	check("F squashAt(NaN) = 1, 1", h2 == 1 and w2 == 1)
	local h3, w3 = Intro.squashAt(Intro.N.SquashDeep)
	check("F squashAt(SquashDeep) is the deepest, wider", math.abs(h3 - (1 - K.Intro.Bouncer.Squash)) < 1e-9 and w3 > 1, ("%.3f %.3f"):format(h3, w3))
	local h4, w4 = Intro.squashAt(Intro.N.SquashEnd + 1)
	check("F squashAt after SquashEnd = 1, 1", h4 == 1 and w4 == 1)
end

-- G  into the hold
for cut, plan in plans do
	local a = Intro.car(plan, plan.length - 1e-4)
	local b = Intro.car(plan, plan.length + 1e-4)
	check(("G cut %s: the car continuous into the hold"):format(cut), (a.centre - b.centre).Magnitude < 0.05, (a.centre - b.centre).Magnitude)
	local ca = Intro.camera(plan, plan.length - 1e-4)
	local cb = Intro.camera(plan, plan.length + 1e-4)
	check(("G cut %s: the lens continuous into the hold"):format(cut), (ca.Position - cb.Position).Magnitude < 0.05, (ca.Position - cb.Position).Magnitude)
	check(("G cut %s: the hold car faces the dive's way"):format(cut), (a.cf.LookVector - plan.facing).Magnitude < 0.02)
end

-- H  sound rows
local CINE = {}
do
	local src = read(SRC .. "Shared/AdminAbuse/Config.lua")
	for name in string.gmatch(src, "\n\t([%w_]+) = { id = \"rbxassetid://%d+\"") do
		CINE[name] = true
	end
	for name, spec in Intro.SoundRows do
		if type(spec.from) == "string" then
			check(("H sound row %s falls back to CineSounds.%s"):format(name, spec.from), CINE[spec.from] == true)
		elseif type(spec.from) == "table" then
			for _, f in spec.from do
				check(("H sound row %s falls back to CineSounds.%s"):format(name, f[1]), CINE[f[1]] == true)
			end
		end
		if spec.sfx then
			check(("H sound row %s is SkydiveConfig.Sfx.%s"):format(name, spec.sfx), type(K.Sfx) == "table" and type(K.Sfx[spec.sfx]) == "table", spec.sfx)
		end
		check(("H sound row %s plays something or is an Sfx row"):format(name), spec.from ~= nil or spec.sfx ~= nil)
	end
	for _, nm in { "vestRustle", "strapClick", "strapTug", "footstep", "doorOpen", "doorClose", "seatSettle", "engineStart", "revRun", "brakeStop",
		"windSky", "holdSting", "castleBoing", "castleAir", "whooshUp", "cloudBand" } do
		check(("H the film maps Sfx row %s"):format(nm), Intro.SoundRows[nm] ~= nil and Intro.SoundRows[nm].sfx == nm)
	end
end

-- I  the sky (SKYDIVE 4's checks, every cut)
do
	local D = Intro.Deck
	for cut, plan in plans do
		local D1 = plan.byId.D1
		local dk = plan.ev.deck
		check(("I cut %s: the car passes the cloud deck inside D1"):format(cut), dk ~= nil and dk >= D1.t + 0.6 and dk <= D1.t + D1.len - 0.4, dk)
		local inBand, dips, jump = 0, 0, 0
		local prevY, prevV = nil, nil
		local step = 1 / 1000
		for t = D1.t, plan.length, step do
			local st = Intro.car(plan, t)
			local cy = st.centre.Y
			if cy > D.bottom and cy < D.top then
				inBand += step
			end
			if prevY and cy < prevY - 1e-6 then
				dips += 1
			end
			if prevV then
				jump = math.max(jump, (st.vel - prevV).Magnitude)
			end
			prevY, prevV = cy, st.vel
		end
		check(("I cut %s: the climb never dips"):format(cut), dips == 0, dips)
		check(("I cut %s: through the band in DeckTime s"):format(cut), math.abs(inBand - Intro.N.DeckTime) < 0.03, inBand)
		check(("I cut %s: the warp's speed has no step"):format(cut), jump < 25, jump)
		local cam, fov = Intro.camera(plan, D1.t + D1.len - 0.01)
		check(("I cut %s: D1 ends with sky in the top of the frame"):format(cut), math.deg(math.asin(cam.LookVector.Y)) + fov / 2 > 5)
		if FIRST then
			local h, hf = Intro.camera(plan, plan.length + 0.01)
			local inF = frameSize(h, hf, FIRST.cf.Position)
			check(("I cut %s: the hold frames the first sky ring"):format(cut), inF)
		end
	end
end

-- J  the event cut
do
	local ev, run, full = plans.event, plans.run, plans.full
	local by = ev.byId
	-- J1 E4 brakes from 4,984 at 120 to rest at the runway's head over its 2.4 s; the convoy in a row behind
	local E4 = by.E4
	local s0, s1 = Intro.car(ev, E4.t + 1e-6), Intro.car(ev, E4.t + E4.len - 1e-6)
	check("J1 E4 starts at z 4,984 at 120 studs/s", math.abs(s0.cf.Position.Z - 4984) < 0.01 and math.abs(s0.speed - 120) < 0.01, ("%.2f %.2f"):format(s0.cf.Position.Z, s0.speed))
	check("J1 E4 ends at rest at the runway's head (Car.Runway z)", math.abs(s1.cf.Position.Z - K.Car.Runway.z) < 0.01 and s1.speed < 0.01, ("%.2f %.3f"):format(s1.cf.Position.Z, s1.speed))
	local mid = Intro.car(ev, E4.t + 1.2).cf.Position.Z
	check("J1 E4's path is z = 4984 + 120u - 25u^2 (at u = 1.2: 5091.6)", math.abs(mid - (4984 + 144 - 36)) < 0.01, mid)
	for k = 1, 4 do
		local c = Intro.convoy(ev, E4.t + E4.len - 1e-6, k)
		local wantZ = K.Car.Runway.z - 18 * k
		check(("J1 convoy car %d stops %d studs behind, %s"):format(k, 18 * k, if k % 2 == 1 then "left" else "right"), c ~= nil and math.abs(c.Position.Z - wantZ) < 0.01
			and math.abs(math.abs(c.Position.X - 2000) - 8) < 0.01, if c then vstr(c.Position) else "nil")
	end
	check("J1 E4 -> A1: the car stands where E4 stopped it (the set)", (Intro.car(ev, by.A1.t - 1e-6).cf.Position - Intro.car(ev, by.A1.t + 1e-6).cf.Position).Magnitude < 0.01)
	-- J2 B .. the hold identical in every cut (car and lens), the contact 0.444 s into C
	for _, other in { { "event", ev }, { "full", full } } do
		local p = other[2]
		local worst, worstCam = 0, 0
		for i = 0, math.floor((run.length + 1.5) * 120) do
			local u = i / 120 + 1e-4 -- (off the cuts' exact frames: the two cuts add their shot lengths in different orders)
			worst = math.max(worst, (Intro.car(p, p.byId.B.t + u).centre - Intro.car(run, u).centre).Magnitude)
			if u < run.length + 1.5 then
				worstCam = math.max(worstCam, (Intro.camera(p, p.byId.B.t + u).Position - Intro.camera(run, u).Position).Magnitude)
			end
		end
		check(("J2 %s: from B on the car is the run cut's (B, C, D1, D2, the hold)"):format(other[1]), worst < 1e-6, worst)
		check(("J2 %s: from B on the lens is the run cut's"):format(other[1]), worstCam < 1e-6, worstCam)
		check(("J2 %s: the contact 0.444 s into C"):format(other[1]), math.abs(p.ev.contact - p.byId.C.t - 0.4442) < 0.001, p.ev.contact - p.byId.C.t)
	end
	-- J3 the convoy: only in E2 / E4, no two cars meet, the lens in none
	local meets, lensIn, outside = 0, 0, 0
	for i = 0, math.floor(ev.length * 60) do
		local t = i / 60
		local shot = Intro.shotAt(ev, t)
		local cars = { Intro.car(ev, t).cf }
		for k = 1, 4 do
			local cf = Intro.convoy(ev, t, k)
			if cf then
				table.insert(cars, cf)
				if shot.id ~= "E2" and shot.id ~= "E4" then
					outside += 1
				end
			end
		end
		for x = 1, #cars do
			for y = x + 1, #cars do
				local l = cars[x]:PointToObjectSpace(cars[y].Position)
				if math.abs(l.X) < 7.8 and math.abs(l.Z) < 16.2 then
					meets += 1
				end
			end
		end
		local cam = Intro.camera(ev, t)
		for k = 2, #cars do
			if inBox(cam.Position, cars[k] * CF(0, 2.15, 0), CAR_HALF) then
				lensIn += 1
			end
		end
	end
	check("J3 the convoy shows in E2 / E4 only (gone from A1 on)", outside == 0, outside)
	check("J3 no two cars of the convoy meet", meets == 0, meets)
	check("J3 the lens is in no convoy car", lensIn == 0, lensIn)
	-- J4 the car >= 9 % of the frame's height in E2, E4, G
	for _, id in { "E2", "E4", "G" } do
		local s = by[id]
		local smallest = math.huge
		for i = 0, 60 do
			local t = s.t + s.len * i / 60 - (if i == 60 then 1e-4 else 0)
			local cam, fov = Intro.camera(ev, t)
			local _, size = frameSize(cam, fov, Intro.car(ev, t).centre)
			smallest = math.min(smallest, size)
		end
		check(("J4 %s: the car at least 9 %% of the frame's height"):format(id), smallest >= 0.09, ("%.1f %%"):format(smallest * 100))
		note(("event %s: the car at least %.1f %% of the frame's height"):format(id, smallest * 100))
	end
	-- J5 the streaming points (E2's and E4's first and last, the runway's head, the mat) within reach of FilmFocus
	local focusAt = K.Intro.FilmFocus or V3(2000, 420, 4650)
	local spots = Intro.eventSpots(ev)
	local far = 0
	for _, sp in spots do
		far = math.max(far, (sp.pos - focusAt).Magnitude)
	end
	check("J5 the streaming points: E2's and E4's first and last + the runway's two (6)", #spots == 6, #spots)
	check("J5 every streaming point within 900 of Intro.FilmFocus", far <= 900, far)
	note(("event streaming points: %d, the farthest %.0f studs from FilmFocus"):format(#spots, far))
	-- J6 BOOST: lit up the rock, off braking down the avenue; the run's B as the run cut's
	check("J6 BOOST on in E2, off in E4 and through the set", Intro.car(ev, by.E2.t + 1).boost and not Intro.car(ev, by.E4.t + 0.5).boost
		and not Intro.car(ev, by.G.t + 1).boost and Intro.car(ev, by.B.t + 0.5).boost)
	-- J7 the E4 lens stands off the avenue's deck, over its level
	do
		local worstIn = nil
		for i = 0, 10 do
			local cam = Intro.camera(ev, E4.t + E4.len * i / 10 - (if i == 10 then 1e-4 else 0))
			local p = cam.Position
			if math.abs(p.X - 2000) < 27 and p.Y - GROUND < 2 then
				worstIn = vstr(p)
			end
		end
		check("J7 E4's lens over the avenue's level (2+ studs)", worstIn == nil, worstIn)
	end
	-- J8 DIVE AGAIN's jets cut (unchanged)
	for _, row in { { "the islet's pad", K.Launch.Pads[2].pos }, { "the runway's head", V3(2000, 420.4, 5128) }, { "Downtown", V3(0, 0.4, 0) } } do
		local p0 = row[2]
		local pj = Intro.plan("jets", { apex = K.Launch.Apex, facing = Intro.facing(nil), start = CFrame.lookAt(p0, p0 + V3(1, 0, 0.3)), rings = RINGS })
		local a, b = Intro.car(pj, pj.length - 1e-4), Intro.car(pj, pj.length + 1e-4)
		check(("J8 DIVE AGAIN from %s: through the deck into the hold"):format(row[1]), pj.warn == nil and pj.ev.deck ~= nil and (a.centre - b.centre).Magnitude < 0.05)
	end
end

-- K  shot G (V5 ROUND 3 2026-11-28: re-written for the reworked shot; its feet, door, roof and lens in depth: v5_g_check.luau)
for _, cut in { "full", "event" } do
	local plan = plans[cut]
	local G = plan.byId.G
	local GI = Clips.GetIn
	local car = plan.ctx.set.car
	local info = plan.gi.info
	-- K1 the walk: its pace all shot (<= 8 studs/s), eased from rest to rest; the take's steps alternate from the right foot
	local fastest = 0
	local prev = nil
	local n = math.floor(GI.Swap * 240)
	for i = 0, n do
		local u = GI.Swap * i / n
		local r = plan.gi.root(u)
		if prev then
			local d = r.Position - prev
			fastest = math.max(fastest, V3(d.X, 0, d.Z).Magnitude / (GI.Swap / n))
		end
		prev = r.Position
	end
	check(("K1 %s: the root's pace <= 8 studs/s all shot (round 1's walk peaked at 17.8)"):format(cut), fastest <= 8, ("%.1f"):format(fastest))
	check(("K1 %s: the walk's cruise is a walking pace (3.5 .. 8 studs/s), from rest to rest"):format(cut), info.vmax >= 3.5 and info.vmax <= 8 and info.speed(0) == 0 and info.speed(GI.Rest) == 0, info.vmax)
	local okAlt = info.steps[1].side == "Right" and #info.steps >= 5
	for i, st in info.steps do
		if st.side ~= (if i % 2 == 1 then "Right" else "Left") then
			okAlt = false
		end
	end
	check(("K1 %s: 5+ steps, alternating, the right foot first"):format(cut), okAlt, #info.steps)
	check(("K1 %s: the take's own record: no planted foot short of its plant (<= 0.02)"):format(cut), info.short <= 0.02, info.short)
	note(("%s G: the path %.1f studs, cruise %.2f studs/s (peak of the shot %.2f), %d steps of %.2f studs"):format(cut, info.length, info.vmax, fastest, #info.steps, info.step))
	-- K2 at rest at the sill its back is to the seat; the door is up long before
	local atRest = plan.gi.root(GI.Rest)
	local look = V3(atRest.LookVector.X, 0, atRest.LookVector.Z).Unit
	check(("K2 %s: at rest at the sill its back is to the seat (facing -X), outside the sill"):format(cut), look:Dot(V3(-1, 0, 0)) > 0.999 and atRest.Position.X < info.sillX - 0.3, vstr(atRest.Position))
	check(("K2 %s: the door is fully up (0.6 s) before the walk comes to rest, and 1+ s before the hips go down"):format(cut), GI.DoorOpen + 0.6 <= GI.Rest and GI.DoorOpen + 0.6 + 1 <= GI.Down)
	-- K3 the door: open from DoorOpen to DoorShut, the engine's lights from Start, the car still at G's end
	local okDoor = true
	for i = 0, 63 do
		local u = G.len * (i + 0.37) / 64 -- (off the exact boundaries)
		local st = Intro.car(plan, G.t + u)
		local want = u >= GI.DoorOpen and u < GI.DoorShut
		if (st.doors == "Open") ~= want then
			okDoor = false
		end
		if (st.thrust > 0) ~= (u >= GI.Start) then
			okDoor = false
		end
	end
	check(("K3 %s: the door open %.2f .. %.2f, the engine from %.2f"):format(cut, GI.DoorOpen, GI.DoorShut, GI.Start), okDoor)
	check(("K3 %s: the door is shut (0.5 s) before the engine starts; the swap falls while it comes down"):format(cut), GI.DoorShut + 0.5 <= GI.Start and GI.Swap >= GI.DoorShut and GI.Swap <= GI.DoorShut + 0.5)
	local endCF = Intro.car(plan, G.t + G.len - 1e-9).cf
	check(("K3 %s: the car's rock is gone by G's end"):format(cut), (endCF.Position - car.Position).Magnitude < 1e-3, (endCF.Position - car.Position).Magnitude)
	-- K4 who is shown when
	local okWho = true
	for i = 0, 400 do
		local t = plan.length * i / 400
		local sOn, dOn = Intro.standOn(plan, t), Intro.driverOn(plan, t)
		if sOn and dOn then
			okWho = false
		end
		local shot = Intro.shotAt(plan, t)
		if (string.sub(shot.id, 1, 1) == "A") and not sOn then
			okWho = false
		end
		if shot.id == "G" and sOn ~= (t < plan.swap) then
			okWho = false
		end
		if t >= plan.byId.B.t and not dOn then
			okWho = false
		end
		if (shot.id == "E2" or shot.id == "E4") and (not dOn or Intro.driverVest(plan, t)) then
			okWho = false
		end
		if t >= plan.byId.A1.t and not Intro.driverVest(plan, t) then
			okWho = false
		end
	end
	check(("K4 %s: one copy at a time; the standing one in A and G to the swap; the driver after it (no vest in E2 / E4)"):format(cut), okWho)
	-- K5 G's frame: the copy's head all shot, the copy's feet while it walks, the seat
	local copyIn, feetIn, seatIn = true, true, true
	for i = 0, 64 do
		local t = G.t + G.len * i / 64 - (if i == 64 then 1e-4 else 0)
		local cam, fov = Intro.camera(plan, t)
		local head = if t < plan.swap then standFK(plan, "Head", t).Position else seatFK(plan, "Head", t).Position
		if not frameSize(cam, fov, head) then
			copyIn = false
		end
		if t < G.t + GI.Down and not (frameSize(cam, fov, standFK(plan, "RightFoot", t).Position) and frameSize(cam, fov, standFK(plan, "LeftFoot", t).Position)) then
			feetIn = false
		end
		if t > G.t + GI.DoorOpen + 0.6 and not frameSize(cam, fov, car * info.Cseat) then
			seatIn = false
		end
	end
	check(("K5 %s: G's frame holds the copy's head all shot"):format(cut), copyIn)
	check(("K5 %s: G's frame holds the copy's feet all the walk"):format(cut), feetIn)
	check(("K5 %s: G's frame holds the seat from the moment the door is up"):format(cut), seatIn)
	-- K6 the take: G starts on the vest take's last pose
	local clip = plan.getIn
	local okStart = true
	for name, tr in clip.tracks do
		local v = Clips.vest.tracks[name]
		local want = if v then v[#v] else { 0, 0, 0, 0 }
		local x, y, z = Rig.sample(tr, 0)
		if math.abs(x - want[2]) > 1e-9 or math.abs(y - want[3]) > 1e-9 or math.abs(z - want[4]) > 1e-9 then
			okStart = false
		end
	end
	check(("K6 %s: G's take starts on the vest take's last pose"):format(cut), okStart)
end

-- L  the sound's flow
local function cineRows(withIds)
	local rows = {}
	for name in CINE do
		rows[name] = { id = "rbxassetid://1", volume = 1 }
	end
	-- the real rows' dur / voices / loop for the tail and loop rules
	local src = read(SRC .. "Shared/AdminAbuse/Config.lua")
	for name, body in string.gmatch(src, "\n\t([%w_]+) = (%b{})") do
		if rows[name] then
			local dur = string.match(body, "dur = ([%d%.]+)")
			local voices = string.match(body, "voices = (%d+)")
			rows[name].dur = tonumber(dur)
			rows[name].voices = tonumber(voices)
			rows[name].loop = string.find(body, "loop = true", 1, true) ~= nil
		end
	end
	return rows
end
local function withSfxIds(on: boolean)
	local was = {}
	for name, r in K.Sfx do
		was[name] = r.id
		-- (V5 ROUND 3 2026-11-28: "ids 0" forces 0 in this check's own copy: the staged rows are filled now)
		r.id = if on then 1000 + #name else 0
	end
	return function()
		for name, r in K.Sfx do
			r.id = was[name]
		end
	end
end
for _, mode in { "ids 0", "ids set" } do
	local restore = withSfxIds(mode == "ids set")
	for cut, plan in plans do
		local rows = cineRows()
		local film = Intro.audio(plan, rows)
		-- L1 continuity at every cut and into the hold; L2 no loop moves > 0.15 in 0.1 s; L3 never silent
		local loops = film.Loops
		local function level(name, t)
			if t >= plan.length then
				return Intro.keyedAt(plan.audioHold.mix[name], t - plan.length)
			end
			local shot, idx, u = Intro.shotAt(plan, t)
			return Intro.keyedAt(plan.audioShots[idx].mix[name], u)
		end
		local okCut, cutAt = true, nil
		for i = 2, #plan.shots + 1 do
			local prevShot = plan.shots[i - 1]
			local nextMix = if i <= #plan.shots then plan.audioShots[i].mix else plan.audioHold.mix
			for _, name in loops do
				local a = Intro.keyedAt(plan.audioShots[i - 1].mix[name], prevShot.len)
				local b = Intro.keyedAt(nextMix[name], 0)
				if math.abs(a - b) > 1e-6 then
					okCut, cutAt = false, ("%s at %s: %.3f -> %.3f"):format(name, if i <= #plan.shots then plan.shots[i].id else "Hold", a, b)
				end
			end
		end
		check(("L1 %s %s: every loop's level continuous across every cut and into the hold"):format(mode, cut), okCut, cutAt)
		local worstJump, jumpAt, silentAt = 0, nil, nil
		for i = 0, math.floor((plan.length + 3) * 100) do
			local t = i / 100
			local loud = 0
			for _, name in loops do
				local l0 = level(name, t)
				local l1 = level(name, t + 0.1)
				local d = math.abs(l1 - l0)
				if d > worstJump then
					worstJump, jumpAt = d, ("%s at %.2f"):format(name, t)
				end
				loud = math.max(loud, l0)
			end
			if loud < 0.15 - 1e-9 and not silentAt then
				silentAt = ("%.2f"):format(t)
			end
		end
		check(("L2 %s %s: no loop moves by more than 0.15 in 0.1 s"):format(mode, cut), worstJump <= 0.15 + 1e-6, ("%.3f %s"):format(worstJump, tostring(jumpAt)))
		check(("L3 %s %s: at every moment a loop at 0.15 or more"):format(mode, cut), silentAt == nil, silentAt)
		-- L4 a cue at least 0.05 s after a cut (never on the cut's frame)
		local onCut = nil
		for _, c in film.Shots.Cues do
			for i = 2, #plan.shots do
				local ct = plan.shots[i].t
				if c[1] >= ct - 1e-9 and c[1] < ct + 0.05 - 1e-6 then
					onCut = ("%s at %.3f (cut %.2f)"):format(c[2], c[1], ct)
				end
			end
		end
		check(("L4 %s %s: every cue 0.05 s or more after a cut"):format(mode, cut), onCut == nil, onCut)
		-- L5 no one-shot restarted under its own tail (its row's dur, else 0.6 s) with no free copy
		local busy = nil
		local byName = {}
		for _, c in film.Shots.Cues do
			byName[c[2]] = byName[c[2]] or {}
			table.insert(byName[c[2]], c[1])
		end
		for name, times in byName do
			local row = film.Sounds[name]
			local len = (row and row.dur) or 0.6
			local voices = (row and row.voices) or 1
			for i = 1, #times do
				local over = 0
				for j = 1, i - 1 do
					if times[i] - times[j] < len then
						over += 1
					end
				end
				if over >= voices then
					busy = ("%s at %.2f (%d playing, %d copies)"):format(name, times[i], over, voices)
				end
			end
		end
		check(("L5 %s %s: no one-shot cut off by itself (a free copy for every overlap)"):format(mode, cut), busy == nil, busy)
		-- L6 every cue's sound exists
		local missing = nil
		for _, c in film.Shots.Cues do
			if not film.Sounds[c[2]] then
				missing = c[2]
			end
		end
		check(("L6 %s %s: every cue plays a sound of the film"):format(mode, cut), missing == nil, missing)
		-- L7 the fallbacks / the filled ids
		if mode == "ids 0" then
			if cut == "full" or cut == "event" then
				local names = {}
				for _, c in film.Shots.Cues do
					names[c[2]] = (names[c[2]] or 0) + 1
				end
				check(("L7 ids 0 %s: strapClick plays beep and phoneClick together"):format(cut), names.strapClick == 1 and names["strapClick#2"] == 1)
				check(("L7 ids 0 %s: footstep alternates step1 / heel"):format(cut), (names.footstep or 0) >= 2 and (names["footstep#2"] or 0) >= 2
					and film.Sounds.footstep.id == rows.step1.id)
				check(("L7 ids 0 %s: no doorOpen / engineStart / holdSting (no id, no fallback): dropped, no error"):format(cut), names.doorOpen == nil
					and names.engineStart == nil and names.holdSting == nil)
				check(("L7 ids 0 %s: windSky loops on the wind row"):format(cut), film.Sounds.windSky ~= nil and film.Sounds.windSky.loop == true and table.find(film.Loops, "windSky") ~= nil)
				check(("L7 ids 0 %s: castleBoing plays today's thump (landingLow, its 1.2 cue level)"):format(cut), names.castleBoing == 1 and film.Sounds.castleBoing.volume == 3.6)
			end
		else
			local okIds = true
			for name, spec in Intro.SoundRows do
				if spec.sfx then
					local r = film.Sounds[name]
					if not r or r.id ~= "rbxassetid://" .. tostring(1000 + #spec.sfx) or film.Sounds[name .. "#2"] then
						okIds = false
					end
				end
			end
			check(("L7 ids set %s: every Sfx row plays its own id (no fallback)"):format(cut), okIds)
		end
	end
	restore()
end
-- L8 the cue times of reports/V5_sounds.md section 3 (film seconds)
do
	local rows = cineRows()
	local function cueTimes(plan, name)
		local out = {}
		for _, c in Intro._cuesFor(plan) do
			if c[2] == name then
				table.insert(out, math.floor(c[1] * 1000 + 0.5) / 1000)
			end
		end
		return table.concat(out, " ")
	end
	local full, ev = plans.full, plans.event
	-- V5 ROUND 3 2026-11-28: G's cues by the reworked take: a footstep at each of its foot plants (after A4's two), the
	-- door as it starts up, the seat, the door's thud (its slam 0.05 s in = the door shut), the starter; B .. the hold
	-- later by what G gained (G_LEN - 3.2)
	local GI = Clips.GetIn
	local function num(x)
		return (string.gsub(string.gsub(("%.3f"):format(math.floor(x * 1000 + 0.5) / 1000), "0+$", ""), "%.$", ""))
	end
	local function steps(plan, a0)
		local out = { num(a0 + 7.55), num(a0 + 7.78) }
		for _, st in plan.gi.info.steps do
			table.insert(out, num(plan.byId.G.t + st.land))
		end
		return table.concat(out, " ")
	end
	local dG = G_LEN - 3.2
	local T = {
		{ full, "vestRustle", "1.07 1.85 2.25 2.63 5.5" }, { full, "strapTug", "3.55 5.1" }, { full, "strapClick", "4.78" },
		{ full, "footstep", steps(full, 0) }, { full, "doorOpen", num(8 + GI.DoorOpen) }, { full, "seatSettle", num(8 + GI.Seat - 0.05) },
		{ full, "doorClose", num(8 + GI.DoorShut + 0.45) }, { full, "engineStart", num(8 + GI.Start + 0.02) }, { full, "revRun", num(11.25 + dG) },
		{ full, "castleBoing", num(14.244 + dG) }, { full, "castleAir", num(14.594 + dG) }, { full, "whooshUp", num(14.694 + dG) }, { full, "holdSting", num(20.2 + dG) },
		{ ev, "vestRustle", "6.67 7.45 7.85 8.23 11.1" }, { ev, "strapTug", "9.15 10.7" }, { ev, "strapClick", "10.38" },
		{ ev, "footstep", steps(ev, 5.6) }, { ev, "doorOpen", num(13.6 + GI.DoorOpen) }, { ev, "seatSettle", num(13.6 + GI.Seat - 0.05) },
		{ ev, "doorClose", num(13.6 + GI.DoorShut + 0.45) }, { ev, "engineStart", num(13.6 + GI.Start + 0.02) }, { ev, "brakeStop", "4.4" },
		{ ev, "castleBoing", num(19.844 + dG) }, { ev, "holdSting", num(25.8 + dG) },
		{ ev, "passHero", "1.9" },
	}
	for _, row in T do
		local got = cueTimes(row[1], row[2])
		check(("L8 %s %s at %s (V5_sounds.md; G's by round 3)"):format(row[1].cut, row[2], row[3]), got == row[3], got)
	end
	note(("full: the cloud band's cue at %s s (the deck at %.2f)"):format(cueTimes(full, "cloudBand"), full.ev.deck or -1))
	local _ = rows
end

-- M  the three files read: ASCII only, --!strict kept, no ReplicationFocus, no placeholder words, the call card gone, the
-- controller on the plan's who-is-shown and units; section 7's two film buttons on the eight devices (the HUD's rule)
do
	local FILES = { "Shared/SkydiveIntro.lua", "Shared/SkydiveIntroClips.lua", "Client/Controllers/SkydiveIntroController.lua" }
	local srcs = {}
	for _, rel in FILES do
		local s = read(ST .. rel)
		srcs[rel] = s
		check("M " .. rel .. ": ASCII only (no emoji literal)", not string.find(s, "[\128-\255]"))
		check("M " .. rel .. ": --!strict kept on its first line", string.sub(s, 1, 9) == "--!strict")
		check("M " .. rel .. ": never touches ReplicationFocus", not string.find(s, "ReplicationFocus", 1, true))
		local up = string.upper(s)
		check("M " .. rel .. ": no placeholder text", not string.find(up, '"SOON', 1, true) and not string.find(up, "COMING SOON", 1, true) and not string.find(up, '"TODO', 1, true))
	end
	local film = srcs["Client/Controllers/SkydiveIntroController.lua"]
	for _, gone in { "callCard(", "callHead(", "pcall(buildCall", "screenFace =", "CenterScreen\", true", "ctx.screen", "ctx.seatEye" } do
		check("M the controller: " .. gone .. " gone", not string.find(film, gone, 1, true))
	end
	for _, used in { "Intro.standClip(", "Intro.standOn(", "Intro.driverOn(", "Intro.driverVest(", "Intro.eventSetCar()", "T.HandOverFade",
		"ctx.seat = { root = s.seated.seat, base = s.seated.base }", "doors = st.doors", "s.unitScale" } do
		check("M the controller uses " .. used, string.find(film, used, 1, true) ~= nil)
	end
	check("M the intro module offers squashAt", type(Intro.squashAt) == "function")
	-- ROUND 2: the hit areas as written in the controller
	local HIT_PX = tonumber(string.match(film, "\nlocal HIT_PX = (%d+)\n"))
	check("M round 2: the controller's HIT_PX is 44", HIT_PX == 44, HIT_PX)
	check("M round 2: hitSize = max(drawn, HIT_PX) on each side", string.find(film, "return math.max(w, HIT_PX), math.max(h, HIT_PX)", 1, true) ~= nil)
	check("M round 2: the hit areas are made on touch devices only", string.find(film, "if UserInputService.TouchEnabled then\n\t\t\ts.skipHit = makeHit(c, 20", 1, true) ~= nil
		and select(2, string.gsub(film, "makeHit%(", "")) == 3)
	check("M round 2: a hit area is invisible (no text, transparent) and not selectable", string.find(film, 'b.Text = ""\n\tb.AutoButtonColor = false\n\tb.BackgroundTransparency = 1', 1, true) ~= nil
		and string.find(film, "b.Selectable = false", 1, true) ~= nil)
	check("M round 2: each hit area follows its button (shown only with it), every frame", string.find(film, "syncHit(s.skipHit, s.skipBtn, skipOn)", 1, true) ~= nil
		and string.find(film, "syncHit(s.diveHit, s.diveFace, true)", 1, true) ~= nil and string.find(film, "local show = on and target ~= nil and target.Visible", 1, true) ~= nil)
	check("M round 2: SKY DIVE's hit area keeps the pressed look and the press", string.find(film, "s.diveHit = makeHit(g, 20, function()\n\t\t\t\tpress(true)", 1, true) ~= nil
		and string.find(film, "s.onDive()", 1, true) ~= nil)
	check("M round 2: the drawn sizes are untouched by the hit areas (syncHit writes only the hit's own Position / Size)",
		not string.find(string.match(film, "local function syncHit.-\nend\n") or "", "target%.Size") and not string.find(string.match(film, "local function syncHit.-\nend\n") or "", "UIScale"))
	-- section 7: s = clamp(min(w / dx, h / dy), 0.5, 3.2) (x 1.15 on a TV), design 844 x 390 phones / 1280 x 720; the safe area
	-- under the top bar (36 px phones, 58 else; notches 47 / 59 a side). SKY DIVE (units): phones 256 x 65, else 348 x 84;
	-- SKIP: 34 / 40 tall, 12 / 18 in
	local DEV = {
		{ "iPhone SE", 667, 375, true, 0, 36 }, { "iPhone 12-14", 844, 390, true, 47, 36 }, { "iPhone Pro Max", 932, 430, true, 59, 36 },
		{ "Android", 640, 360, true, 0, 36 }, { "iPad", 1024, 768, false, 0, 58 }, { "iPad Pro", 1366, 1024, false, 0, 58 },
		{ "PC", 1920, 1080, false, 0, 58 }, { "TV", 1920, 1080, false, 0, 58, true },
	}
	for _, d in DEV do
		local w, h = d[2] - 2 * d[5], d[3] - d[6]
		local phone = math.min(w, h) < 520
		local dx, dy = if phone then 844 else 1280, if phone then 390 else 720
		local s = math.clamp(math.min(w / dx, h / dy), 0.5, 3.2)
		if d[7] then
			s = math.min(3.2, s * 1.15)
		end
		local bw, bh = (if phone then 256 else 348) * s, (if phone then 65 else 84) * s
		local sh = (if phone then 34 else 40) * s
		check(("M section 7 %s: SKY DIVE (%d x %d px) fits the screen's width with 16 px a side"):format(d[1], bw, bh), bw + 32 <= d[2], bw)
		check(("M section 7 %s: SKY DIVE under a quarter of the screen's height"):format(d[1]), bh <= d[3] * 0.25, bh)
		-- (the design's 34 units: 25.8 px on a 640 x 360 Android, under Roblox's 44 px touch guidance: told in the report)
		check(("M section 7 %s: SKIP's pill 24 px tall or more"):format(d[1]), sh >= 24, sh)
		note(("section 7 %-15s s %.3f  SKY DIVE %3d x %3d px  SKIP %2d px tall"):format(d[1], s, bw, bh, sh))
		-- ROUND 2 (the coordinator): on the touch devices (the four phones, the two tablets) each button's invisible hit area
		-- is at least 44 screen px both ways: the controller's rule (hitSize = max(drawn, HIT_PX) a side) on the drawn sizes
		-- (SKY DIVE's face 256 x 60 / 348 x 78 units; SKIP's pill sh tall and at least 2 sh wide: its AutomaticSize grows it)
		if not d[7] and (phone or d[1] == "iPad" or d[1] == "iPad Pro") then
			local fw, fh = (if phone then 256 else 348) * s, (if phone then 60 else 78) * s
			local hw, hh = math.max(fw, HIT_PX), math.max(fh, HIT_PX)
			local kw, kh = math.max(2 * sh, HIT_PX), math.max(sh, HIT_PX)
			check(("M round 2 %s: SKY DIVE's touch hit area >= 44 x 44 px (%d x %d)"):format(d[1], hw, hh), hw >= 44 and hh >= 44)
			check(("M round 2 %s: SKIP's touch hit area >= 44 x 44 px (%d x %d; drawn %d tall)"):format(d[1], kw, kh, sh), kw >= 44 and kh >= 44)
			note(("round 2 %-15s hit areas: SKY DIVE %d x %d px (drawn %d x %d), SKIP %d x %d px (drawn %d tall)"):format(d[1], hw, hh, fw, fh, kw, kh, sh))
		end
	end
end

for _, n in notes do
	print("  " .. n)
end
for _, f in fails do
	print("FAIL " .. f)
end
print(("v5_intro_check: %d passed, %d failed"):format(pass, fail))
process.exit(if fail > 0 then 1 else 0)
