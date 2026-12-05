--!nocheck
-- fixes/stage_a2/checks/a2_intro_check.luau (RING RUN 2026-11-27, contract A2b "C"; Lune 0.10.5): SKYDIVE 4's film check
-- (fixes/stage_skydive4/checks/v4_intro_check.luau) carried over onto the stage fixes/stage_a2/src (a module that is not in the
-- stage, e.g. Shared/RoadNetwork, is read from src), every check of it kept, the new cut "event" added to every section and
-- a section J of its own (the road, the flying start, the convoy, the call, the streaming points). Run:
--   lune run "<MX>/fixes/stage_a2/checks/a2_intro_check.luau"
-- What follows is the SKYDIVE 4 header as it was:
-- fixes/stage_skydive4/checks/v4_intro_check.luau (SKYDIVE 4, contract V4 "C" 4 + 5, 2026-11-27: carried over from
-- fixes/stage_skydive3/checks/v3_intro_check.luau, contract V3 "F", 2026-11-26; Lune 0.10.5): THE SKYDIVE INTRO's film, checked
-- offline on the staged modules (Shared/SkydiveConfig, Skydive, SkydiveIntro, SkydiveIntroClips; Shared/AdminAbuse/CineRig's
-- keyframe sampler from src). NOT Roblox: no engine, no parts; a standard 5-stud R15 stands in for the player's avatar.
--   lune run "<MX>/fixes/stage_skydive4/checks/v4_intro_check.luau"      (prints each failed check and the counts; exit 1 on a fail)
-- It also writes checks/v4_frames.json: sampled frames for the storyboard (checks/v3_storyboard.py).
--   A  every cut's shots add up to SkydiveConfig.Intro.Cuts[cut]; every shot has a job and a length
--   B  the car's path: continuous inside every shot (no step over its speed x dt x 1.5 + 0.05), and across every cut but the
--      lifejacket's last (a new scene); the bounce's contact and release where the shots say; speeds
--   C  the lens: never inside the car's box or the castle's, never looking through the castle at the car, the car in frame
--      in every outside shot (B .. the hold) and big in the last (the hold)
--   D  forward kinematics at every cut with the same body on screen (hands and head, before and after: <= 0.1 stud)
--   E  the vest: continuous at every one of its stage changes; on the torso from Settled on
--   F  the castle's squash: 1 before the contact, its deepest = 1 - Bouncer.Squash, 1 again by SquashEnd
--   G  into the hold: the car and the lens continuous at the hold's first frame
--   H  sound: every cue's row is one of Shared/AdminAbuse/Config.CineSounds (by name, read from the file)
--   I  SKYDIVE 4's sky: D1 passes the cloud deck inside the shot (time in the band = N.DeckTime), the climb never dips, the
--      time warp is smooth, after the deck D1's lens shows open sky, the hold frames the first sky ring (S's staged
--      Skydive.rings()) with the car whole, the film's car never flies through a sky ring
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local process = require("@lune/process")
local serde = require("@lune/serde")

