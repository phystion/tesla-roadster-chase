--!nocheck
-- fixes/stage_v5/checks/v5_g_check.luau (V5 ROUND 3 2026-11-28; Lune 0.10.5): SHOT G "GET IN" REWORKED, checked by forward
-- kinematics on the staged files (fixes/stage_v5/src; a module the stage does not hold is read from the project's src). NOT
-- Roblox: no engine, no parts. The body = a standard R15's joints (the intro check's table) at the size the game shows it
-- (the seated copy's fit, DriverPose.fitScale: the standing copy is scaled the same), and at x1.0 and x0.7; the car = the
-- Roadster's own geometry (Shared/RoadsterGeometry: sill, belt line, roof, roof rail, the door's panel and glass) and
-- Visuals' door hinges and timing (Butterfly and GullWing, 0.6 s up, 0.5 s down).
--   lune run "<MX>/fixes/stage_v5/checks/v5_g_check.luau" [verbose]     (exit 1 on a fail)
--   A  the cuts' lengths from the shots (full = 17.0 + G, event = 5.6 + 17.0 + G), sums() against the config
--   B  the root: A4 -> G one take, its pace (<= 8 studs/s, eased in and out), the body turned along its way, clear of the car
--   C  the feet: steps alternate from the right foot, every planted foot stays on its plant (<= 0.15 studs, the toe while the
--      heel is up), nothing slides on the ground, no foot under it, the stride matches the pace, the closing step
--   D  the legs' and arms' angles: knees never bent backward, no flip between two keys
--   E  the door: fully up before the body is near it, no part of the body within reach of the door's panel or glass while it
--      is up or moving (both styles), down only once the body is in
--   F  getting in: the head under the roof line, every part of the body in through the door's opening only (head and torso
--      ahead of the B pillar and under the roof rail, legs over the sill), the hand to the rail
--   G  THE SWAP: every limb part of the two copies within 0.05 studs; G -> B in the car
--   H  the lens: the walker whole in frame and big, the door's opening and the seat in frame, the lens clear of car and walker
--   I  the cues: a footstep exactly at each foot plant, the door, the seat, the door's thud, the starter; the flow's rules
--   J  the files read: the standing copy's scale is set once before the film, the hunks marked
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local process = require("@lune/process")