local ROOT = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/"
local ST = ROOT .. "[update 2 tree/map-expansion/fixes/stage_a2/src/"
local SRC = ROOT .. "src/"
local OUT = ROOT .. "[update 2 tree/map-expansion/fixes/stage_a2/checks/"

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
		-- (Lune answers nil for a field a datatype lacks: tell them by a value)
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
local function load(dir: string, name: string): any
	local key = dir .. name
	if mods[key] ~= nil then
		return mods[key]
	end
	local scriptObj = { Name = name, Parent = { WaitForChild = function(_, n) return { __name = n, __dir = dir } end, FindFirstChild = function(_, n) return { __name = n, __dir = dir } end } }
	local env = table.clone(BASE)
	env.script = scriptObj
	env.require = function(tok)
		return load(tok.__dir, tok.__name)
	end
	env.game = { GetService = function() return {} end }
	-- (RING RUN: a module the stage does not hold is today's, from src: the same folder under src)
	local path = dir .. name .. ".lua"
	if not fs.isFile(path) and string.sub(dir, 1, #ST) == ST then
		path = SRC .. string.sub(dir, #ST + 1) .. name .. ".lua"
	end
	local fn = luau.load(read(path), { debugName = name, environment = env })
	mods[key] = fn()
	return mods[key]
end
local K = load(ST .. "Shared/", "SkydiveConfig")
local Intro = load(ST .. "Shared/", "SkydiveIntro")
local Clips = Intro.Clips
local Rig = load(SRC .. "Shared/AdminAbuse/", "CineRig")
-- SKYDIVE 4: the first sky ring under the apex (S's staged Skydive.rings(); the controller hands the same to the plan)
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
local function r2(x: number): number
	return math.floor(x * 100 + 0.5) / 100
end
local function vstr(v): string
	return ("(%.2f, %.2f, %.2f)"):format(v.X, v.Y, v.Z)
end

---------------------------------------------------------------------------------------------------------------------
-- a standard R15 (scale 1): joint C0 / C1 (their rotations identity), as reports/V3_F.md section 4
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
}
local CHILD = {}
for name, j in J do
	CHILD[j[2]] = name
end
local RAD = math.rad
local function fkPart(part: string, clip: any, t: number, root, base: any?): any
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
		local a = (base and base[name]) or CF()
		local tr = clip and clip.tracks[name]
		if tr then
			local rx, ry, rz = Rig.sample(tr, t)
			a = a * CFrame.Angles(RAD(rx), RAD(ry), RAD(rz))
		end
		cf = cf * CF(j[3]) * a * CF(j[4]):Inverse()
	end
	return cf
end
local GRIP = CF(0, -0.15, 0)

---------------------------------------------------------------------------------------------------------------------
-- the set for cut "full" (a flat street at y 420.4 by the kiosk, the player facing west as at JETT's spot), built as the
-- controller builds it but on a flat ground and the Roadster's bonnet as a plane (RoadsterGeometry's hood line)
---------------------------------------------------------------------------------------------------------------------
local GROUND = 420.4
local function hoodY(x: number, z: number): number
	-- (RoadsterGeometry C.hoodY + a little valley at the edges: 1.45 at the nose to 3.05 at the cowl)
	local zz = math.clamp((z + 8) / 4.4, 0, 1)
	return 1.45 + 1.6 * zz + 0.08 * math.clamp(math.abs(x) / 2.9, 0, 1)
end
local function makeSet()
	local playerAt = V3(2026, GROUND, 4690)
	local look = V3(1, 0, 0) -- (facing JETT, east)
	local body0 = CFrame.lookAt(playerAt, playerAt + look)
	local car0 = body0 * Intro.BodyInCar:Inverse()
	local set = { car = car0, body = body0, standY = 3, points = {} }
	local ctx = { apex = K.Launch.Apex, facing = Intro.facing(nil), set = set, rings = RINGS }
	local plan0 = Intro.plan("full", ctx)
	local function standFK(part, t)
		return fkPart(part, Clips.vest, t, Intro.standRoot(plan0, t))
	end
	-- the vest under the hand at the grab, the car slid until its bonnet is there (controller: solveRest)
	local grip = (standFK("RightHand", Clips.Times.Grab) * GRIP).Position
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
	set.car = car
	set.vestRest = rest
	set.points = {
		vest = rest.Position,
		chest = standFK("UpperTorso", 2.8).Position,
		waist = (standFK("UpperTorso", Clips.Times.Click) * CF(0, -0.62, -0.62)).Position,
		head = standFK("Head", 6.45).Position,
	}
	local back = rest * V3(0, 0, Intro.Vest.Thick)
	local l = car:PointToObjectSpace(back)
	note(("the set: the car slid %.2f along its length; the vest's back on the bonnet at car (%.2f, %.2f, %.2f), the bonnet there %.2f (gap %.3f)")
		:format((car0:PointToObjectSpace(car.Position)).Z, l.X, l.Y, l.Z, hoodY(l.X, l.Z), l.Y - hoodY(l.X, l.Z)))
	check("D the vest lies on the bonnet (within 0.02)", math.abs(l.Y - hoodY(l.X, l.Z)) < 0.02, l.Y - hoodY(l.X, l.Z))
	check("D the vest's back is on the bonnet's plane (x within 2.9, z -8 .. -3.6)", math.abs(l.X) < 2.9 and l.Z > -8 and l.Z < -3.6, vstr(l))
	return ctx
end

---------------------------------------------------------------------------------------------------------------------
-- the plans
---------------------------------------------------------------------------------------------------------------------
local pad1 = K.Launch.Pads[1].pos
local pad2 = K.Launch.Pads[2].pos
local plans = {
	full = Intro.plan("full", makeSet()),
	run = Intro.plan("run", { apex = K.Launch.Apex, facing = Intro.facing(nil), rings = RINGS }),
	bounce = Intro.plan("bounce", { apex = K.Launch.Apex, facing = Intro.facing(1), start = CFrame.lookAt(V3(pad1.X + 1.5, pad1.Y, pad1.Z - 3), V3(pad1.X + 1.5, pad1.Y, pad1.Z + 10)), rings = RINGS }),
	jets = Intro.plan("jets", { apex = K.Launch.Apex, facing = Intro.facing(2), start = CFrame.lookAt(pad2, pad2 + V3(1, 0, 0.3)), rings = RINGS }),
	-- RING RUN 2026-11-27: the event cut (the Roadster's own screen; four convoy cars)
	event = Intro.plan("event", { apex = K.Launch.Apex, facing = Intro.facing(nil), rings = RINGS, screen = Intro.ScreenFace, convoy = 4 }),
}
check("A the event cut found its road (no fallback)", plans.event.cut == "event" and plans.event.fellBack == nil, plans.event.fellBack)

-- A  the sums
for cut, plan in plans do
	local want = Intro.cutLength(cut)
	check(("A cut %s's shots add up to Intro.Cuts.%s (%.2f)"):format(cut, cut, want), math.abs(plan.length - want) < 1e-6, plan.length)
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

-- B  the car's path
local DT = 1 / 240
for cut, plan in plans do
	local prev = nil
	local worst, worstAt = 0, nil
	local cutJumps = {}
	local peak = 0
	local maxTurn = 0
	for i = 0, math.floor((plan.length + 1.5) / DT) do
		local t = i * DT
		local st = Intro.car(plan, t)
		if prev and prev.shown and st.shown then
			local d = (st.centre - prev.st.centre).Magnitude
			local _, i0 = Intro.shotAt(plan, prev.t)
			local _, i1 = Intro.shotAt(plan, t)
			local pair = plan.shots[i0].id .. ">" .. plan.shots[i1].id
			-- (RING RUN: the event cut's road shots are an elision, a new place each: E1>E2, E2>E3, E3>E4; E4>B is continuous)
			local scene = pair == "A4>B" or pair == "E1>E2" or pair == "E2>E3" or pair == "E3>E4"
			-- the attitude's turn rate
			local r0, r1 = prev.st.cf.Rotation, st.cf.Rotation
			local _, ang = (r0:Inverse() * r1):ToAxisAngle()
			if not scene then
				if t < plan.length then
					peak = math.max(peak, d / DT)
				end
				maxTurn = math.max(maxTurn, math.deg(math.abs(ang)) / DT)
			end
			-- no step over what the path's own speed allows (its speed both sides x dt x 1.5, + 0.05)
			local allow = math.max(prev.st.vel.Magnitude, st.vel.Magnitude) * DT * 1.5 + 0.05
			local bad = d > allow
			if i0 == i1 or t >= plan.length then
				if bad and d > worst then
					worst, worstAt = d, ("%s at %.3f: %.3f over %.3f"):format(plan.shots[i1].id, t, d, allow)
				end
			else
				table.insert(cutJumps, { plan.shots[i0].id .. ">" .. plan.shots[i1].id, d, bad and not scene, allow })
			end
		end
		prev = { t = t, st = st, shown = st.shown }
	end
	check(("B cut %s: the car's path has no jump inside a shot"):format(cut), worst == 0, worstAt)
	local parts = {}
	for _, j in cutJumps do
		check(("B cut %s: the car continuous across %s (or a new scene)"):format(cut, j[1]), not j[3], ("%.2f studs, %.2f allowed"):format(j[2], j[4]))
		table.insert(parts, ("%s %.2f"):format(j[1], j[2]))
	end
	note(("cut %-6s car: peak %.0f studs/s, attitude turns at most %.0f deg/s; steps at the cuts: %s"):format(cut, peak, maxTurn, table.concat(parts, ", ")))
	-- the contact and the release inside the bounce shot
	if plan.ev.contact then
		local C = plan.byId.C or plan.byId.Cb
		check(("B cut %s: the contact and the release are inside the bounce shot"):format(cut), plan.ev.contact > C.t and plan.ev.release < C.t + C.len)
		local st = Intro.car(plan, plan.ev.contact)
		local front = st.cf * V3(0, 0, -Intro.N.FrontAxle)
		check(("B cut %s: the front wheels are at the mat's near edge at the contact"):format(cut), math.abs(front.Z - Intro.N.MatNear) < 0.05, front.Z)
		note(("cut %-6s contact %.3f s (car %.1f studs/s), release %.3f s"):format(cut, plan.ev.contact, plan.ev.contactV or 0, plan.ev.release))
	end
	-- the hold's car where the dive's body appears (apex + 3): over its roof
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
	-- a segment against an axis-aligned box (slab test)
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
local frames = {}
for cut, plan in plans do
	local insideCar, insideCastle, through, offFrame = {}, {}, {}, {}
	local smallest = math.huge
	local holdSize = 0
	local perShot, under8 = {}, {}
	frames[cut] = { shots = {}, samples = {} }
	for _, s in plan.shots do
		table.insert(frames[cut].shots, { id = s.id, t = s.t, len = s.len, job = s.job })
	end
	for i = 0, math.floor((plan.length + 3) / (1 / 60)) do
		local t = i / 60
		local cam, fov = Intro.camera(plan, t)
		local st = Intro.car(plan, t)
		local shot = Intro.shotAt(plan, t)
		local id = if t >= plan.length then "Hold" else shot.id
		local box = st.cf * CF(0, 2.15, 0)
		if st.shown and inBox(cam.Position, box, CAR_HALF) then
			-- (the close-ups' lenses stand over the bonnet on purpose: there, at least 0.6 over its surface)
			local l = st.cf:PointToObjectSpace(cam.Position)
			local overHood = l.Z > -8 and l.Z < -3.6 and math.abs(l.X) < 2.9 and l.Y > hoodY(l.X, l.Z) + 0.6
			if not overHood and id ~= "E1" then -- (RING RUN: E1's lens is in the cabin on purpose: section J checks it)
				insideCar[id] = true
			end
		end
		if inBox(cam.Position, CF(CASTLE_C), CASTLE_H) then
			insideCastle[id] = true
		end
		-- the close-ups look over the car's body at the copy, never through it (the bonnet's line; the cabin as a box 4.1 high)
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
		local outside = string.sub(id, 1, 1) ~= "A" and id ~= "E1" -- (RING RUN: E1 is in the cabin)
		if outside and st.shown then
			if segHitsBox(cam.Position, st.centre, CASTLE_C, CASTLE_H) and not inBox(st.centre, CF(CASTLE_C), CASTLE_H) then
				through[id] = true
			end
			-- in frame (16:9 master, vertical fov); its size: the car's 16 studs over the frame's height there
			local l = cam:PointToObjectSpace(st.centre)
			local depth = -l.Z
			local tanV = math.tan(RAD(fov) / 2)
			local inF = depth > 0 and math.abs(l.Y / depth) <= tanV and math.abs(l.X / depth) <= tanV * 16 / 9
			local size = if depth > 0 then 16 / (2 * depth * tanV) else 0
			-- (C / C2: the car may leave the top of the frame as it shoots up; their last 0.6 s)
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
				-- the time a shot holds the car under 8 % of the frame's height
				if size < 0.08 then
					under8[id] = (under8[id] or 0) + 1 / 60
				end
			end
		end
		if i % 6 == 0 then
			table.insert(frames[cut].samples, {
				t = r2(t), shot = id, cam = { cam.Position.X, cam.Position.Y, cam.Position.Z }, look = { cam.LookVector.X, cam.LookVector.Y, cam.LookVector.Z },
				fov = r2(fov), car = { st.centre.X, st.centre.Y, st.centre.Z }, fwd = { st.cf.LookVector.X, st.cf.LookVector.Y, st.cf.LookVector.Z },
				up = { st.cf.UpVector.X, st.cf.UpVector.Y, st.cf.UpVector.Z }, k = (Intro.squash(plan, t)), shown = st.shown,
			})
		end
	end
	for id in insideCar do
		check(("C cut %s %s: the lens never inside the car"):format(cut, id), false)
	end
	for id in insideCastle do
		check(("C cut %s %s: the lens never inside the castle"):format(cut, id), false)
	end
	for id in through do
		check(("C cut %s %s: the lens never looks through the castle at the car"):format(cut, id), false)
	end
	for id, n in offFrame do
		check(("C cut %s %s: the car in frame in every outside shot"):format(cut, id), false, n .. " frames off")
	end
	check(("C cut %s: the lens checks ran"):format(cut), true)
	check(("C cut %s: the hold's car is big (>= 0.3 of the frame's height)"):format(cut), holdSize >= 0.3, r2(holdSize))
	note(("cut %-6s lens: the hold's car %.0f %% of the frame's height; the smallest it gets in an outside shot %.1f %%"):format(cut, holdSize * 100, smallest * 100))
	local rows = {}
	for _, s in plan.shots do
		local ps = perShot[s.id]
		if ps then
			table.insert(rows, ("%s %.1f %% at %.2f s (under 8 %%: %.2f s)"):format(s.id, ps.size * 100, ps.t, under8[s.id] or 0))
		end
	end
	note(("cut %-6s the car's smallest per outside shot: %s"):format(cut, table.concat(rows, "; ")))
end

-- D  forward kinematics at the cuts (the same body on screen both sides)
do
	local plan = plans.full
	local set = plan.ctx.set
	local function standAt(t)
		local root = Intro.standRoot(plan, t)
		return {
			R = (fkPart("RightHand", Clips.vest, t, root) * GRIP).Position,
			L = (fkPart("LeftHand", Clips.vest, t, root) * GRIP).Position,
			H = fkPart("Head", Clips.vest, t, root).Position,
		}
	end
	local eps = 1 / 120
	local rows = {}
	for _, cutAt in { 2.2, 4.2, 6.0 } do
		local a, b = standAt(cutAt - eps), standAt(cutAt + eps)
		local dR, dL, dH = (a.R - b.R).Magnitude, (a.L - b.L).Magnitude, (a.H - b.H).Magnitude
		check(("D the standing body at the cut %.1f: hands and head move <= 0.1 stud across it"):format(cutAt), math.max(dR, dL, dH) <= 0.1, ("%.3f %.3f %.3f"):format(dR, dL, dH))
		table.insert(rows, ("cut %.1f: R hand %s, L hand %s, head %s (moved %.3f / %.3f / %.3f over 1/60 s)"):format(cutAt, vstr(set.body:PointToObjectSpace(a.R)),
			vstr(set.body:PointToObjectSpace(a.L)), vstr(set.body:PointToObjectSpace(a.H)), dR, dL, dH))
	end
	-- the seated take: the seat's base (DriverPose's) is the same both sides; the take's own angles
	local DP_BASE = nil
	for cut, p in plans do
		for i = 2, #p.shots do
			local s0, s1 = p.shots[i - 1], p.shots[i]
			if s0.id ~= "A4" and string.sub(s0.id, 1, 1) ~= "A" then
				local t = s1.t
				local function seatAt(x)
					local clip = p.seat
					local tt = Clips.seatTime(clip, x)
					local root = CF(0, 3, 0)
					local off = clip.tracks.Offset
					if off then
						local ox, oy, oz = Rig.sample(off, tt)
						root = root * CF(ox, oy, oz)
					end
					return { H = fkPart("Head", clip, tt, root).Position, R = (fkPart("RightHand", clip, tt, root) * GRIP).Position }
				end
				local a, b = seatAt(t - eps), seatAt(t + eps)
				local d = math.max((a.H - b.H).Magnitude, (a.R - b.R).Magnitude)
				check(("D cut %s %s>%s: the driver's head and hands move <= 0.1 across it"):format(cut, s0.id, s1.id), d <= 0.1, ("%.3f"):format(d))
				if cut == "full" then
					table.insert(rows, ("cut %.2f %s>%s (driver, seat frame): head %s, R hand %s, moved %.3f"):format(t, s0.id, s1.id, vstr(a.H), vstr(a.R), d))
				end
			end
		end
	end
	for _, r in rows do
		note("FK " .. r)
	end
	-- the grab: the hand where the vest's grip is
	local root = Intro.standRoot(plan, Clips.Times.Grab)
	local hand = (fkPart("RightHand", Clips.vest, Clips.Times.Grab, root) * GRIP).Position
	local grip = set.vestRest * Intro.Vest.Grip
	check("D at the grab the right hand is on the vest's strap (0.02)", (hand - grip).Magnitude < 0.02, (hand - grip).Magnitude)
	-- the hand still from 0.95 to 1.15 (the vest is put where it is)
	local h0 = (fkPart("RightHand", Clips.vest, 0.95, Intro.standRoot(plan, 0.95)) * GRIP).Position
	local h1 = (fkPart("RightHand", Clips.vest, 1.15, Intro.standRoot(plan, 1.15)) * GRIP).Position
	check("D the hand is still over the grab (0.95 .. 1.15)", (h0 - h1).Magnitude < 1e-4, (h0 - h1).Magnitude)
end

-- E  the vest's stages
do
	local plan = plans.full
	local function fk(t)
		local root = Intro.standRoot(plan, t)
		local hand = fkPart("RightHand", Clips.vest, t, root)
		return { hand = hand, grip = hand * GRIP, ut = fkPart("UpperTorso", Clips.vest, t, root) }
	end
	local T = Clips.Times
	local eps = 1 / 600
	local worst = 0
	for _, at in { T.Lift, T.Hang, T.Both, T.On, T.Settled } do
		local _, a = Intro.vest(plan, at - eps, fk, 1)
		local _, b = Intro.vest(plan, at + eps, fk, 1)
		local d = (a.Position - b.Position).Magnitude
		local r = math.deg(math.abs(select(2, (a.Rotation:Inverse() * b.Rotation):ToAxisAngle())))
		check(("E the vest continuous at %.2f (<= 0.03 stud, <= 1 deg)"):format(at), d <= 0.03 and r <= 1, ("%.3f / %.2f"):format(d, r))
		worst = math.max(worst, d)
	end
	-- its fastest move (the cheat behind the A1 -> A2 cut is the fast one)
	local fastest, at = 0, 0
	local prev = nil
	for i = 0, 800 do
		local t = i / 100
		local _, w = Intro.vest(plan, t, fk, 1)
		if prev then
			local v = (w.Position - prev).Magnitude * 100
			if v > fastest then
				fastest, at = v, t
			end
		end
		prev = w.Position
	end
	note(("the vest: fastest %.1f studs/s at %.2f s (shot %s)"):format(fastest, at, (Intro.shotAt(plan, at)).id))
	local attach = Intro.vest(plan, T.Settled + 0.01, fk, 1)
	check("E the vest is on the torso from Settled on", attach == "torso")
end

-- F  the castle
for cut, plan in plans do
	if plan.ev.contact then
		local c = plan.ev.contact
		local deepest, last = 1, nil
		local jump = 0
		for i = -50, 400 do
			local t = c + i / 200
			local k = Intro.squash(plan, t)
			deepest = math.min(deepest, k)
			if last then
				jump = math.max(jump, math.abs(k - last))
			end
			last = k
		end
		check(("F cut %s: 1 before the contact"):format(cut), (Intro.squash(plan, c - 0.01)) == 1)
		check(("F cut %s: its deepest is 1 - Squash"):format(cut), math.abs(deepest - (1 - K.Intro.Bouncer.Squash)) < 0.01, deepest)
		check(("F cut %s: 1 again by SquashEnd"):format(cut), (Intro.squash(plan, c + Intro.N.SquashEnd + 0.01)) == 1)
		check(("F cut %s: no step over 0.04 in 1/200 s"):format(cut), jump < 0.04, jump)
	end
end

-- G  into the hold
for cut, plan in plans do
	local a = Intro.car(plan, plan.length - 1e-4)
	local b = Intro.car(plan, plan.length + 1e-4)
	check(("G cut %s: the car continuous into the hold"):format(cut), (a.centre - b.centre).Magnitude < 0.05, (a.centre - b.centre).Magnitude)
	local ca = Intro.camera(plan, plan.length - 1e-4)
	local cb = Intro.camera(plan, plan.length + 1e-4)
	check(("G cut %s: the lens continuous into the hold"):format(cut), (ca.Position - cb.Position).Magnitude < 0.05, (ca.Position - cb.Position).Magnitude)
	local dirOk = (a.cf.LookVector - plan.facing).Magnitude < 0.02
	check(("G cut %s: the hold car faces the dive's way (Skydive.launchDir)"):format(cut), dirOk)
end

-- H  sound
do
	local src = read(SRC .. "Shared/AdminAbuse/Config.lua")
	local names = {}
	for name in string.gmatch(src, "\n\t([%w_]+) = { id = \"rbxassetid://%d+\"") do
		names[name] = true
	end
	for name, spec in Intro.SoundRows do
		check(("H sound row %s is CineSounds.%s"):format(name, spec.from), names[spec.from] == true)
	end
end

-- I  SKYDIVE 4's sky shots
do
	local D = Intro.Deck
	note(("the sky: apex y %.0f, deck y %.0f, band %.0f .. %.0f; %d sky rings staged by S%s"):format(K.Launch.Apex.Y, D.y, D.bottom, D.top, #SKY_RINGS,
		if FIRST then (", the first at y %.0f, r %.0f"):format(FIRST.cf.Position.Y, FIRST.r or FIRST.radius or 32) else ""))
	for cut, plan in plans do
		local D1 = plan.byId.D1
		local dk = plan.ev.deck
		check(("I cut %s: the car passes the cloud deck"):format(cut), dk ~= nil)
		if dk then
			check(("I cut %s: the deck inside D1, 0.6 s in and 0.4 s before its end"):format(cut), dk >= D1.t + 0.6 and dk <= D1.t + D1.len - 0.4, ("%.2f in D1 %.2f .. %.2f"):format(dk, D1.t, D1.t + D1.len))
			local y = Intro.car(plan, dk).centre.Y
			check(("I cut %s: at ev.deck the car is at the deck"):format(cut), math.abs(y - D.y) < 1, y)
		end
		-- the time in the band, the climb, the speeds
		local inBand, dips, peak, peakAt, jump = 0, 0, 0, 0, 0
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
			if st.vel.Magnitude > peak then
				peak, peakAt = st.vel.Magnitude, t
			end
			prevY, prevV = cy, st.vel
		end
		check(("I cut %s: the climb never dips"):format(cut), dips == 0, dips)
		check(("I cut %s: through the band in DeckTime s (%.2f)"):format(cut, Intro.N.DeckTime), math.abs(inBand - Intro.N.DeckTime) < 0.03, ("%.3f"):format(inBand))
		check(("I cut %s: the warp's speed has no step (studs/s in 1/1000 s)"):format(cut), jump < 25, jump)
		local s0, s1 = Intro.warpS(plan, 0), Intro.warpS(plan, plan.sky.len)
		local mono = true
		local last = -1
		for u = 0, plan.sky.len, 0.002 do
			local x = Intro.warpS(plan, u)
			if x < last - 1e-9 then
				mono = false
			end
			last = x
		end
		check(("I cut %s: the warp runs 0 .. 1 and never back"):format(cut), s0 == 0 and math.abs(s1 - 1) < 1e-9 and mono)
		local throw = Intro.car(plan, D1.t - 1e-4).vel
		local d1v = Intro.car(plan, D1.t + 1e-4).vel
		check(("I cut %s: D1 starts at the throw's speed"):format(cut), (throw - d1v).Magnitude < 2, (throw - d1v).Magnitude)
		note(("cut %-6s sky: deck at %.2f s (D1 %.2f .. %.2f), %.2f s in the band, peak %.0f studs/s at %.2f s, at the band %.0f studs/s"):format(cut, dk or -1, D1.t, D1.t + D1.len, inBand, peak, peakAt,
			if dk then Intro.car(plan, dk).vel.Magnitude else 0))
		-- after the deck, D1's lens shows open sky: the frame's top edge over the horizon by D1's end
		local cam, fov = Intro.camera(plan, D1.t + D1.len - 0.01)
		local top = math.deg(math.asin(cam.LookVector.Y)) + fov / 2
		check(("I cut %s: D1 ends with sky in the top of the frame (its top edge over the horizon)"):format(cut), top > 5, ("%.1f deg"):format(top))
		local camB, fovB = Intro.camera(plan, D1.t + 0.3)
		note(("cut %-6s D1 lens: look %.0f deg at its start, %.0f deg at its end (frame top %.0f deg)"):format(cut, math.deg(math.asin(camB.LookVector.Y)), math.deg(math.asin(cam.LookVector.Y)), top))
		-- the hold frames the first sky ring, the car whole
		if FIRST then
			local h, hf = Intro.camera(plan, plan.length + 0.01)
			local l = h:PointToObjectSpace(FIRST.cf.Position)
			local depth = -l.Z
			local tanV = math.tan(RAD(hf) / 2)
			local vy, vx = l.Y / depth, l.X / depth
			local inF = depth > 0 and math.abs(vy) <= tanV and math.abs(vx) <= tanV * 16 / 9
			check(("I cut %s: the hold frames the first sky ring"):format(cut), inF, ("x %.2f y %.2f of %.2f"):format(vx, vy, tanV))
			local st = Intro.car(plan, plan.length + 0.01)
			local whole = true
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local c = st.cf * CF(0, 2.15, 0) * V3(sx * 3.9, sy * 2.15, sz * 8.1)
						local lc = h:PointToObjectSpace(c)
						local dc = -lc.Z
						if not (dc > 0 and math.abs(lc.Y / dc) <= tanV and math.abs(lc.X / dc) <= tanV * 16 / 9) then
							whole = false
						end
					end
				end
			end
			check(("I cut %s: the hold's car is whole in the frame"):format(cut), whole)
			note(("cut %-6s hold: aim %s (Cam.Hold.at %s); the first sky ring at %.0f %% of the half-height under the middle, %.0f studs off"):format(cut, vstr(plan.holdAt), vstr(Intro.Cam.Hold.at), -vy / tanV * 100, depth))
		end
		-- the film's car never flies through a sky ring (its box's half-diagonal 9.2 + the ring's tube 3 off the ring's circle)
		local worst, worstRing = math.huge, nil
		for t = D1.t, plan.length + 2, 1 / 240 do
			local c = Intro.car(plan, t).centre
			for _, r in SKY_RINGS do
				local cf = r.cf
				local v = c - cf.Position
				local n = cf.LookVector
				local hgt = v:Dot(n)
				local radial = (v - n * hgt).Magnitude
				local d = math.sqrt((radial - (r.r or r.radius or 32)) ^ 2 + hgt * hgt)
				if d < worst then
					worst, worstRing = d, r.index
				end
			end
		end
		if #SKY_RINGS > 0 then
			check(("I cut %s: the film's car never flies through a sky ring (nearest %.0f studs, ring %s)"):format(cut, worst, tostring(worstRing)), worst > 12.2)
		end
	end
end

-- J  RING RUN 2026-11-27: the event cut
do
	local ev = plans.event
	local run = plans.run
	local by, rby = ev.byId, run.byId
	-- J1 its shots and its length
	local want = Intro.cutLength("event")
	check("J1 Intro.cutLength('event') is S's Cuts.event or E1..E4 + the run cut", (K.Intro.Cuts.event ~= nil and want == K.Intro.Cuts.event) or (K.Intro.Cuts.event == nil and math.abs(want - (10.2 + K.Intro.Cuts.run)) < 1e-9), want)
	check("J1 the event cut is 19.2 s at today's numbers", math.abs(ev.length - 19.2) < 1e-6, ev.length)
	local order = {}
	for _, s in ev.shots do
		table.insert(order, s.id)
	end
	check("J1 the order E1 E2 E3 E4 B C D1 D2", table.concat(order, " ") == "E1 E2 E3 E4 B C D1 D2", table.concat(order, " "))
	-- J2 the flying start: E4's end is B's start, the contact where the run cut has it, C D1 D2 and the hold the run cut's
	local a = Intro.car(ev, by.B.t - 1e-4)
	local b = Intro.car(ev, by.B.t + 1e-4)
	check("J2 E4 -> B: the car continuous (< 0.05)", (a.centre - b.centre).Magnitude < 0.05, (a.centre - b.centre).Magnitude)
	check("J2 E4 -> B: the same heading and speed", (a.cf.LookVector - b.cf.LookVector).Magnitude < 1e-3 and math.abs(a.speed - b.speed) < 1e-3, ("%.3f vs %.3f"):format(a.speed, b.speed))
	check("J2 B's flying start is z 4991.5 at 120", math.abs(ev.eventRun.z0 - 4991.5) < 1e-6 and ev.eventRun.v == 120, ev.eventRun.z0)
	local dE, dR = ev.ev.contact - by.C.t, run.ev.contact - rby.C.t
	check("J2 the contact 0.444 s into C, as the run cut's", math.abs(dE - dR) < 1e-9 and math.abs(dE - 0.4442) < 0.001, ("%.4f / %.4f"):format(dE, dR))
	local worst = 0
	for i = 0, math.floor((run.length - rby.C.t + 1.5) * 120) do
		local u = i / 120
		local ce = Intro.car(ev, by.C.t + u).centre
		local cr = Intro.car(run, rby.C.t + u).centre
		worst = math.max(worst, (ce - cr).Magnitude)
	end
	check("J2 from C on the car is the run cut's (the same bounce, sky and hold)", worst < 1e-6, worst)
	local worstCam = 0
	for i = 0, math.floor((run.length - rby.C.t) * 60) do
		local u = i / 60
		local c1 = Intro.camera(ev, by.C.t + u)
		local c2 = Intro.camera(run, rby.C.t + u)
		worstCam = math.max(worstCam, (c1.Position - c2.Position).Magnitude)
	end
	check("J2 from C on the lens is the run cut's", worstCam < 1e-6, worstCam)
	-- J3 the road: the car's line against the chain's straight node-to-node deck; the lanes on the deck
	local Net = load(SRC .. "Shared/", "RoadNetwork")
	local rt = ev.road
	local poly = {}
	do
		local R = Intro.EventRoad
		local byName = {}
		for _, c in Net.Chains do
			byName[c.name] = c
		end
		local names = {}
		for _, row in R.chains do
			local list = byName[row[1]].nodes
			for i = 1, #list do
				local nm = if row[2] then list[#list + 1 - i] else list[i]
				if names[#names] ~= nm then
					table.insert(names, nm)
				end
			end
		end
		for _, nm in names do
			table.insert(poly, Net.Nodes[nm] + V3(0, 0.4, 0))
		end
	end
	local function polyOff(p)
		local best, bestV = math.huge, 0
		for i = 1, #poly - 1 do
			local A, B = poly[i], poly[i + 1]
			local d = B - A
			local x = math.clamp((p - A):Dot(d) / d:Dot(d), 0, 1)
			local q = A + d * x
			local flatD = Vector3.new(p.X - q.X, 0, p.Z - q.Z).Magnitude
			if flatD < best then
				best, bestV = flatD, p.Y - q.Y
			end
		end
		return best, bestV
	end
	local lat, vert = 0, 0
	for _, id in { "E1", "E2", "E3", "E4" } do
		local s = by[id]
		for i = 0, 40 do
			local t = s.t + s.len * i / 40 - (if i == 40 then 1e-4 else 0)
			local es = ev.eshot[id]
			local centre
			if id == "E4" then
				centre = V3(2000, 420.4, es.z0 + es.v * (t - s.t))
			else
				centre = (Intro.roadAt(rt, es.s0 + es.v * (t - s.t)))
			end
			local l, v = polyOff(centre)
			lat, vert = math.max(lat, l), math.max(vert, math.abs(v))
		end
	end
	check("J3 the film's road line within 1.5 studs of the chain's node-to-node line", lat < 1.5, ("%.2f"):format(lat))
	check("J3 the film's road line within 0.15 of the deck's height there", vert < 0.15, ("%.3f"):format(vert))
	note(("event road: %d nodes, route %.0f studs; the film's line off the node-to-node line at most %.2f across, %.3f up / down"):format(#poly, rt.length, lat, vert))
	local half = Net.Width.highway / 2
	check("J3 the convoy's outer lane is on the highway's deck (lane + half a car inside half the width)", Intro.N.Event.Outer + 3.9 < half, half)
	local aveHalf = 52 / 2
	check("J3 the avenue's convoy is on the avenue's deck", Intro.N.Event.AveSide + 3.9 < aveHalf)
	-- J4 the convoy: only in E2 .. E4, no two cars meet, the lens in none
	local meets, lensIn, outside = 0, 0, 0
	local nearest = math.huge
	for i = 0, math.floor(ev.length * 60) do
		local t = i / 60
		local shot = Intro.shotAt(ev, t)
		local cars = { Intro.car(ev, t).cf }
		for k = 1, 4 do
			local cf = Intro.convoy(ev, t, k)
			if cf then
				table.insert(cars, cf)
				if shot.id ~= "E2" and shot.id ~= "E3" and shot.id ~= "E4" then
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
				nearest = math.min(nearest, (cars[x].Position - cars[y].Position).Magnitude)
			end
		end
		local cam = Intro.camera(ev, t)
		for k = 2, #cars do
			if inBox(cam.Position, cars[k] * CF(0, 2.15, 0), CAR_HALF) then
				lensIn += 1
			end
		end
	end
	check("J4 the convoy shows in E2 .. E4 only", outside == 0, outside)
	check("J4 no two cars of the convoy meet (boxes 7.8 x 16.2)", meets == 0, meets)
	check("J4 the lens is in no convoy car", lensIn == 0, lensIn)
	check("J4 a phone's convoy is 2", Intro.plan("event", { apex = K.Launch.Apex, facing = Intro.facing(nil), convoy = Intro.N.Event.Phone }).convoyN == 2)
	note(("event convoy: 4 cars %d studs apart, the nearest two centres %.1f studs"):format(Intro.N.Event.Gap, nearest))
	-- J5 the call: the lens in the cabin before the screen; the head turned to it mid-shot, back on the road by the cut
	local E1 = by.E1
	local function headYaw(t)
		local tt = Clips.seatTime(ev.seat, t)
		local _, ry = Rig.sample(ev.seat.tracks.Neck, tt)
		return ry
	end
	check("J5 the driver glances at the screen (the neck turned right >= 20 deg mid-shot)", headYaw(E1.t + Clips.Call.Hold - 0.1) <= -20, headYaw(E1.t + Clips.Call.Hold - 0.1))
	check("J5 and looks ahead again by E1's end (its first value, 0.2 s before the cut)", math.abs(headYaw(E1.t + E1.len - 0.2) - headYaw(E1.t)) < 1e-6, headYaw(E1.t + E1.len - 0.2))
	local inCab, faces, dist = true, true, 0
	for i = 0, 20 do
		local t = E1.t + E1.len * i / 20 - (if i == 20 then 1e-4 else 0)
		local cam = Intro.camera(ev, t)
		local car = Intro.car(ev, t).cf
		local l = car:PointToObjectSpace(cam.Position)
		if not (math.abs(l.X) < 2.6 and l.Y > 1.6 and l.Y < 3.9 and l.Z > -3.5 and l.Z < 3) then
			inCab = false
		end
		local face = car * Intro.ScreenFace
		if (face.Position - cam.Position):Dot(cam.LookVector) <= 0 or face.LookVector:Dot(cam.LookVector) < 0.5 then
			-- (the display's own look is -Z: the camera faces it when its look points into the display)
			faces = false
		end
		dist = math.max(dist, (face.Position - cam.Position).Magnitude)
	end
	check("J5 E1's lens is in the cabin all shot", inCab)
	check("J5 E1's lens looks at the display face", faces)
	check("J5 E1's lens is about 1.3 studs off the display (<= 1.5)", dist <= 1.5, dist)
	-- the driver's head is not in front of that lens (its centre at the seat's eye, the Roadster's (-1.3, 3.3, 0.85))
	local head = V3(-1.3, 3.3, 0.85)
	local cam0 = Intro.camera(ev, E1.t + 0.5)
	local car0 = Intro.car(ev, E1.t + 0.5).cf
	local lh = cam0:PointToObjectSpace(car0 * head)
	check("J5 the driver's head is not in E1's frame centre (behind or off to the side)", lh.Z > 0 or math.abs(lh.X) > 0.6, vstr(lh))
	local noScreen = Intro.plan("event", { apex = K.Launch.Apex, facing = Intro.facing(nil), convoy = 4 })
	local camN = Intro.camera(noScreen, noScreen.byId.E1.t + 1)
	local carN = Intro.car(noScreen, noScreen.byId.E1.t + 1).cf
	local lN = carN:PointToObjectSpace(camN.Position)
	check("J5 no screen: E1 from the passenger's eye, in the cabin, looking ahead", math.abs(lN.X) < 2.6 and lN.Y > 1.6 and lN.Y < 3.9 and camN.LookVector:Dot(carN.LookVector) > 0.9, vstr(lN))
	-- J6 the streaming points
	local focusAt = (K.Intro.FilmFocus) or V3(2000, 420, 4650)
	local spots = Intro.eventSpots(ev)
	local far = 0
	for _, sp in spots do
		far = math.max(far, (sp.pos - focusAt).Magnitude)
	end
	check("J6 the streaming points: every road shot's first and last + the runway (10)", #spots == 10, #spots)
	check("J6 every streaming point within 900 of Intro.FilmFocus", far <= 900, ("%.0f"):format(far))
	local runSpots = Intro.eventSpots(run)
	check("J6 the run cut's points: the runway's two", #runSpots == 2 and runSpots[1].runway and runSpots[2].runway, #runSpots)
	note(("event streaming points: %d, the farthest %.0f studs from FilmFocus %s"):format(#spots, far, vstr(focusAt)))
	-- J7 the sound: every cue the event names is a row the film keeps
	local src = read(SRC .. "Shared/AdminAbuse/Config.lua")
	local rows = {}
	for name in string.gmatch(src, "\n\t([%w_]+) = { id = \"rbxassetid://%d+\"") do
		rows[name] = { id = "rbxassetid://1" }
	end
	local film = Intro.audio(ev, rows)
	local got = {}
	for _, c in film.Shots.Cues do
		got[c[2]] = true
	end
	for _, nm in { "ring", "beep", "gear", "flame", "passHero", "whooshBig", "whoosh", "elecPass" } do
		check("J7 the event's cue " .. nm .. " is played", got[nm] == true)
	end
	check("J7 E1 is an inside shot for the mix (muffled)", ev.audioShots[1].kind == "INT" and ev.audioShots[2].kind == "EXT")
	check("J7 no tyre chirp at B's flying start", not got.chirp or (function()
		for _, c in film.Shots.Cues do
			if c[2] == "chirp" then
				return false
			end
		end
		return true
	end)())
	-- J8 the subject big enough in E2 .. E4 (the smallest it gets, of the frame's height, 16:9)
	for _, id in { "E2", "E3", "E4" } do
		local s = by[id]
		local smallest = math.huge
		for i = 0, 60 do
			local t = s.t + s.len * i / 60 - (if i == 60 then 1e-4 else 0)
			local cam, fov = Intro.camera(ev, t)
			local st = Intro.car(ev, t)
			local depth = -cam:PointToObjectSpace(st.centre).Z
			smallest = math.min(smallest, 16 / (2 * depth * math.tan(RAD(fov) / 2)))
		end
		check(("J8 %s: the car at least 9 %% of the frame's height"):format(id), smallest >= 0.09, ("%.1f %%"):format(smallest * 100))
	end
	-- J10 the fixed lenses stand off the road's deck (never inside the road), above its level
	for _, id in { "E2", "E3", "E4" } do
		local s = by[id]
		local worstIn = nil
		for i = 0, 10 do
			local cam = Intro.camera(ev, s.t + s.len * i / 10 - (if i == 10 then 1e-4 else 0))
			local l, v = polyOff(cam.Position)
			local halfW = if id == "E4" then 26 else half
			if l < halfW + 1 and math.abs(v) < 2 then
				worstIn = ("%.1f across, %.1f up"):format(l, v)
			end
			if v < 1 and l < halfW + 12 then
				worstIn = ("under the deck's level beside it: %.1f across, %.1f up"):format(l, v)
			end
		end
		check(("J10 %s's lens off the deck and over its level"):format(id), worstIn == nil, worstIn)
	end
	-- J11 DIVE AGAIN's jets cut from where the server puts its start (the car's ground or the body): the islet's slots, the
	-- runway's head, Cloud Nine's avenue, a far town: the climb still passes the deck, never dips, ends in the hold
	for _, row in {
		{ "the islet's pad", K.Launch.Pads[2].pos }, { "an islet slot", V3(2260 + 77, K.Land.Islet.top, 3300) },
		{ "the runway's head", V3(2000, 420.4, 5128) }, { "the avenue", V3(2000, 420.4, 4560) }, { "Downtown", V3(0, 0.4, 0) },
	} do
		local p0 = row[2]
		local pj = Intro.plan("jets", { apex = K.Launch.Apex, facing = Intro.facing(nil), start = CFrame.lookAt(p0, p0 + V3(1, 0, 0.3)), rings = RINGS })
		local dips, peak, prevY = 0, 0, nil
		for t = pj.byId.D1.t, pj.length, 1 / 500 do
			local st = Intro.car(pj, t)
			if prevY and st.centre.Y < prevY - 1e-6 then
				dips += 1
			end
			prevY = st.centre.Y
			peak = math.max(peak, st.vel.Magnitude)
		end
		local a, b = Intro.car(pj, pj.length - 1e-4), Intro.car(pj, pj.length + 1e-4)
		local ok = pj.warn == nil and pj.ev.deck ~= nil and dips == 0 and (a.centre - b.centre).Magnitude < 0.05
		check(("J11 DIVE AGAIN from %s: through the deck, never dipping, into the hold"):format(row[1]), ok, ("deck %s dips %d"):format(tostring(pj.ev.deck), dips))
		note(("DIVE AGAIN from %s (%.0f studs from the apex across): the climb's peak %.0f studs/s"):format(row[1], Vector3.new(p0.X - K.Launch.Apex.X, 0, p0.Z - K.Launch.Apex.Z).Magnitude, peak))
	end
	-- J9 the boost: lit from 0.2 s before E1's end to 0.5 s before B's
	check("J9 BOOST off in E1 until its last 0.2 s, on through E2 .. E4 and B", not Intro.car(ev, E1.t + 1).boost and Intro.car(ev, E1.t + E1.len - 0.1).boost
		and Intro.car(ev, by.E3.t + 1).boost and Intro.car(ev, by.B.t + 0.05).boost and not Intro.car(ev, by.B.t + by.B.len - 0.3).boost)
end

-- the storyboard's panels (cut "full"): each shot at one moment, the whole scene as boxes (the camera, the car, the copy's parts,
-- the vest, the castle's squash)
local SIZES = {
	HumanoidRootPart = V3(2, 2, 1), LowerTorso = V3(2, 0.4, 1), UpperTorso = V3(2, 1.6, 1), Head = V3(1.2, 1.2, 1.2),
	RightUpperArm = V3(1, 1.17, 1), RightLowerArm = V3(1, 1.05, 1), RightHand = V3(1, 0.3, 1),
	LeftUpperArm = V3(1, 1.17, 1), LeftLowerArm = V3(1, 1.05, 1), LeftHand = V3(1, 0.3, 1),
}
local function cf12(c)
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = c:GetComponents()
	return { x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 }
end
local panels = {}
do
	local plan = plans.full
	local by = plan.byId
	local at = { A1 = 1.0, A2 = 2.55, A3 = 4.8, A4 = 7.4, B = by.B.t + 1.9, C = plan.ev.contact + 0.3, D1 = by.D1.t + 0.8, D2 = by.D2.t + 1.0, Hold = plan.length + 0.8 }
	local order = { "A1", "A2", "A3", "A4", "B", "C", "D1", "D2", "Hold" }
	local function fk(t)
		local root = Intro.standRoot(plan, t)
		local hand = fkPart("RightHand", Clips.vest, t, root)
		return { hand = hand, grip = hand * GRIP, ut = fkPart("UpperTorso", Clips.vest, t, root) }
	end
	for _, id in order do
		local t = at[id]
		local cam, fov = Intro.camera(plan, t)
		local st = Intro.car(plan, t)
		local p = { id = id, t = t, cam = cf12(cam), fov = fov, car = cf12(st.cf), k = (Intro.squash(plan, t)), parts = {}, boost = st.boost, fly = st.fly }
		if string.sub(id, 1, 1) == "A" then
			local root = Intro.standRoot(plan, t)
			for name, size in SIZES do
				local c = if name == "HumanoidRootPart" then root else fkPart(name, Clips.vest, t, root)
				if name ~= "HumanoidRootPart" then
					table.insert(p.parts, { name = name, cf = cf12(c), size = { size.X, size.Y, size.Z } })
				end
			end
			for _, leg in { { "Right", 0.5 }, { "Left", -0.5 } } do
				-- (the legs: straight under the hips, as the take keeps them but for the last step)
				table.insert(p.parts, { name = leg[1] .. "Leg", cf = cf12(root * CF(leg[2], -2, 0)), size = { 1, 2, 1 } })
			end
			local attach, vw = Intro.vest(plan, t, fk, 1)
			p.vest = cf12(vw)
			p.vestOn = attach
		end
		table.insert(panels, p)
	end
end

-- A1's last moments: the vest rises from the hands to over the shoulders (a rigid vest passes the head): in A1's frame or not
do
	local plan = plans.full
	local function fkAt(t)
		local root = Intro.standRoot(plan, t)
		local hand = fkPart("RightHand", Clips.vest, t, root)
		return { hand = hand, grip = hand * GRIP, ut = fkPart("UpperTorso", Clips.vest, t, root) }
	end
	local function inFrame(cam, fov, p)
		local l = cam:PointToObjectSpace(p)
		local depth = -l.Z
		local tanV = math.tan(RAD(fov) / 2)
		return depth > 0 and math.abs(l.Y / depth) <= tanV and math.abs(l.X / depth) <= tanV * 16 / 9
	end
	local rows = {}
	for _, t in { 1.6, 1.85, 1.95, 2.05, 2.15, 2.19 } do
		local cam, fov = Intro.camera(plan, t)
		local root = Intro.standRoot(plan, t)
		local head = fkPart("Head", Clips.vest, t, root).Position
		local _, vw = Intro.vest(plan, t, fkAt, 1)
		table.insert(rows, ("%.2f s head %s vest %s"):format(t, if inFrame(cam, fov, head) then "IN" else "out", if inFrame(cam, fov, vw.Position) then "IN" else "out"))
	end
	note("A1's lens as the vest goes up: " .. table.concat(rows, "; "))
end

-- the frames for the storyboard
local okJ, json = pcall(serde.encode, "json", { frames = frames, notes = notes, panels = panels, apex = { K.Launch.Apex.X, K.Launch.Apex.Y, K.Launch.Apex.Z },
	rings = (function()
		local S = load(ST .. "Shared/", "Skydive")
		local out = {}
		for _, r in S.rings() do
			table.insert(out, { r.pos.X, r.pos.Y, r.pos.Z, r.radius or 32 })
		end
		return out
	end)(),
	set = (function()
		local set = plans.full.ctx.set
		return { car = { set.car.Position.X, set.car.Position.Y, set.car.Position.Z }, body = { set.body.Position.X, set.body.Position.Y, set.body.Position.Z } }
	end)() })
if okJ then
	fs.writeFile(OUT .. "a2_frames.json", json)
end

for _, n in notes do
	print("  " .. n)
end
for _, f in fails do
	print("FAIL " .. f)
end
print(("a2_intro_check: %d passed, %d failed"):format(pass, fail))
process.exit(if fail > 0 then 1 else 0)