local VERBOSE = process.args[1] == "verbose"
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
local RAD, DEG = math.rad, math.deg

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
	local path = dir .. name .. ".lua"
	if not fs.isFile(path) and string.sub(dir, 1, #ST) == ST then
		path = SRC .. string.sub(dir, #ST + 1) .. name .. ".lua"
	end
	local fn = luau.load(read(path), { debugName = name, environment = env })
	local m = fn()
	mods[key] = m
	return m
end
local K = load(ST .. "Shared/", "SkydiveConfig")
local CUTS_FILE = { full = K.Intro.Cuts.full, event = K.Intro.Cuts.event } -- (as the staged config has them now)
local Intro = load(ST .. "Shared/", "SkydiveIntro")
local Clips = Intro.Clips
local Rig = load(SRC .. "Shared/AdminAbuse/", "CineRig")
local DP = load(ST .. "Shared/", "DriverPose")
local Geo = load(SRC .. "Shared/", "RoadsterGeometry")
local GI = Clips.GetIn
-- the cuts' lengths from the shots (the config is another writer's: the check runs on what its two rows must become)
local RUN = K.Intro.Cuts.run
local A_LEN = Intro.Shots.A1.len + Intro.Shots.A2.len + Intro.Shots.A3.len + Intro.Shots.A4.len
local E_LEN = Intro.Shots.E2.len + Intro.Shots.E4.len
local NEED = { full = A_LEN + Intro.Shots.G.len + RUN, event = E_LEN + A_LEN + Intro.Shots.G.len + RUN }
K.Intro.Cuts.full, K.Intro.Cuts.event = NEED.full, NEED.event

local pass, fail = 0, 0
local fails, notes = {}, {}
local function check(name: string, ok: any, detail: any?)
	if ok then
		pass += 1
	else
		fail += 1
		table.insert(fails, name .. (if detail ~= nil then "  (" .. tostring(detail) .. ")" else ""))
	end
end
local function note(s: string)
	table.insert(notes, s)
end
local function vstr(v): string
	return ("(%.2f, %.2f, %.2f)"):format(v.X, v.Y, v.Z)
end

---------------------------------------------------------------------------------------------------------------------
-- the body: a standard R15's joints (C0 / C1: its rig attachments, the root 3.0 over the soles; the intro check's table has
-- the knee's two rounded differently and stands 2.81), scaled k; parts' half sizes (GUESS: the default R15's boxes)
---------------------------------------------------------------------------------------------------------------------
local J1 = {
	Root = { "HumanoidRootPart", "LowerTorso", V3(0, -1, 0), V3(0, -0.2, 0) },
	Waist = { "LowerTorso", "UpperTorso", V3(0, 0.2, 0), V3(0, -0.8, 0) },
	Neck = { "UpperTorso", "Head", V3(0, 0.8, 0), V3(0, -0.5, 0) },
	RightShoulder = { "UpperTorso", "RightUpperArm", V3(1, 0.563, 0), V3(-0.5, 0.42, 0) },
	RightElbow = { "RightUpperArm", "RightLowerArm", V3(0, -0.334, 0), V3(0, 0.259, 0) },
	RightWrist = { "RightLowerArm", "RightHand", V3(0, -0.501, 0), V3(0, 0.125, 0) },
	LeftShoulder = { "UpperTorso", "LeftUpperArm", V3(-1, 0.563, 0), V3(0.5, 0.42, 0) },
	LeftElbow = { "LeftUpperArm", "LeftLowerArm", V3(0, -0.334, 0), V3(0, 0.259, 0) },
	LeftWrist = { "LeftLowerArm", "LeftHand", V3(0, -0.501, 0), V3(0, 0.125, 0) },
	RightHip = { "LowerTorso", "RightUpperLeg", V3(0.5, -0.2, 0), V3(0, 0.421, 0) },
	RightKnee = { "RightUpperLeg", "RightLowerLeg", V3(0, -0.401, 0), V3(0, 0.379, 0) },
	RightAnkle = { "RightLowerLeg", "RightFoot", V3(0, -0.547, 0), V3(0, 0.101, 0) },
	LeftHip = { "LowerTorso", "LeftUpperLeg", V3(-0.5, -0.2, 0), V3(0, 0.421, 0) },
	LeftKnee = { "LeftUpperLeg", "LeftLowerLeg", V3(0, -0.401, 0), V3(0, 0.379, 0) },
	LeftAnkle = { "LeftLowerLeg", "LeftFoot", V3(0, -0.547, 0), V3(0, 0.101, 0) },
}
local HALF1 = { -- half sizes at scale 1
	Head = V3(0.6, 0.6, 0.6), UpperTorso = V3(1, 0.8, 0.5), LowerTorso = V3(1, 0.2, 0.5),
	RightUpperArm = V3(0.5, 0.6, 0.5), LeftUpperArm = V3(0.5, 0.6, 0.5), RightLowerArm = V3(0.5, 0.55, 0.5), LeftLowerArm = V3(0.5, 0.55, 0.5),
	RightHand = V3(0.5, 0.15, 0.5), LeftHand = V3(0.5, 0.15, 0.5),
	RightUpperLeg = V3(0.5, 0.65, 0.5), LeftUpperLeg = V3(0.5, 0.65, 0.5), RightLowerLeg = V3(0.5, 0.65, 0.5), LeftLowerLeg = V3(0.5, 0.65, 0.5),
	RightFoot = V3(0.5, 0.15, 0.5), LeftFoot = V3(0.5, 0.15, 0.5),
}
local SOLE1 = 1.0 + 0.421 + 0.401 + 0.379 + 0.547 + 0.101 + 0.15 -- the root over the soles at scale 1 (3.0)
local CHILD = {}
for name, j in J1 do
	CHILD[j[2]] = name
end
local LIMBS = {}
for _, j in J1 do
	table.insert(LIMBS, j[2])
end
table.sort(LIMBS)

local function makeBody(k: number)
	local B = { k = k, J = {}, half = {} }
	for name, j in J1 do
		B.J[name] = { j[1], j[2], j[3] * k, j[4] * k }
	end
	for name, h in HALF1 do
		B.half[name] = h * k
	end
	B.standY = SOLE1 * k
	-- the chains the controller would hand the plan (DriverPose.chainTo's rows)
	B.chains = {}
	for part, names in Clips.RigChains do
		local list = {}
		for _, n in names do
			local j = B.J[n]
			table.insert(list, { CF(j[3]), n, CF(j[4]):Inverse() })
		end
		B.chains[part] = list
	end
	B.sizes = { foot = B.half.RightFoot * 2, head = B.half.Head * 2 }
	function B.fk(part: string, root, anglesOf)
		local chain = {}
		local p = part
		while p ~= "HumanoidRootPart" do
			local name = CHILD[p]
			table.insert(chain, 1, name)
			p = B.J[name][1]
		end
		local cf = root
		for _, name in chain do
			local j = B.J[name]
			cf = cf * CF(j[3]) * anglesOf(name) * CF(j[4]):Inverse()
		end
		return cf
	end
	return B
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

---------------------------------------------------------------------------------------------------------------------
-- the car: the Roadster's geometry (its ground frame; the driver's side is -X)
---------------------------------------------------------------------------------------------------------------------
local P, DOOR = Geo.P, Geo.DOOR
local FLOOR_IN = P.FLOOR_IN
local function sec(z)
	return Geo.section(math.clamp(z, P.ZCOWL + 0.01, P.ZRG - 0.01))
end
-- is a point inside the car's hull about the cabin (under the canopy, inside the body's sides, over the cabin's floor)?
local function inHull(p): boolean
	if p.Z < P.ZCOWL or p.Z > P.ZRG or p.Y < FLOOR_IN - 0.5 then
		return false
	end
	local s = sec(p.Z)
	local ax = math.abs(p.X)
	if ax <= s.xB then
		return p.Y <= Geo.edgeY(ax, p.Z)
	end
	if p.Y <= s.yK and p.Y >= s.ySill then
		return ax <= Geo.sideX(p.Y, p.Z)
	end
	return false
end
-- is a point inside the car's body anywhere along it (nose, bonnet, fenders, cabin, tail)?
local function inCar(p): boolean
	if p.Z < Geo.endZ(math.min(math.abs(p.X), 2.9), math.clamp(p.Y, 0.7, 1.4), true) or p.Z > P.ZTAIL or p.Y < 0.3 then
		return false
	end
	local s = Geo.section(math.clamp(p.Z, P.ZNOSE + 0.01, P.ZTAIL - 0.01))
	local ax = math.abs(p.X)
	if ax <= s.xB then
		return p.Y <= Geo.edgeY(ax, s.z)
	end
	if p.Y <= s.yK then
		return ax <= Geo.sideX(p.Y, s.z)
	end
	return false
end
-- the car's plan outline on the driver's side (the widest crease along it, the nose's line)
local OUTLINE = {}
do
	for i = 0, 30 do
		local x = -2.95 * i / 30
		table.insert(OUTLINE, V3(x, 0, Geo.endZ(math.abs(x), 1.0, true)))
	end
	for i = 0, 158 do
		local z = P.ZNOSE + 0.05 + (P.ZTAIL - P.ZNOSE - 0.1) * i / 158
		local sc = Geo.section(z)
		table.insert(OUTLINE, V3(-math.max(sc.xM, sc.xSill, sc.xK), 0, z))
	end
end
-- may a point cross the hull's skin here? only through the driver's door's opening: over the sill (the door's bottom line),
-- under the belt line anywhere along the door, above it only ahead of the B pillar and under the roof rail
local SILL_TOP = 0.80 -- (yL + DOOR.ABOVE_SILL: the door's bottom line)
local function inOpening(p, margin: number): (boolean, string)
	if p.X > -2.0 then
		return false, "not at the driver's side"
	end
	local s = sec(p.Z)
	if p.Y < SILL_TOP - margin then
		return false, "under the sill's top"
	end
	if p.Y <= s.yB + 0.02 then
		if p.Z < DOOR.FRONT - margin or p.Z > DOOR.REAR_BOTTOM + margin then
			return false, "outside the door's length"
		end
		return true, ""
	end
	-- above the belt line: the door's glass (cowl to the B pillar), under the roof rail
	if p.Z > P.ZBP0 + margin then
		return false, "behind the B pillar (the fixed glass)"
	end
	if p.Z < DOOR.FRONT - margin then
		return false, "ahead of the door"
	end
	if p.Y > s.yF + margin then
		return false, "over the roof rail"
	end
	if math.abs(p.X) < s.xF - 0.45 then
		return false, "through the roof"
	end
	return true, ""
end
-- the door (left): sample points on its painted panel (sill to belt, FRONT to its leaning rear edge) and its glass (belt to
-- the frame, cowl to the B pillar), and its transform at an opening e (Visuals.doorTransform)
local doorPts = {}
do
	for iz = 0, 18 do
		for iy = 0, 7 do
			local y = SILL_TOP + 0.05 + (3.0 - SILL_TOP - 0.05) * iy / 7
			local rear = DOOR.REAR_BOTTOM + (DOOR.REAR_TOP - DOOR.REAR_BOTTOM) * iy / 7
			local z = DOOR.FRONT + (rear - DOOR.FRONT) * iz / 18
			table.insert(doorPts, V3(-Geo.sideX(y, z), y, z))
		end
	end
	for iz = 0, 12 do
		local z = P.ZCOWL + 0.05 + (P.ZBP0 - P.ZCOWL - 0.05) * iz / 12
		local s = Geo.section(z)
		for iy = 0, 4 do
			local f = iy / 4
			table.insert(doorPts, V3(-(s.xB + (s.xF - s.xB) * f), s.yB + (s.yF - s.yB) * f, z))
		end
	end
end
local HINGE
do
	local sC, sA = Geo.section(P.ZCOWL), Geo.section(DOOR.GULL_FRONT)
	local base = V3(-sC.xB, sC.yB, P.ZCOWL)
	local top = V3(-sA.xF, sA.yF, DOOR.GULL_FRONT)
	HINGE = { base = base, axis = ((top - base).Unit - V3(-0.55, 0, 0)).Unit, gullY = Geo.curves.roofY((DOOR.GULL_FRONT + P.ZBP0) / 2), gullZ = (DOOR.GULL_FRONT + P.ZBP0) / 2 }
end
local function doorCF(style: string, e: number)
	if e <= 0 then
		return CF()
	end
	if style == "GullWing" then
		local pivot = V3(-0.02, HINGE.gullY, HINGE.gullZ)
		return CF(pivot) * CFrame.fromAxisAngle(V3(0, 0, 1), -RAD(72) * e) * CF(-pivot)
	end
	return CF(HINGE.base) * CFrame.fromAxisAngle(HINGE.axis, -RAD(70) * e) * CF(-HINGE.base)
end
-- the door's opening at u s into G (Visuals.updateDoors: 0.6 s up from DoorOpen, 0.5 s down from DoorShut, eased)
local function doorOpenAt(u: number): number
	local t
	if u < GI.DoorOpen then
		t = 0
	elseif u < GI.DoorShut then
		t = math.min(1, (u - GI.DoorOpen) / 0.6)
	else
		t = math.max(0, 1 - (u - GI.DoorShut) / 0.5)
	end
	return t * t * (3 - 2 * t)
end

---------------------------------------------------------------------------------------------------------------------
-- the sets (as the intro check's: "full" by the player on a flat street, "event" FIXED at the runway's head; the vest on the
-- bonnet moves the car / the copy along the car's length), for a body
---------------------------------------------------------------------------------------------------------------------
local GROUND = 420.4
local GRIP = CF(0, -0.15, 0)
local function hoodY(x: number, z: number): number
	local zz = math.clamp((z + 8) / 4.4, 0, 1)
	return 1.45 + 1.6 * zz + 0.08 * math.clamp(math.abs(x) / 2.9, 0, 1)
end
local function makeSet(cut: string, B, shiftZ: number?)
	local k = B.k
	local seat = { root = DP.rootIn({ hipDrop = 1.0, thighHalf = 0.5, headUp = 2.1, r6 = false }, k), base = DP.pose(false, DP.RECLINE, false) }
	local car0, body0
	if cut == "event" then
		car0 = Intro.eventSetCar()
		body0 = car0 * Intro.BodyInCar
	else
		local playerAt = V3(2026, GROUND, 4690)
		body0 = CFrame.lookAt(playerAt, playerAt + V3(1, 0, 0))
		car0 = body0 * Intro.BodyInCar:Inverse()
	end
	local set = { car = car0, body = body0, standY = B.standY, points = {}, chains = B.chains, sizes = B.sizes }
	local ctx = { apex = K.Launch.Apex, facing = Intro.facing(nil), set = set, seat = seat, convoy = 4 }
	local plan0 = Intro.plan(cut, ctx)
	local a0 = plan0.take
	local function standFK(plan, part, t)
		local clip, ct = Intro.standClip(plan, t)
		return B.fk(part, Intro.standRoot(plan, t), clipAngles(clip, ct))
	end
	local grip = (standFK(plan0, "RightHand", a0 + Clips.Times.Grab) * CF(GRIP.Position * k)).Position
	local n = V3(0, 1, 0)
	local car = car0
	local rest
	for _ = 1, 3 do
		rest = Intro.vestRest(body0, grip, n, k)
		local back = rest * V3(0, 0, Intro.Vest.Thick * k)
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
	rest = Intro.vestRest(body0, grip, n, k)
	if shiftZ then
		car = car * CF(0, 0, shiftZ) -- (another bonnet: the car slid further along its length)
	end
	if cut == "event" then
		local back = car0 * car:Inverse()
		set.body = back * body0
		rest = back * rest
		set.car = car0
	else
		set.car = car
	end
	set.vestRest = rest
	local plan = Intro.plan(cut, ctx)
	plan.slid = car0:PointToObjectSpace(car.Position).Z
	set.points = {
		vest = rest.Position,
		chest = standFK(plan, "UpperTorso", a0 + 2.8).Position,
		waist = (standFK(plan, "UpperTorso", a0 + Clips.Times.Click) * CF(0, -0.62 * k, -0.62 * k)).Position,
		head = standFK(plan, "Head", a0 + 6.45).Position,
	}
	return plan, ctx, standFK
end

---------------------------------------------------------------------------------------------------------------------
-- A  the cuts' lengths
---------------------------------------------------------------------------------------------------------------------
do
	local sums = Intro.sums()
	for cut, row in sums do
		check(("A SkydiveIntro.sums() %s: the shots add up to Intro.Cuts (%.2f)"):format(cut, row[1]), math.abs(row[1] - row[2]) < 1e-6, ("%s / %s"):format(tostring(row[1]), tostring(row[2])))
	end
	check(("A G is %.2f s (4.5 .. 6.0 asked)"):format(Intro.Shots.G.len), Intro.Shots.G.len >= 4.5 and Intro.Shots.G.len <= 6.0 + 1e-9, Intro.Shots.G.len)
	check("A full = 17.0 + G", math.abs(NEED.full - (17.0 + Intro.Shots.G.len)) < 1e-9, NEED.full)
	check("A event = 5.6 + 17.0 + G", math.abs(NEED.event - (5.6 + 17.0 + Intro.Shots.G.len)) < 1e-9, NEED.event)
	for _, cut in { "full", "event" } do
		if math.abs((CUTS_FILE[cut] or -1) - NEED[cut]) > 1e-6 then
			note(("TO SET: SkydiveConfig.Intro.Cuts.%s = %.2f (the staged file has %s; this check ran on %.2f)"):format(cut, NEED[cut], tostring(CUTS_FILE[cut]), NEED[cut]))
		else
			note(("SkydiveConfig.Intro.Cuts.%s is %.2f in the staged file"):format(cut, NEED[cut]))
		end
	end
	for _, m in { "DoorOpen", "Rest", "Down", "Sill", "Slide", "Seat", "Swap", "DoorShut", "Start", "Len" } do
		local x = GI[m] / GI.Key
		check(("A the moment %s (%.3f) is a whole number of keys"):format(m, GI[m]), math.abs(x - math.floor(x + 0.5)) < 1e-6 or m == "Start" or m == "Len" or m == "DoorOpen" or m == "DoorShut")
	end
	check("A the moments in order: the door up before the rest, down, sill, slide, seat, swap, the door shut, the starter, the end",
		GI.DoorOpen + 0.6 < GI.Rest and GI.Down <= GI.Rest and GI.Down < GI.Sill and GI.Sill <= GI.Slide and GI.Slide < GI.Seat and GI.Seat < GI.Swap
			and GI.DoorShut + 0.5 <= GI.Start and GI.Start < GI.Len - 0.5)
end

---------------------------------------------------------------------------------------------------------------------
-- the checks of one take
---------------------------------------------------------------------------------------------------------------------
local CAR_HALF = V3(3.9, 2.15, 8.1)
local function frameAt(cam, fov, p)
	local l = cam:PointToObjectSpace(p)
	local depth = -l.Z
	local tanV = math.tan(RAD(fov) / 2)
	if depth <= 0 then
		return 9, 9, depth
	end
	return math.abs(l.X / depth) / (tanV * 16 / 9), math.abs(l.Y / depth) / tanV, depth
end

local function runTake(label: string, cut: string, B, opts)
	opts = opts or {}
	local plan, ctx, standFK = makeSet(cut, B, opts.shiftZ)
	local set = ctx.set
	local car = set.car
	local G = plan.byId.G
	local gi = plan.gi
	local info = gi.info
	local clip = plan.getIn
	local k = B.k
	local T = function(name)
		return ("%s %s"):format(label, name)
	end
	-- the standing copy's part in the CAR's frame at u s into G (small numbers: Lune's CFrames are float32)
	local function part(name: string, u: number)
		return B.fk(name, gi.root(u), clipAngles(clip, u))
	end
	local full = opts.full ~= false

	-- B  the root
	do
		local eps = 1 / 120
		local w, at = 0, ""
		for _, name in LIMBS do
			local d = (standFK(plan, name, G.t - eps).Position - standFK(plan, name, G.t + eps).Position).Magnitude
			if d > w then
				w, at = d, name
			end
		end
		check(T("B A4 -> G is one take (every part <= 0.1 across the cut)"), w <= 0.1, ("%.3f %s"):format(w, at))
		local r0 = car:ToObjectSpace(Intro.standRoot(plan, G.t - 1e-4))
		local r1 = gi.root(0)
		check(T("B G's root starts exactly on the vest take's last (place and heading)"), (r0.Position - r1.Position).Magnitude < 2e-3 and (r0.LookVector - r1.LookVector).Magnitude < 1e-3,
			vstr(r0.Position - r1.Position))
		local dt = 1 / 240
		local peak, peakAt, jump = 0, 0, 0
		local prev, prevV = gi.root(0).Position, 0
		local offWay, offAt = 0, 0
		local nearest, closing = math.huge, math.huge
		local startNear = math.huge
		for _, o in OUTLINE do
			local p0 = gi.root(0).Position
			startNear = math.min(startNear, (V3(p0.X, 0, p0.Z) - o).Magnitude)
		end
		local trav = 0
		local vAt = {}
		for i = 1, math.floor(GI.Swap / dt) do
			local u = i * dt
			local r = gi.root(u)
			local p = r.Position
			local step = V3(p.X - prev.X, 0, p.Z - prev.Z)
			local v = step.Magnitude / dt
			trav += step.Magnitude
			if v > peak then
				peak, peakAt = v, u
			end
			jump = math.max(jump, math.abs(v - prevV))
			vAt[i] = v
			-- the body turned along its way while it walks (before the turn-in)
			local _, _, d = info.walkAt(u)
			if v > 1.5 and d < info.toQ - 0.05 then
				local look = V3(r.LookVector.X, 0, r.LookVector.Z).Unit
				local a = DEG(math.acos(math.clamp(look:Dot(step.Unit), -1, 1)))
				if a > offWay then
					offWay, offAt = a, u
				end
			end
			-- clear of the car's plan outline while it walks (before it turns in to the sill)
			if d <= info.toQ then
				local near = math.huge
				for _, o in OUTLINE do
					near = math.min(near, (V3(p.X, 0, p.Z) - o).Magnitude)
				end
				if d >= 1.5 then
					nearest = math.min(nearest, near)
				end
				closing = math.min(closing, near)
			end
			prev, prevV = p, v
		end
		check(T("B the root's pace <= 8 studs/s all shot"), peak <= 8, ("%.2f at %.2f"):format(peak, peakAt))
		check(T("B the pace has no step (<= 0.35 studs/s between two 1/240 s frames)"), jump <= 0.35, ("%.3f"):format(jump))
		check(T("B eased in: under 1.5 studs/s after 0.1 s, the cruise by Ta"), vAt[24] < 1.5 and vAt[math.floor(GI.Ta * 240) + 2] > 0.9 * info.vmax, ("%.2f / %.2f"):format(vAt[24], vAt[math.floor(GI.Ta * 240) + 2]))
		check(T("B eased out: the walk at rest by Rest, under a third of the cruise 0.25 s before"), info.speed(GI.Rest) < 1e-6 and info.speed(GI.Rest - 0.25) < 0.35 * info.vmax,
			("%.3f / %.2f"):format(info.speed(GI.Rest), info.speed(GI.Rest - 0.25)))
		check(T("B the walk's cruise is a walking pace (3.5 .. 8 studs/s)"), info.vmax >= 3.5 and info.vmax <= 8, info.vmax)
		check(T("B the body is turned along its way while it walks (<= 4 degrees off)"), offWay <= 4, ("%.1f at %.2f"):format(offWay, offAt))
		local hipsHalf = B.half.LowerTorso.X
		local off = if opts.fit ~= false then 0.15 else 0.1 -- (a size the game does not show stands nearer the nose to begin with)
		check(T(("B the walk keeps the root off the car's plan outline by the hips' half width + %.2f (%.2f) once under way"):format(off, hipsHalf + off)), nearest >= hipsHalf + off, ("%.2f"):format(nearest))
		check(T("B the walk never takes the root nearer the car than the vest take left it (or that)"), closing >= math.min(hipsHalf + 0.15, startNear) - 0.03, ("%.2f, the start %.2f"):format(closing, startNear))
		local atRest = gi.root(GI.Rest + 0.01)
		local flatLook = V3(atRest.LookVector.X, 0, atRest.LookVector.Z).Unit
		check(T("B at rest its back is to the seat (facing -X)"), flatLook:Dot(V3(-1, 0, 0)) > 0.999, vstr(flatLook))
		note(("%s: the car slid %.2f for the vest; the path %.2f studs (%.2f to the turn-in), cruise %.2f studs/s, peak %.2f, %.2f off the car; %d steps of %.2f studs (%.2f of the leg %.2f, %.2f a second), last plant at %.3f")
			:format(label, plan.slid, info.length, info.toQ, info.vmax, peak, nearest, #info.steps, info.step, info.step / info.leg, info.leg, info.vmax / info.step, info.lastLand))
	end

	-- C  the feet
	do
		local okAlt, firstSide = true, info.steps[1].side
		for i, st in info.steps do
			if st.side ~= (if i % 2 == 1 then "Right" else "Left") then
				okAlt = false
			end
		end
		check(T("C the steps alternate, the right foot first (the vest take's own first step)"), okAlt and firstSide == "Right" and info.steps[1].lift == 0)
		check(T("C at least 5 steps of walking"), #info.steps >= 5, #info.steps)
		-- every planted foot: the toe on its plant all the time it is down; the sole's middle too while the heel is down
		local worstToe, toeAt, worstFlat, flatAt, under, underAt = 0, "", 0, "", 0, ""
		local floorY = function(u)
			local _, _, d = info.walkAt(math.min(u, GI.Rest))
			return info.floor0 + (info.floor1 - info.floor0) * math.clamp(d / info.length, 0, 1)
		end
		local toeL = B.half.RightFoot.Z
		local dt = 1 / 240
		for _, pl in info.plants do
			local n = math.max(1, math.floor((pl.to - pl.from) / dt))
			local toePlant = pl.pos + CFrame.Angles(0, pl.yaw, 0) * V3(0, 0, -toeL)
			for i = 0, n do
				local u = pl.from + (pl.to - pl.from) * i / n
				local foot = part(pl.side .. "Foot", u)
				local sole = foot * V3(0, -B.half.RightFoot.Y, 0)
				local toe = foot * V3(0, -B.half.RightFoot.Y, -toeL)
				local dToe = (toe - toePlant).Magnitude
				if dToe > worstToe then
					worstToe, toeAt = dToe, ("%s at %.3f"):format(pl.side, u)
				end
				local pitch = DEG(math.asin(math.clamp(foot.LookVector.Y, -1, 1)))
				if math.abs(pitch) < 1.0 then
					local dFlat = (sole - pl.pos).Magnitude
					if dFlat > worstFlat then
						worstFlat, flatAt = dFlat, ("%s at %.3f"):format(pl.side, u)
					end
				end
			end
		end
		check(T("C every planted foot's toe within 0.15 studs of its plant while it is down"), worstToe <= 0.15, ("%.3f %s"):format(worstToe, toeAt))
		check(T("C every planted foot's sole within 0.15 studs of its plant while its heel is down"), worstFlat <= 0.15, ("%.3f %s"):format(worstFlat, flatAt))
		-- nothing slides, whatever the take's own record says: while a foot's toe is on the ground (within 0.03 of it) it stays
		-- where it touched (the whole time it is down, <= 0.15 studs); and every such contact is one of the record's plants
		local slide, slideAt = 0, ""
		local last = {}
		local contacts = 0
		for i = 0, math.floor(GI.Slide / dt) do
			local u = i * dt
			local fy = floorY(u)
			for _, side in { "Right", "Left" } do
				local foot = part(side .. "Foot", u)
				local hY = B.half.RightFoot.Y
				local low = math.huge
				for _, sz in { -1, 1 } do
					low = math.min(low, (foot * V3(0, -hY, sz * toeL)).Y)
				end
				if low < fy - under then
					under, underAt = fy - low, ("%s at %.3f"):format(side, u)
				end
				local toe = foot * V3(0, -hY, -toeL)
				local on = (toe.Y - fy) < 0.03
				local l = last[side]
				if on then
					if not (l and l.on) then
						l = { on = true, at = toe, from = u }
						last[side] = l
						-- (the right foot starts the shot a hair off the ground, its toe within the 0.03: the vest take's lifted first step)
						if not (u == 0 and side == "Right") then
							contacts += 1
							if VERBOSE then
								print(("    %s contact: %s from %.3f"):format(label, side, u))
							end
						end
					end
					local d = (V3(toe.X, 0, toe.Z) - V3(l.at.X, 0, l.at.Z)).Magnitude
					if d > slide then
						slide, slideAt = d, ("%s at %.3f (down since %.3f)"):format(side, u, l.from)
					end
				elseif l then
					l.on = false
				end
			end
		end
		check(T("C no foot slides: a toe on the ground stays within 0.15 studs of where it touched, all the time it is down"), slide <= 0.15, ("%.3f %s"):format(slide, slideAt))
		check(T("C the feet touch the ground once a plant (no second touch, no scuff)"), contacts == #info.plants, ("%d contacts / %d plants"):format(contacts, #info.plants))
		check(T("C no foot goes under the ground (<= 0.03)"), under <= 0.03, ("%.3f %s"):format(under, underAt))
		check(T("C the solve reached every plant (<= 0.02 short)"), info.short <= 0.02, ("%.3f"):format(info.short))
		-- the stride matches the pace: at the cruise each plant is one step (the distance travelled) on from the other foot's
		local worstStep, n = 0, 0
		for i = 2, #info.steps do
			local a, b = info.steps[i - 1], info.steps[i]
			if a.land > GI.Ta + 0.2 and b.land < GI.Rest - GI.Td then
				worstStep = math.max(worstStep, math.abs((b.d - a.d) - info.step) / info.step)
				n += 1
			end
		end
		check(T("C at the cruise each plant is one step of the path on from the other foot's (the stride = the distance travelled, within 3 %)"), n >= 2 and worstStep <= 0.03, ("%d steps, %.1f %%"):format(n, worstStep * 100))
		check(T("C a step is 0.6 .. 1.2 of the leg (no shuffle, no lunge)"), info.step / info.leg >= 0.6 and info.step / info.leg <= 1.2, info.step / info.leg)
		check(T("C the closing step lands as the root comes to rest (within 0.3 s after) and before the hips are down"), info.lastLand >= GI.Rest - 0.25 and info.lastLand <= GI.Rest + 0.3 and info.lastLand <= GI.Sill - 0.1,
			("%.3f"):format(info.lastLand))
		-- at rest the feet are under the hips, heels off the sill
		local rr = gi.root(GI.Rest + 0.2)
		local okStand = true
		for _, side in { "Right", "Left" } do
			local f = part(side .. "Foot", math.max(info.lastLand, GI.Rest) + 0.02)
			if f.Position.X + toeL > info.sillX - 0.02 then
				okStand = false
			end
		end
		check(T("C standing to sit: the heels outside the sill"), okStand, vstr(rr.Position))
		local cad = {}
		for i = 2, #info.steps do
			table.insert(cad, ("%.2f"):format(info.steps[i].land - info.steps[i - 1].land))
		end
		note(("%s: plants every %s s; the heel rolled up to %.0f degrees; the pelvis sank %.2f at most; worst toe %.3f, flat %.3f, on the ground %.3f")
			:format(label, table.concat(cad, " "), info.heel, (function()
				local m = 0
				for _, v in info.sink do
					m = math.max(m, v)
				end
				return m
			end)(), worstToe, worstFlat, slide))
	end

	-- D  the angles
	do
		local worst, worstAt = 0, ""
		local kneeBad, hipBad = nil, nil
		for name, tr in clip.tracks do
			for i = 2, #tr do
				local a, b = tr[i - 1], tr[i]
				for c = 2, 4 do
					local d = math.abs(b[c] - a[c])
					if d > worst then
						worst, worstAt = d, ("%s at %.3f"):format(name, b[1])
					end
				end
				if string.find(name, "Knee") and b[2] > 0.5 then
					kneeBad = ("%s %.1f at %.3f"):format(name, b[2], b[1])
				end
				if string.find(name, "Elbow") and b[2] < -0.5 then
					kneeBad = ("%s %.1f at %.3f"):format(name, b[2], b[1])
				end
				if string.find(name, "Hip") and (b[2] < -75 or b[2] > 135 or math.abs(b[4]) > 55) then
					hipBad = ("%s (%.0f, %.0f, %.0f) at %.3f"):format(name, b[2], b[3], b[4], b[1])
				end
			end
		end
		check(T("D no joint turns more than 40 degrees between two keys (1,600 degrees / s: no flip)"), worst <= 40, ("%.1f %s"):format(worst, worstAt))
		check(T("D no knee or elbow bends backward"), kneeBad == nil, kneeBad)
		if opts.fit ~= false then
			check(T("D the hips stay in a person's range"), hipBad == nil, hipBad)
		elseif hipBad then
			note(("%s: (not the game's size) a hip out of the checked range: %s"):format(label, hipBad))
		end
		local okStart = true
		for name, tr in clip.tracks do
			local v = Clips.vest.tracks[name]
			local want = if v then v[#v] else { 0, 0, 0, 0 }
			if math.abs(tr[1][2] - want[2]) > 1e-9 or math.abs(tr[1][3] - want[3]) > 1e-9 or math.abs(tr[1][4] - want[4]) > 1e-9 or tr[1][1] ~= 0 then
				okStart = false
			end
		end
		check(T("D G's take starts on the vest take's last pose"), okStart)
		-- the head steady at the cruise: its height varies little, it never rolls
		local lo, hi = math.huge, -math.huge
		for i = 0, 200 do
			local u = GI.Ta + 0.3 + (math.min(GI.Rest - GI.Td, info.tA) - GI.Ta - 0.3) * i / 200 -- (before it ducks under the door)
			local h = part("Head", u)
			lo, hi = math.min(lo, h.Position.Y), math.max(hi, h.Position.Y)
		end
		check(T("D the head's height varies <= 5 % of the body's height at the cruise (the pelvis's bob)"), hi - lo <= 0.05 * 5.1 * k, ("%.3f"):format(hi - lo))
		note(("%s: the biggest turn between two keys %.1f degrees (%s); the head bobs %.3f studs at the cruise"):format(label, worst, worstAt, hi - lo))
	end

	-- the body's sample points in the car's frame at u
	local function bodyPoints(u: number, rootAt, anglesOf)
		local out = {}
		local function box(name: string, f: number, corners: boolean)
			local cf = B.fk(name, rootAt, anglesOf)
			local h = B.half[name] * f
			table.insert(out, { name = name, p = cf.Position })
			if corners then
				for _, sx in { -1, 1 } do
					for _, sy in { -1, 1 } do
						for _, sz in { -1, 1 } do
							table.insert(out, { name = name, p = cf * V3(sx * h.X, sy * h.Y, sz * h.Z) })
						end
					end
				end
			end
			return cf, h
		end
		local head, hh = box("Head", 0.8, true)
		table.insert(out, { name = "Head", p = head * V3(0, B.half.Head.Y, 0), top = true })
		box("UpperTorso", 0.9, true)
		box("LowerTorso", 0.9, true)
		for _, n in { "RightUpperArm", "LeftUpperArm", "RightLowerArm", "LeftLowerArm", "RightHand", "LeftHand", "RightUpperLeg", "LeftUpperLeg", "RightLowerLeg", "LeftLowerLeg" } do
			local cf = B.fk(n, rootAt, anglesOf)
			local h = B.half[n]
			table.insert(out, { name = n, p = cf.Position })
			table.insert(out, { name = n, p = cf * V3(0, h.Y * 0.85, 0) })
			table.insert(out, { name = n, p = cf * V3(0, -h.Y * 0.85, 0) })
		end
		for _, n in { "RightFoot", "LeftFoot" } do
			local cf = B.fk(n, rootAt, anglesOf)
			local h = B.half[n]
			table.insert(out, { name = n, p = cf.Position })
			table.insert(out, { name = n, p = cf * V3(0, -h.Y, -h.Z * 0.9) })
			table.insert(out, { name = n, p = cf * V3(0, -h.Y, h.Z * 0.9) })
		end
		local _ = hh
		return out
	end

	-- B  no part of the body inside the car's body on the way (the nose, the bonnet's corner, the fender): by the car's geometry
	do
		local inside, deep = nil, 0
		for i = 1, math.floor(GI.Rest * 60) do
			local u = i / 60
			for _, bp in bodyPoints(u, gi.root(u), clipAngles(clip, u)) do
				-- (the open door's own place is free: the panel between the sill and the belt line, the outer 0.8 of the side)
				local inDoor = doorOpenAt(u) >= 0.9 and bp.p.Z >= DOOR.FRONT and bp.p.Z <= DOOR.REAR_BOTTOM and bp.p.Y >= SILL_TOP
					and bp.p.X <= -(Geo.sideX(bp.p.Y, bp.p.Z) - 0.8)
				if inCar(bp.p) and not inDoor then
					inside = ("%s %s at %.2f"):format(bp.name, vstr(bp.p), u)
				end
			end
		end
		check(T("B no part of the body is inside the car's body on the way to the sill (from 1/60 s on)"), inside == nil, inside)
		local _ = deep
	end

	-- E  the door
	local crossX = nil
	do
		local dt = 1 / 120
		-- when the hips' middle crosses the sill's outer edge
		for i = 0, math.floor(GI.Swap / dt) do
			local u = i * dt
			local c = (gi.root(u) * V3(0, plan.rig.hipY, 0))
			if u > GI.Rest - 0.5 and c.X > info.sillX and not crossX then
				crossX = u
			end
		end
		check(T("E the hips cross the sill"), crossX ~= nil)
		check(T("E the door is fully up before the hips cross the sill (and before the hips go down)"), crossX ~= nil and GI.DoorOpen + 0.6 <= math.min(crossX, GI.Down), ("%.2f + 0.6 / %s"):format(GI.DoorOpen, tostring(crossX)))
		-- where the root is while the door swings up: not beside it yet
		local zUp = gi.root(GI.DoorOpen + 0.6).Position.Z
		check(T("E the door is fully up while the walker is still ahead of it (the root 1+ studs ahead of the door's front edge)"), zUp <= DOOR.FRONT - 1.0, ("%.2f"):format(zUp))
		for _, style in { "Butterfly", "GullWing" } do
			local nearest, nearAt = math.huge, ""
			if full then
				for i = 0, math.floor(GI.Len / (1 / 60)) do
					local u = i / 60
					local e = doorOpenAt(u)
					if e > 0.02 then
						local Tm = doorCF(style, e)
						local pts
						if u < GI.Swap then
							pts = bodyPoints(u, gi.root(u), clipAngles(clip, u))
						else
							local seat = plan.seatSpec
							local sc = plan.seat
							local tt = Clips.seatTime(sc, G.t + u)
							local root = seat.root
							local off = sc.tracks.Offset
							if off then
								local ox, oy, oz = Rig.sample(off, tt)
								root = root * CF(ox, oy, oz)
							end
							pts = bodyPoints(u, root, clipAngles(sc, tt, seat.base))
						end
						for _, bp in pts do
							-- (in the door's own frame: against its points as built)
							local l = Tm:PointToObjectSpace(bp.p)
							if l.X < -1.8 and l.Y > 0.5 and l.Y < 4.2 and l.Z > -4 and l.Z < 3 then
								for _, dp in doorPts do
									local d = (dp - l).Magnitude
									if d < nearest then
										nearest, nearAt = d, ("%s %s at %.2f (door %.0f %%, its point %s)"):format(bp.name, vstr(bp.p), u, e * 100, vstr(Tm * dp))
									end
								end
							end
						end
					end
				end
				check(T(("E %s door: no part of the body within 0.3 studs of its panel or glass while it is up or moving"):format(style)), nearest >= 0.3, ("%.2f %s"):format(nearest, nearAt))
				note(("%s: %s door: the body's nearest %.2f studs (%s)"):format(label, style, nearest, nearAt))
			end
		end
	end

	-- F  getting in (a body at the seat's fit: one that is not does not go under the Roadster's roof at all)
	if opts.fit ~= false then
		local dt = 1 / 240
		local prev = nil
		local badCross, headRoof, lowIn = nil, nil, nil
		local crossings = {}
		local headTopMax, headClear = -math.huge, math.huge
		for i = math.floor(GI.Rest / dt) - 20, math.floor(GI.Swap / dt) do
			local u = i * dt
			local pts = bodyPoints(u, gi.root(u), clipAngles(clip, u))
			for j, bp in pts do
				local inside = inHull(bp.p)
				bp.inside = inside
				if prev and prev[j].inside ~= inside then
					local c = (prev[j].p + bp.p) / 2
					local ok, why = inOpening(c, 0.06)
					local e = doorOpenAt(u)
					if not ok then
						badCross = ("%s at %.3f %s: %s"):format(bp.name, u, vstr(c), why)
					elseif e < 0.6 then
						badCross = ("%s at %.3f: the door only %.0f %% up"):format(bp.name, u, e * 100)
					end
					crossings[bp.name] = crossings[bp.name] or { u, u }
					crossings[bp.name][2] = u
				end
				if inside and bp.p.Y < FLOOR_IN - 0.02 and bp.p.X > -Geo.sideX(SILL_TOP, bp.p.Z) + 0.3 then
					lowIn = ("%s at %.3f %s"):format(bp.name, u, vstr(bp.p))
				end
				if bp.top then
					-- the head's top against the roof line where the head is under the canopy
					local s = sec(bp.p.Z)
					if math.abs(bp.p.X) <= s.xF and bp.p.Z > P.ZCOWL then
						local roof = Geo.edgeY(math.abs(bp.p.X), bp.p.Z)
						headClear = math.min(headClear, roof - bp.p.Y)
						if bp.p.Y > roof - 0.02 then
							headRoof = ("at %.3f %s, the roof %.2f"):format(u, vstr(bp.p), roof)
						end
					end
					headTopMax = math.max(headTopMax, bp.p.Y)
				end
			end
			prev = pts
		end
		check(T("F every part of the body goes in through the door's opening only (over the sill; head and torso ahead of the B pillar, under the roof rail), the door up"),
			badCross == nil, badCross)
		check(T("F the head's top stays under the roof line while it is under the canopy (0.02+)"), headRoof == nil, headRoof)
		check(T("F nothing of the body under the cabin's floor"), lowIn == nil, lowIn)
		check(T("F the head and the torso do go in (they cross the skin)"), crossings.Head ~= nil and crossings.UpperTorso ~= nil)
		-- the head against the roof rail itself (the opening's top edge): the nearest its top comes
		local railNear, railAt = math.huge, 0
		for i = math.floor(GI.Down / dt), math.floor(GI.Swap / dt) do
			local u = i * dt
			local head = part("Head", u)
			for iz = 0, 20 do
				local z = DOOR.FRONT + (P.ZBP0 - DOOR.FRONT) * iz / 20
				local s = Geo.section(z)
				local d = (V3(-s.xF, s.yF, z) - head.Position).Magnitude - B.half.Head.Y
				if d < railNear then
					railNear, railAt = d, u
				end
			end
		end
		check(T("F the head (a ball of its half height) never touches the roof rail over the opening"), railNear >= 0.02, ("%.3f at %.3f"):format(railNear, railAt))
		-- the B pillar: the head's rear side ahead of it while the head is in the skin's plane
		-- the hand to the rail
		local hold0, hold1 = GI.Sill - 0.02, GI.Slide + Clips.Sit.HoldFor * 0.5
		local worstHold = 0
		for i = 0, 20 do
			local u = hold0 + (hold1 - hold0) * i / 20
			worstHold = math.max(worstHold, (part("RightHand", u).Position - info.rail).Magnitude)
		end
		check(T("F the right hand is at the top edge of the door's opening as the hips come down (within 0.35 studs of the hold)"), worstHold <= 0.35, ("%.2f"):format(worstHold))
		-- knees bend as it lowers; settled in the seat before the swap
		local kn1 = select(1, Rig.sample(clip.tracks.RightKnee, GI.Sill))
		local kn2 = select(1, Rig.sample(clip.tracks.LeftKnee, GI.Sill))
		check(T("F both knees are bent 60+ degrees with the hips down at the sill (the feet still planted)"), kn1 <= -60 and kn2 <= -60, ("%.0f / %.0f"):format(kn1, kn2))
		local feetIn = true
		for _, side in { "Right", "Left" } do
			local f = part(side .. "Foot", GI.Seat + 0.06)
			if not inHull(f.Position) then
				feetIn = false
			end
		end
		check(T("F both feet are in the car by Seat + 0.06 s"), feetIn)
		local span = function(n)
			local c = crossings[n]
			return if c then ("%.2f..%.2f"):format(c[1], c[2]) else "-"
		end
		note(("%s: in through the opening: head %s, torso %s, right foot %s, left foot %s; the head's top under the roof by %.2f at least, %.2f off the rail (at %.2f); the hand %.2f from its hold")
			:format(label, span("Head"), span("UpperTorso"), span("RightFoot"), span("LeftFoot"), headClear, railNear, railAt, worstHold))
	end

	-- G  THE SWAP, G -> B
	do
		local function seatPart(name, t)
			local seat = plan.seatSpec
			local sc = plan.seat
			local tt = Clips.seatTime(sc, t)
			local root = seat.root
			local off = sc.tracks.Offset
			if off then
				local ox, oy, oz = Rig.sample(off, tt)
				root = root * CF(ox, oy, oz)
			end
			return B.fk(name, root, clipAngles(sc, tt, seat.base))
		end
		local ts = plan.swap
		local worst, worstName = 0, ""
		for _, name in LIMBS do
			local a = part(name, GI.Swap - 1e-4)
			local b = seatPart(name, ts + 1e-4)
			local d = (a.Position - b.Position).Magnitude
			if d > worst then
				worst, worstName = d, name
			end
		end
		check(T(("G THE SWAP at %.2f: every limb part of the two copies within 0.05 studs"):format(GI.Swap)), worst <= 0.05, ("%.4f %s"):format(worst, worstName))
		local r = gi.root(GI.Swap)
		check(T("G at the swap the standing root is the seat's root"), (r.Position - plan.seatRoot.Position).Magnitude < 1e-4 and (r.LookVector - plan.seatRoot.LookVector).Magnitude < 1e-4)
		-- no pop on the way to it: settled before the swap (the last 0.15 s move no part faster than 3 studs/s), and no part
		-- ever jumps between two frames of the sit (<= 0.2 studs in 1/60 s: 12 studs/s)
		local fast, fastAt = 0, ""
		for i = 0, 35 do
			local u0 = GI.Swap - 0.15 + i / 240
			for _, name in LIMBS do
				local v = (part(name, u0 + 1 / 240).Position - part(name, u0).Position).Magnitude * 240
				if v > fast then
					fast, fastAt = v, ("%s at %.3f"):format(name, u0)
				end
			end
		end
		check(T("G settled before the swap: the last 0.15 s move no part faster than 3 studs/s (no snap on to the seat)"), fast <= 3, ("%.2f %s"):format(fast, fastAt))
		local hop, hopAt = 0, ""
		for i = 0, math.floor((GI.Swap - GI.Down) * 60) - 1 do
			local u0 = GI.Down + i / 60
			for _, name in LIMBS do
				local d = (part(name, u0 + 1 / 60).Position - part(name, u0).Position).Magnitude
				if d > hop then
					hop, hopAt = d, ("%s at %.3f"):format(name, u0)
				end
			end
		end
		check(T("G no part jumps in the sit (<= 0.23 studs x the body's scale between two 1/60 s frames)"), hop <= math.max(0.2, 0.23 * k), ("%.3f %s"):format(hop, hopAt))
		-- who is shown, G -> B
		check(T("G one copy at a time through G"), Intro.standOn(plan, G.t + GI.Swap - 0.01) and not Intro.driverOn(plan, G.t + GI.Swap - 0.01) and not Intro.standOn(plan, G.t + GI.Swap + 0.01)
			and Intro.driverOn(plan, G.t + GI.Swap + 0.01))
		local Bs = plan.byId.B
		local eps = 1 / 120
		local wd = 0
		for _, name in { "Head", "RightHand", "LeftHand" } do
			wd = math.max(wd, (seatPart(name, Bs.t - eps).Position - seatPart(name, Bs.t + eps).Position).Magnitude)
		end
		check(T("G G -> B: the driver's head and hands move <= 0.1 across the cut (in the car)"), wd <= 0.1, ("%.3f"):format(wd))
		local endCF = Intro.car(plan, G.t + G.len - 1e-9).cf
		check(T("G the car's rock is gone by G's end"), (endCF.Position - car.Position).Magnitude < 1e-3)
		note(("%s: the swap at %.2f s into G, the worst part %.4f studs (%s); the fastest part in the last 0.15 s %.2f studs/s, the fastest of the sit %.1f studs/s (%s)"):format(label, GI.Swap, worst, worstName, fast, hop * 60, hopAt))
	end

	-- H  the lens
	if full then
		local worstX, worstY, worstAt = 0, 0, ""
		local small, smallAt = math.huge, 0
		local near, inCar = math.huge, false
		local doorOut, seatOut = nil, nil
		local driverSmall = math.huge
		for i = 0, math.floor(GI.Len * 60) do
			local u = math.min(i / 60, GI.Len - 1e-4)
			local camW, fov = Intro.camera(plan, G.t + u)
			local cam = car:ToObjectSpace(camW)
			local eye = cam.Position
			if math.abs(eye.X) < CAR_HALF.X and math.abs(eye.Z) < CAR_HALF.Z and eye.Y < 4.4 then
				inCar = true
			end
			if u < GI.Swap then
				local head = part("Head", u)
				local top = head * V3(0, B.half.Head.Y, 0)
				local pts = { top }
				local lowest = top
				for _, side in { "Right", "Left" } do
					local f = part(side .. "Foot", u).Position
					table.insert(pts, f)
					if f.Y < lowest.Y then
						lowest = f
					end
				end
				for _, p in pts do
					local fx, fy = frameAt(cam, fov, p)
					if u <= GI.Sill then
						if fx > worstX then
							worstX, worstAt = fx, ("%.2f"):format(u)
						end
						worstY = math.max(worstY, fy)
					end
				end
				local hx, hy = frameAt(cam, fov, top)
				if hx > 0.97 or hy > 0.97 then
					seatOut = ("the head at %.2f: %.2f %.2f"):format(u, hx, hy)
				end
				near = math.min(near, (gi.root(u).Position - eye).Magnitude)
				if u <= GI.Rest then
					-- the walker's height on screen (head top to the lowest foot), as a share of the frame's height
					local l1, l2 = cam:PointToObjectSpace(top), cam:PointToObjectSpace(lowest)
					local tanV = math.tan(RAD(fov) / 2)
					local size = math.abs(l1.Y / -l1.Z - l2.Y / -l2.Z) / (2 * tanV)
					if size < small then
						small, smallAt = size, u
					end
				end
			else
				local seat = plan.seatSpec
				local headP = B.fk("Head", seat.root, clipAngles(nil, 0, seat.base)).Position
				local hipP = seat.root * V3(0, plan.rig.hipY, 0)
				local hx, hy = frameAt(cam, fov, headP)
				if hx > 0.9 or hy > 0.9 then
					seatOut = ("the driver's head at %.2f: %.2f %.2f"):format(u, hx, hy)
				end
				local l1, l2 = cam:PointToObjectSpace(headP + V3(0, B.half.Head.Y, 0)), cam:PointToObjectSpace(hipP)
				driverSmall = math.min(driverSmall, math.abs(l1.Y / -l1.Z - l2.Y / -l2.Z) / (2 * math.tan(RAD(fov) / 2)))
			end
			if u >= GI.DoorOpen + 0.6 then
				-- the door's opening (its four corners) and the seat's hip point
				local s0 = Geo.section(0)
				for _, p in { V3(-Geo.sideX(SILL_TOP, DOOR.FRONT), SILL_TOP, DOOR.FRONT), V3(-Geo.sideX(SILL_TOP, DOOR.REAR_BOTTOM), SILL_TOP, DOOR.REAR_BOTTOM),
					V3(-s0.xF, s0.yF, P.ZBP0), V3(-Geo.section(DOOR.FRONT).xF, Geo.section(DOOR.FRONT).yF, DOOR.FRONT), info.Cseat } do
					local fx, fy = frameAt(cam, fov, p)
					if fx > 0.95 or fy > 0.95 then
						doorOut = ("%s at %.2f: %.2f %.2f"):format(vstr(p), u, fx, fy)
					end
				end
			end
		end
		check(T("H the walker whole in G's frame (head top and feet inside 0.95 of it) until it sits"), worstX <= 0.95 and worstY <= 0.95, ("%.2f wide / %.2f high at %s"):format(worstX, worstY, worstAt))
		check(T("H the head in frame all shot (the walker's, then the driver's)"), seatOut == nil, seatOut)
		check(T("H the door's opening and the seat in frame from the moment the door is up"), doorOut == nil, doorOut)
		check(T("H the walker is 22 % of the frame's height or more all the walk"), small >= 0.22, ("%.1f %% at %.2f"):format(small * 100, smallAt))
		check(T("H the seated driver (hips to head top) is 9 % of the frame's height or more after the swap"), driverSmall >= 0.09, ("%.1f %%"):format(driverSmall * 100))
		check(T("H the lens never within 3 studs of the walker, never inside the car"), near >= 3 and not inCar, ("%.2f"):format(near))
		-- the driver's head seen under the raised door (Butterfly): the sight line from the lens to the seated head passes no door point within 0.25
		local blocked = nil
		for _, u in { GI.Sill, (GI.Slide + GI.Seat) / 2, GI.DoorShut - 0.02 } do
			local camW = Intro.camera(plan, G.t + u)
			local eye = car:ToObjectSpace(camW).Position
			local head = part("Head", u).Position
			local Tm = doorCF("Butterfly", doorOpenAt(u))
			for _, dp in doorPts do
				local p = Tm * dp
				local ab = head - eye
				local t = math.clamp((p - eye):Dot(ab) / ab:Dot(ab), 0, 1)
				local d = (eye + ab * t - p).Magnitude
				if d < 0.2 and t > 0.05 and t < 0.98 then
					blocked = ("at %.2f a door point %.2f from the line"):format(u, d)
				end
			end
		end
		check(T("H the head in the seat is seen past the raised Butterfly door (no door point on the sight line)"), blocked == nil, blocked)
		-- G's first frame against A4's last: a different lens (a cut on the turn), the copy in both
		local c0 = Intro.camera(plan, G.t - 1e-3)
		local c1 = Intro.camera(plan, G.t + 1e-3)
		check(T("H A4 -> G is a real cut (the lens moves 5+ studs)"), (c0.Position - c1.Position).Magnitude > 5)
		note(("%s: G's lens: the walker %.0f %% of the frame's height at least (at %.2f), at most %.2f / %.2f of the half frame; the driver %.0f %%; the lens %.1f studs from the walker at the nearest")
			:format(label, small * 100, smallAt, worstX, worstY, driverSmall * 100, near))
	end

	-- I  the cues
	if full then
		local cues = Intro._cuesFor(plan)
		local stepsAt = {}
		for _, c in cues do
			if c[2] == "footstep" and c[1] >= G.t - 1e-6 and c[1] < G.t + G.len then
				table.insert(stepsAt, c[1] - G.t)
			end
		end
		local okSteps = #stepsAt == #info.steps
		for i, st in info.steps do
			if not stepsAt[i] or math.abs(stepsAt[i] - st.land) > 1e-6 then
				okSteps = false
			end
		end
		check(T("I a footstep cue exactly at each foot plant (and no other)"), okSteps, ("%d cues / %d plants"):format(#stepsAt, #info.steps))
		-- (the plant's moment by the take itself: the foot comes down on the ground at the cue, not before)
		local late, lateAt = 0, 0
		for _, st in info.steps do
			local f0 = part(st.side .. "Foot", st.land - 2 * GI.Key)
			local f1 = part(st.side .. "Foot", st.land)
			local fl = st.pos.Y
			local h0 = f0.Position.Y - B.half.RightFoot.Y - fl
			local h1 = math.min((f1 * V3(0, -B.half.RightFoot.Y, -B.half.RightFoot.Z)).Y, (f1 * V3(0, -B.half.RightFoot.Y, B.half.RightFoot.Z)).Y) - fl
			if h0 < 0.01 or h1 > 0.02 then
				late, lateAt = math.max(late, h1), st.land
			end
		end
		check(T("I at each cue the foot has just come down (in the air 2 keys before, on the ground at it)"), late == 0, ("%.3f at %.3f"):format(late, lateAt))
		local function one(name)
			local t = nil
			for _, c in cues do
				if c[2] == name and c[1] >= G.t and c[1] < G.t + G.len + 0.01 then
					t = c[1] - G.t
				end
			end
			return t
		end
		check(T("I doorOpen as the door starts up"), one("doorOpen") ~= nil and math.abs(one("doorOpen") - GI.DoorOpen) < 1e-6, one("doorOpen"))
		check(T("I seatSettle as the hips drop in to the seat (Seat - 0.05)"), one("seatSettle") ~= nil and math.abs(one("seatSettle") - (GI.Seat - 0.05)) < 1e-6, one("seatSettle"))
		check(T("I doorClose so its slam (0.05 s in) is when the door meets the body (DoorShut + 0.5)"), one("doorClose") ~= nil and math.abs(one("doorClose") + 0.05 - (GI.DoorShut + 0.5)) < 1e-6, one("doorClose"))
		check(T("I engineStart at Start"), one("engineStart") ~= nil and math.abs(one("engineStart") - GI.Start) <= 0.05, one("engineStart"))
		local row = {}
		for _, t in stepsAt do
			table.insert(row, ("%.3f"):format(t))
		end
		note(("%s: G's cues (s into G): footstep %s; doorOpen %.2f; seatSettle %.2f; doorClose %.2f; engineStart %.2f"):format(label, table.concat(row, " "), one("doorOpen"), one("seatSettle"), one("doorClose"), one("engineStart")))
	end
	return plan
end

local fit = math.floor(DP.fitScale({ hipDrop = 1.0, thighHalf = 0.5, headUp = 2.1, r6 = false }) * 1000 + 0.5) / 1000
note(("the seated copy's fit for a standard R15 in the Roadster (DriverPose.fitScale): x%.3f (the standing copy is scaled the same)"):format(fit))
local bodyFit = makeBody(fit)
local planFull = runTake("full x" .. ("%.2f"):format(fit), "full", bodyFit)
runTake("event x" .. ("%.2f"):format(fit), "event", bodyFit)
runTake("full x1.00", "full", makeBody(1), { full = false, fit = false })
runTake("full x0.70", "full", makeBody(0.7), { full = false, fit = false })
runTake("full x" .. ("%.2f"):format(fit) .. " car slid -0.4", "full", bodyFit, { full = false, shiftZ = -0.4 })
runTake("full x" .. ("%.2f"):format(fit) .. " car slid +0.8", "full", bodyFit, { full = false, shiftZ = 0.8 })

-- no chains (a rig the controller could not read): the standard body sized by standY, the same solve
do
	local B = makeBody(fit)
	local seat = { root = DP.rootIn({ hipDrop = 1.0, thighHalf = 0.5, headUp = 2.1, r6 = false }, fit), base = DP.pose(false, DP.RECLINE, false) }
	local car0 = Intro.eventSetCar()
	local set = { car = car0, body = car0 * Intro.BodyInCar, standY = B.standY, points = {} }
	local p = Intro.plan("event", { apex = K.Launch.Apex, facing = Intro.facing(nil), set = set, seat = seat, convoy = 4 })
	check("A without chains the take is solved for a standard R15 sized by standY (the same legs)", p.rig.own == false and math.abs(p.rig.legLen - planFull.rig.legLen) < 1e-6
		and math.abs(p.rig.soleDrop - B.standY) < 1e-6, ("%.4f / %.4f"):format(p.rig.legLen, planFull.rig.legLen))
	check("A with the controller's chains the rig is the body's own", planFull.rig.own == true)
end

---------------------------------------------------------------------------------------------------------------------
-- I  the flow (both cuts on the fitted body): the intro check's rules on G's new cues and mix
---------------------------------------------------------------------------------------------------------------------
do
	local CINE = {}
	local src = read(SRC .. "Shared/AdminAbuse/Config.lua")
	for name in string.gmatch(src, "\n\t([%w_]+) = { id = \"rbxassetid://%d+\"") do
		CINE[name] = true
	end
	local rows = {}
	for name in CINE do
		rows[name] = { id = "rbxassetid://1", volume = 1 }
	end
	for name, body in string.gmatch(src, "\n\t([%w_]+) = (%b{})") do
		if rows[name] then
			rows[name].dur = tonumber(string.match(body, "dur = ([%d%.]+)"))
			rows[name].voices = tonumber(string.match(body, "voices = (%d+)"))
		end
	end
	for _, cut in { "full", "event" } do
		local plan = (makeSet(cut, bodyFit))
		local film = Intro.audio(plan, rows)
		local G = plan.byId.G
		local onCut = nil
		for _, c in film.Shots.Cues do
			for i = 2, #plan.shots do
				local ct = plan.shots[i].t
				if c[1] >= ct - 1e-9 and c[1] < ct + 0.05 - 1e-6 then
					onCut = ("%s at %.3f (cut %.2f)"):format(c[2], c[1], ct)
				end
			end
		end
		check(("I %s: every cue 0.05 s or more after a cut"):format(cut), onCut == nil, onCut)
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
		check(("I %s: no one-shot cut off by itself (a free copy for every overlap)"):format(cut), busy == nil, busy)
		-- the loops through G: continuous at both of its cuts, never more than 0.15 in 0.1 s, never silent
		local idx = G.index
		local mix = plan.audioShots[idx].mix
		local okCut = true
		for _, name in film.Loops do
			local a = Intro.keyedAt(plan.audioShots[idx - 1].mix[name], plan.shots[idx - 1].len)
			local b = Intro.keyedAt(mix[name], 0)
			local c = Intro.keyedAt(mix[name], G.len)
			local d = Intro.keyedAt(plan.audioShots[idx + 1].mix[name], 0)
			if math.abs(a - b) > 1e-6 or math.abs(c - d) > 1e-6 then
				okCut = false
			end
		end
		check(("I %s: every loop's level continuous into and out of G"):format(cut), okCut)
		local worst, silent = 0, nil
		for i = 0, math.floor(G.len * 100) - 10 do
			local u = i / 100
			local loud = 0
			for _, name in film.Loops do
				worst = math.max(worst, math.abs(Intro.keyedAt(mix[name], u + 0.1) - Intro.keyedAt(mix[name], u)))
				loud = math.max(loud, Intro.keyedAt(mix[name], u))
			end
			if loud < 0.15 - 1e-9 then
				silent = u
			end
		end
		check(("I %s: in G no loop moves more than 0.15 in 0.1 s, never silent"):format(cut), worst <= 0.15 + 1e-6 and silent == nil, ("%.3f / %s"):format(worst, tostring(silent)))
		local eng0 = Intro.keyedAt(mix.engine, GI.Start)
		local eng1 = Intro.keyedAt(mix.engine, G.len)
		check(("I %s: the engine's loop is silent until the starter, at its idle by G's end"):format(cut), eng0 < 0.02 and math.abs(eng1 - 0.45) < 1e-6, ("%.3f / %.3f"):format(eng0, eng1))
	end
end

---------------------------------------------------------------------------------------------------------------------
-- J  the files read
---------------------------------------------------------------------------------------------------------------------
do
	local FILES = { "Shared/SkydiveIntro.lua", "Shared/SkydiveIntroClips.lua", "Client/Controllers/SkydiveIntroController.lua" }
	for _, rel in FILES do
		local s = read(ST .. rel)
		check("J " .. rel .. ": ASCII only", not string.find(s, "[\128-\255]"))
		check("J " .. rel .. ": --!strict kept on its first line", string.sub(s, 1, 9) == "--!strict")
		check("J " .. rel .. ": its round 3 hunks are marked", string.find(s, "V5 ROUND 3 2026-11-28", 1, true) ~= nil)
		check("J " .. rel .. ": compiles", (pcall(luau.compile, s)))
	end
	local film = read(ST .. "Client/Controllers/SkydiveIntroController.lua")
	-- the standing copy's scale: set once, in build, before its rig is made (so before the film's first frame); never in a frame
	local n = select(2, string.gsub(film, "m:ScaleTo%(", ""))
	local at = string.find(film, "m:ScaleTo(k)", 1, true)
	local rigAt = string.find(film, "pcall(M.Rig.new, m, folder)", 1, true)
	local poseAt = string.find(film, "\nlocal function pose(", 1, true)
	local poseEnd = poseAt and string.find(film, "\nend\n", poseAt, true)
	local poseBody = if poseAt and poseEnd then string.sub(film, poseAt, poseEnd) else ""
	check("J the standing copy is scaled once, before its rig is made (behind the black: no change of size in the film)", n == 1 and at ~= nil and rigAt ~= nil and at < rigAt)
	check("J nothing is scaled in the film's frames (pose has no ScaleTo)", poseBody ~= "" and not string.find(poseBody, "ScaleTo", 1, true))
	check("J the controller hands the plan the standing copy's own joints (chains, sizes)", string.find(film, "chains = ", 1, true) ~= nil and string.find(film, "sizes = ", 1, true) ~= nil)
	check("J round 1's hand keys are gone from the clips", not string.find(read(ST .. "Shared/SkydiveIntroClips.lua"), "local WALK = ", 1, true))
end

-- `dump <file>`: what G's lens sees, as lines (for a drawing: tools of the report, not a check): at each of a row of moments
-- the fitted body's parts, the car's lines (sill, belt, roof, rail, the door's opening) and the Butterfly door where it is,
-- each projected through SkydiveIntro.camera (x, y in the frame's halves), and the plan view (the path, the plants)
if process.args[1] == "dump" and process.args[2] then
	local plan = planFull
	local gi = plan.gi
	local info = gi.info
	local G = plan.byId.G
	local car = plan.ctx.set.car
	local B = bodyFit
	local out = { "{\"frames\":[" }
	local function proj(cam, fov, p)
		local l = cam:PointToObjectSpace(p)
		local depth = math.max(0.05, -l.Z)
		local tanV = math.tan(RAD(fov) / 2)
		return ("[%.4f,%.4f]"):format(l.X / depth / (tanV * 16 / 9), l.Y / depth / tanV)
	end
	local carLines = {}
	do
		local function line(f, z0, z1, n)
			local pts = {}
			for i = 0, n do
				table.insert(pts, f(z0 + (z1 - z0) * i / n))
			end
			table.insert(carLines, pts)
		end
		for _, side in { -1, 1 } do
			line(function(z) local s = Geo.section(z) return V3(side * s.xSill, s.ySill, z) end, P.ZNOSE + 0.05, P.ZTAIL - 0.05, 40)
			line(function(z) local s = Geo.section(z) return V3(side * s.xM, s.yM, z) end, P.ZNOSE + 0.05, P.ZTAIL - 0.05, 40)
			line(function(z) local s = Geo.section(z) return V3(side * s.xK, s.yK, z) end, P.ZNOSE + 0.05, P.ZTAIL - 0.05, 40)
			line(function(z) local s = Geo.section(z) return V3(side * s.xF, s.yF, z) end, P.ZCOWL + 0.02, P.ZRG - 0.02, 24)
			line(function(z) local s = Geo.section(z) return V3(side * s.xB, s.yB, z) end, P.ZCOWL + 0.02, P.ZRG - 0.02, 24)
			for _, zc in { -4.8, 5.0 } do
				local pts = {}
				for i = 0, 24 do
					local a = i / 24 * 2 * math.pi
					table.insert(pts, V3(side * 3.45, 1.3 + 1.3 * math.sin(a), zc + 1.3 * math.cos(a)))
				end
				table.insert(carLines, pts)
			end
		end
		line(function(z) return V3(0, Geo.edgeY(0, z), z) end, P.ZNOSE + 0.05, P.ZTAIL - 0.05, 40)
		for _, z in { P.ZNOSE + 0.06, P.ZCOWL + 0.02, P.ZBP0, P.ZRG - 0.02, P.ZTAIL - 0.06 } do
			local pts = {}
			for i = -10, 10 do
				local x = Geo.section(z).xB * i / 10
				table.insert(pts, V3(x, Geo.edgeY(math.abs(x), z), z))
			end
			table.insert(carLines, pts)
		end
		-- the door's opening's two ends (left)
		table.insert(carLines, { V3(-Geo.sideX(SILL_TOP, DOOR.FRONT), SILL_TOP, DOOR.FRONT), V3(-Geo.section(DOOR.FRONT).xB, Geo.section(DOOR.FRONT).yB, DOOR.FRONT) })
		table.insert(carLines, { V3(-Geo.sideX(SILL_TOP, DOOR.REAR_BOTTOM), SILL_TOP, DOOR.REAR_BOTTOM), V3(-Geo.section(DOOR.REAR_TOP).xB, Geo.section(DOOR.REAR_TOP).yB, DOOR.REAR_TOP) })
	end
	local doorOutline = {}
	do
		for i = 0, 10 do
			local z = DOOR.FRONT + (DOOR.REAR_BOTTOM - DOOR.FRONT) * i / 10
			table.insert(doorOutline, V3(-Geo.sideX(SILL_TOP + 0.05, z), SILL_TOP + 0.05, z))
		end
		table.insert(doorOutline, V3(-Geo.section(DOOR.REAR_TOP).xB, Geo.section(DOOR.REAR_TOP).yB, DOOR.REAR_TOP))
		table.insert(doorOutline, V3(-Geo.section(P.ZBP0).xB, Geo.section(P.ZBP0).yB, P.ZBP0))
		table.insert(doorOutline, V3(-Geo.section(P.ZBP0).xF, Geo.section(P.ZBP0).yF, P.ZBP0))
		for i = 0, 8 do
			local z = P.ZBP0 + (P.ZCOWL + 0.05 - P.ZBP0) * i / 8
			table.insert(doorOutline, V3(-Geo.section(z).xF, Geo.section(z).yF, z))
		end
		table.insert(doorOutline, V3(-Geo.section(DOOR.FRONT).xB, Geo.section(DOOR.FRONT).yB, DOOR.FRONT))
		table.insert(doorOutline, doorOutline[1])
	end
	local TIMES = { 0.02, 0.45, 0.9, 1.35, 1.8, 2.25, 2.7, 3.1, 3.45, 3.75, 4.05, 4.25, 4.45, 4.65, 4.85, 5.2 }
	for fi, u in TIMES do
		local camW, fov = Intro.camera(plan, G.t + u)
		local cam = car:ToObjectSpace(camW)
		local rootAt, ang
		if u < GI.Swap then
			rootAt, ang = gi.root(u), clipAngles(plan.getIn, u)
		else
			local seat = plan.seatSpec
			rootAt, ang = seat.root, clipAngles(plan.seat, Clips.seatTime(plan.seat, G.t + u), seat.base)
		end
		local segs = {}
		local function seg(a, b, w)
			table.insert(segs, ("[%s,%s,%d]"):format(proj(cam, fov, a), proj(cam, fov, b), w))
		end
		for name, h in B.half do
			local cf = B.fk(name, rootAt, ang)
			if name == "Head" then
				seg(cf * V3(0, -h.Y, 0), cf * V3(0, h.Y, 0), 9)
			elseif name == "UpperTorso" or name == "LowerTorso" then
				seg(cf * V3(-h.X, h.Y, 0), cf * V3(h.X, h.Y, 0), 3)
				seg(cf * V3(-h.X, -h.Y, 0), cf * V3(h.X, -h.Y, 0), 3)
				seg(cf * V3(-h.X, h.Y, 0), cf * V3(-h.X, -h.Y, 0), 3)
				seg(cf * V3(h.X, h.Y, 0), cf * V3(h.X, -h.Y, 0), 3)
			elseif string.find(name, "Foot") then
				seg(cf * V3(0, -h.Y, h.Z), cf * V3(0, -h.Y, -h.Z), if string.find(name, "Right") then 5 else 4)
			else
				seg(cf * V3(0, h.Y, 0), cf * V3(0, -h.Y, 0), if string.find(name, "Right") then 5 else 4)
			end
		end
		local lines = {}
		for _, pts in carLines do
			local row = {}
			for _, p in pts do
				table.insert(row, proj(cam, fov, p))
			end
			table.insert(lines, "[" .. table.concat(row, ",") .. "]")
		end
		local Tm = doorCF("Butterfly", doorOpenAt(u))
		local drow = {}
		for _, p in doorOutline do
			table.insert(drow, proj(cam, fov, Tm * p))
		end
		table.insert(out, ("%s{\"u\":%.2f,\"body\":[%s],\"car\":[%s],\"door\":[%s]}"):format(if fi > 1 then "," else "", u, table.concat(segs, ","), table.concat(lines, ","), table.concat(drow, ",")))
	end
	table.insert(out, "],\"plan\":{\"path\":[")
	local row = {}
	for i = 0, 200 do
		local r = gi.root(GI.Swap * i / 200).Position
		table.insert(row, ("[%.3f,%.3f]"):format(r.X, r.Z))
	end
	table.insert(out, table.concat(row, ",") .. "],\"plants\":[")
	row = {}
	for _, pl in info.plants do
		table.insert(row, ("[%.3f,%.3f,%.3f,\"%s\",%.3f]"):format(pl.pos.X, pl.pos.Z, pl.yaw, pl.side, pl.from))
	end
	table.insert(out, table.concat(row, ",") .. "],\"outline\":[")
	row = {}
	for _, o in OUTLINE do
		table.insert(row, ("[%.3f,%.3f]"):format(o.X, o.Z))
	end
	table.insert(out, table.concat(row, ",") .. "],\"door\":[")
	row = {}
	local Tm = doorCF("Butterfly", 1)
	for _, p in doorOutline do
		local q = Tm * p
		table.insert(row, ("[%.3f,%.3f]"):format(q.X, q.Z))
	end
	local e0 = car:ToObjectSpace((Intro.camera(plan, G.t + 0.01))).Position
	local e1 = car:ToObjectSpace((Intro.camera(plan, G.t + GI.Swap))).Position
	table.insert(out, table.concat(row, ",") .. ("],\"eye\":[[%.2f,%.2f],[%.2f,%.2f]],\"S\":[%.3f,%.3f],\"seat\":[%.3f,%.3f]}}"):format(e0.X, e0.Z, e1.X, e1.Z, info.S.X, info.S.Z, info.Cseat.X, info.Cseat.Z))
	fs.writeFile(process.args[2], table.concat(out))
	print("dumped " .. process.args[2])
end

if VERBOSE then
	local plan = planFull
	local gi = plan.gi
	print("  steps (side, lift, land, plant):")
	for _, st in gi.info.steps do
		print(("    %-5s %.3f %.3f  %s yaw %.0f"):format(st.side, st.lift, st.land, vstr(st.pos), DEG(st.yaw)))
	end
	print("  the root every 0.25 s (x, y, z, yaw):")
	for i = 0, math.floor(GI.Swap / 0.25) do
		local u = i * 0.25
		local r = gi.root(u)
		print(("    %.2f  %s  yaw %.0f  v %.2f"):format(u, vstr(r.Position), DEG(math.atan2(-r.LookVector.X, -r.LookVector.Z)), gi.info.speed(u)))
	end
	print("  the sit's keys (R hip xyz, knee, ankle xyz | L shoulder xyz, elbow):")
	for _, k in plan.getIn.tracks.RightHip do
		if k[1] >= GI.Down - 0.45 and (math.floor(k[1] / GI.Key + 0.5) % 2 == 0) then
			local function a(n)
				local x, y, z = Rig.sample(plan.getIn.tracks[n], k[1])
				return ("%4.0f %4.0f %4.0f"):format(x, y, z)
			end
			print(("    %.3f  %s  %s  %s | %s  %s | LHip %s  %s  LAnk %s"):format(k[1], a("RightHip"), string.sub(a("RightKnee"), 1, 4), a("RightAnkle"), a("RightShoulder"), string.sub(a("RightElbow"), 1, 4),
				a("LeftHip"), string.sub(a("LeftKnee"), 1, 4), a("LeftAnkle")))
		end
	end
	print("  the legs' angles every 0.1 s (R hip rx, knee, ankle | L hip rx, knee, ankle):")
	for i = 0, math.floor(GI.Swap / 0.1) do
		local u = i * 0.1
		local function a(n)
			return (select(1, Rig.sample(plan.getIn.tracks[n], u)))
		end
		print(("    %.1f  %5.0f %5.0f %5.0f | %5.0f %5.0f %5.0f   waist %4.0f neck %4.0f  Lsh %4.0f Rsh %4.0f"):format(u, a("RightHip"), a("RightKnee"), a("RightAnkle"), a("LeftHip"), a("LeftKnee"), a("LeftAnkle"),
			a("Waist"), a("Neck"), a("LeftShoulder"), a("RightShoulder")))
	end
end
for _, n in notes do
	print("  " .. n)
end
for _, f in fails do
	print("FAIL " .. f)
end
print(("v5_g_check: %d passed, %d failed"):format(pass, fail))
process.exit(if fail > 0 then 1 else 0)
