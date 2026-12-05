-- build/map/loopboosts.lua (main place, 2026-11-07, the loop-boosts agent): the race's boost pad at the foot of every loop
-- on the map, in the lane a car drives into it, its arrow along the drive direction.
-- User, 2026-11-07, in their own play test, parked beside Map.CityStunts.CoastNorthStrip.Loop: "On these loops right here
-- use the boosts used in the race on the bottom of them." Read as every loop of the map (all six; "these loops", said
-- standing at one).
--
-- What it builds (owns Workspace.Map.LoopBoosts and nothing else; the loops, their gates and the roads are not touched):
-- one pad per loop = TrackKit/Pieces.boost, the race pad itself (ReplicatedStorage.Shared.Race.TrackKit.Pieces, compiled
-- from its own Source: edit mode's `require` keeps the module as first required this session, so a pushed change would
-- miss a rebuild): a dark plate tagged RaceBoost, 0.12 thick, 0.01 .. 0.13 over the surface, and three cyan chevrons
-- (lens style) 0.11 .. 0.21 over it (their tops 0.08 over the plate's since 2026-11-07, was 0.03; their bottoms 0.02
-- into it); 7 parts, Anchored, CanCollide / CanQuery / CanTouch / CastShadow off, Smooth surfaces (Geo.part).
--   CityStunts loops (citystunts.lua loop(): radius 36, the lane 28 wide, IndustrialStunts 26): CoastNorthStrip (the
--     Coast's RE_E interchange, on its Runway), PlazaLoop (the plaza), ViaductRun (its Runway), IndustrialStunts (the
--     yard), BeachStunts (the beach pad): 20 wide x 26 long, the front edge 2 studs before the loop's foot.
--   StuntPark.Loop (stunts.lua: radius 55, 66 wide): 20 x 18 on its entry Runway between the 1st and 2nd of the run-in's
--     cyan dashes from the loop (dashes at 10..18 and 38..46 studs before the foot, the pad 19..37): the dashes are the
--     loop's own and stay as they are, nothing covers them.
--   20 wide: a car's centre anywhere it can be in a 28-wide lane (its sides inside the rails) is over the pad; the race's
--   own pads are 12-16 wide on wide roads.
-- The push is RaceFeatureController's (client, the local player's OWN car, racer or not, from the moment a plate streams
-- in: CollectionService tag watch): +60 studs/s over 0.5 s, never past TopSpeed x 1.85 (FeatureConfig.Boost), the way
-- the car drives over the pad (since 11-07 ~11:3xZ, user: "boosts shoud work driving either direction on them"; every
-- pad, the race's too): moving within MaxAngle 60 of the arrow = along the arrow (into the loop), within 60 of the reverse
-- = along the reverse (out of a loop driven backwards); crossing it more sideways (the plaza / yard / beach pad) or
-- standing still = nothing. These plates carry attribute MaxAngle = 60 (= FeatureConfig.Boost.MaxAngle; a plate's own
-- attribute overrides the config).
-- Climb model (AChassis/Arcade's Stick forces, coasting, the engine not counted; numbers read from Studio's modules):
-- reported by "dry" / "check" for every loop: the speed needed at the loop's foot without a pad, and at the pad's back edge
-- with it.
--
-- Run in EDIT mode in the main place (PlaceId 122379697375766), the project served on 127.0.0.1:58761:
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/build/map/loopboosts.lua", true))()("dry")
-- modes: "dry" (default: builds the pads out of the world, every check, changes nothing), "apply" (build / rebuild,
-- between the waypoints "Before loop boosts" / "Loop boosts"), "undo" (delete Map.LoopBoosts, between waypoints),
-- "check" (the checks on the built pads, changes nothing), "races" (builds the six city race tracks through the loops
-- out of the world with TrackKit and checks none of their parts meets a pad; changes nothing).
-- After a full map rebuild: after citystunts.lua and stunts.lua (it reads the loops' own parts) and after overlaps.lua:
--   ... overlaps -> barriergaps -> roadterrain -> loopboosts -> ridewalls -> bounds -> verify.

local CollectionService = game:GetService("CollectionService")
local CHS = game:GetService("ChangeHistoryService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local PLACE_ID = 122379697375766
local NAME = "LoopBoosts"
local MAX_ANGLE = 60 -- degrees: the plates' MaxAngle attribute (RaceFeatureController)
local CLEAR_H = 8 -- studs over the surface that must be free over a pad and between it and the loop (car 4.4 tall)
local V3 = Vector3.new
local UP = Vector3.yAxis

-- the loops; foot / look = where citystunts.lua / stunts.lua put the loop's entry (checked against the loop's own parts:
-- the lowest rising LoopSegment); extra = the builder's piece overlap (citystunts 0.6, stunts 0.7)
local SPECS = {
	{ key = "CoastNorthStrip", path = { "CityStunts", "CoastNorthStrip", "Loop" }, surface = "Workspace.Map.CityStunts.CoastNorthStrip.Runway", foot = V3(1990, 0.4, -185), look = V3(-1, 0, 0), r = 36, lane = 28, w = 20, len = 26, gap = 2, extra = 0.6 },
	{ key = "PlazaLoop", path = { "CityStunts", "PlazaLoop", "Loop" }, surface = "Workspace.Map.CityStunts.PlazaLoop.Plaza", foot = V3(520, 0.8, 250), look = V3(0, 0, 1), r = 36, lane = 28, w = 20, len = 26, gap = 2, extra = 0.6 },
	{ key = "ViaductRun", path = { "CityStunts", "ViaductRun", "Loop" }, surface = "Workspace.Map.CityStunts.ViaductRun.Runway", foot = V3(-2100, 0.4, 360), look = V3(0, 0, 1), r = 36, lane = 28, w = 20, len = 26, gap = 2, extra = 0.6 },
	{ key = "IndustrialStunts", path = { "CityStunts", "IndustrialStunts", "Loop" }, surface = "Workspace.Map.Industrial.Yard", foot = V3(-380, 0.38, -900), look = V3(1, 0, 0), r = 36, lane = 26, w = 20, len = 26, gap = 2, extra = 0.6 },
	{ key = "BeachStunts", path = { "CityStunts", "BeachStunts", "Loop" }, surface = "Workspace.Map.CityStunts.BeachStunts.Pad", foot = V3(1583.726, 0.3, 2322.164), look = V3(-0.99803, 0, -0.06274), r = 36, lane = 28, w = 20, len = 26, gap = 2, extra = 0.6 },
	{ key = "StuntPark", path = { "StuntPark", "Loop" }, surface = "Workspace.Map.StuntPark.Loop.Runway", foot = V3(1080, 0.4, 250), look = V3(0, 0, 1), r = 55, lane = 66, w = 20, len = 18, gap = 19, extra = 0.7 },
}
-- the city race tracks whose routes run through the loops ("races" mode)
local RACES = { "CityUptown", "CityDowntown", "CityViaduct", "CityIndustry", "CityCoast", "CityPark" }

local out: { string } = {}
local problems = 0
local function say(s: string)
	table.insert(out, s)
end
local function bad(s: string)
	problems += 1
	say("  PROBLEM: " .. s)
end
local function f2(v: number): string
	return string.format("%.2f", v)
end

local function map(): Instance
	return assert(workspace:FindFirstChild("Map"), "no workspace.Map")
end
local function walk(root: Instance, path: { string }): Instance?
	local cur: Instance? = root
	for _, n in path do
		cur = cur and cur:FindFirstChild(n)
	end
	return cur
end
local function partsOf(root: Instance): { BasePart }
	local list = {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(list, d)
		end
	end
	return list
end

local function Pieces(): any
	local tk = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Race"):WaitForChild("TrackKit")
	local ms = tk:WaitForChild("Pieces") :: ModuleScript
	-- from its own text (see the header); its Geo / FeatureConfig by require as always
	local ok, fresh = pcall(function()
		local f = assert(loadstring(ms.Source, "=Pieces"))
		setfenv(f, setmetatable({ script = ms }, { __index = getfenv(0) }))
		return f()
	end)
	if ok and type(fresh) == "table" and type(fresh.boost) == "function" then
		return fresh
	end
	return require(ms)
end

---------------------------------------------------------------------------------------------------------------------
-- geometry
---------------------------------------------------------------------------------------------------------------------
-- the loop's foot (its entry point on the surface, P(0) in the loop builders) and its flat travel direction, from its
-- lowest rising LoopSegment: the piece's top face centre is the middle of its chord P(0) -> P(1), GuideAxis is the chord's
-- direction, the piece's length is the chord without its sideways drift (+ the builder's overlap `extra`)
local function footOf(loop: Instance, extra: number): (Vector3?, Vector3?)
	local best: BasePart? = nil
	local bestY = math.huge
	for _, c in loop:GetChildren() do
		if c:IsA("BasePart") and c.Name == "LoopSegment" then
			local ga = c:GetAttribute("GuideAxis")
			local top = c.CFrame.Position + c.CFrame.UpVector * (c.Size.Y / 2)
			if typeof(ga) == "Vector3" and ga.Y > 0 and top.Y < bestY then
				best, bestY = c, top.Y
			end
		end
	end
	if not best then
		return nil, nil
	end
	local look = best.CFrame.LookVector
	local ga = (best:GetAttribute("GuideAxis") :: Vector3).Unit
	local top = best.CFrame.Position + best.CFrame.UpVector * (best.Size.Y / 2)
	local chord = (best.Size.Z - extra) / math.max(ga:Dot(look), 0.5)
	return top - ga * (chord / 2), V3(look.X, 0, look.Z).Unit
end

local function rayParams(exclude: { Instance }): RaycastParams
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = exclude
	return rp
end
local function down(p: Vector3, rp: RaycastParams): RaycastResult?
	return workspace:Raycast(p + UP * 12, -UP * 30, rp)
end

-- a pad's plan: where it goes for this spec, or nil + why
local function plan(spec: any, rp: RaycastParams): (any?, string?)
	local loop = walk(map(), spec.path)
	if not loop then
		return nil, "no Map." .. table.concat(spec.path, ".")
	end
	local foot, look = footOf(loop, spec.extra)
	if not foot or not look then
		return nil, "no rising LoopSegment in " .. loop:GetFullName()
	end
	local moved = (foot - spec.foot).Magnitude
	local turned = math.deg(math.acos(math.clamp(look:Dot(spec.look.Unit), -1, 1)))
	if moved > 0.25 or turned > 0.5 then
		return nil, string.format("the loop is not where it was (foot moved %.2f, turned %.2f deg): re-measure before building", moved, turned)
	end
	local c = foot - look * (spec.gap + spec.len / 2)
	local hit = down(c, rp)
	if not hit or hit.Instance:GetFullName() ~= spec.surface then
		return nil, "the pad's centre is not over " .. spec.surface .. " (" .. (if hit then hit.Instance:GetFullName() else "nothing") .. ")"
	end
	local y = hit.Position.Y
	local at = V3(c.X, y, c.Z)
	return { spec = spec, loop = loop, foot = foot, look = look, cf = CFrame.lookAt(at, at + look), y = y, moved = moved, turned = turned }, nil
end

local function build(parent: Instance, p: any): Model
	local P = Pieces()
	local m = P.boost(parent, { cf = p.cf, size = V3(p.spec.w, 0.12, p.spec.len) })
	m.Name = p.spec.key
	m:SetAttribute("Loop", p.loop:GetFullName())
	local plate = m:FindFirstChild("BoostPad")
	if plate then
		plate:SetAttribute("MaxAngle", MAX_ANGLE)
	end
	return m
end

---------------------------------------------------------------------------------------------------------------------
-- checks
---------------------------------------------------------------------------------------------------------------------
local function axes(cf: CFrame): { Vector3 }
	return { cf.RightVector, cf.UpVector, cf.LookVector }
end
-- two boxes overlap by more than `margin` (separating axes)
local function boxesMeet(cfA: CFrame, sA: Vector3, cfB: CFrame, sB: Vector3, margin: number): boolean
	local A, B = axes(cfA), axes(cfB)
	local ha, hb = { sA.X / 2, sA.Y / 2, sA.Z / 2 }, { sB.X / 2, sB.Y / 2, sB.Z / 2 }
	local d = cfB.Position - cfA.Position
	local list = {}
	for i = 1, 3 do
		table.insert(list, A[i])
		table.insert(list, B[i])
	end
	for i = 1, 3 do
		for j = 1, 3 do
			local c = A[i]:Cross(B[j])
			if c.Magnitude > 1e-6 then
				table.insert(list, c.Unit)
			end
		end
	end
	for _, ax in list do
		local ra, rb = 0, 0
		for i = 1, 3 do
			ra += math.abs(A[i]:Dot(ax)) * ha[i]
			rb += math.abs(B[i]:Dot(ax)) * hb[i]
		end
		if math.abs(d:Dot(ax)) >= ra + rb - margin then
			return false
		end
	end
	return true
end
-- the six faces of a part's box
local function faces(p: BasePart): { any }
	local cf, s = p.CFrame, p.Size
	local ax = axes(cf)
	local half = { s.X / 2, s.Y / 2, s.Z / 2 }
	local list = {}
	for i = 1, 3 do
		local j, k = i % 3 + 1, (i + 1) % 3 + 1
		for _, sg in { -1, 1 } do
			table.insert(list, { n = ax[i] * sg, c = cf.Position + ax[i] * (sg * half[i]), u = ax[j], v = ax[k], hu = half[j], hv = half[k] })
		end
	end
	return list
end
local function rectsOverlap(a: any, b: any): boolean
	local d = b.c - a.c
	for _, axis in { a.u, a.v, b.u, b.v } do
		local ra = math.abs(a.u:Dot(axis)) * a.hu + math.abs(a.v:Dot(axis)) * a.hv
		local rb = math.abs(b.u:Dot(axis)) * b.hu + math.abs(b.v:Dot(axis)) * b.hv
		if math.abs(d:Dot(axis)) >= ra + rb - 0.02 then
			return false
		end
	end
	return true
end
-- faces of a and b in one plane (within `tol`), facing the same way, overlapping: z-fighting
local function sharedFace(a: BasePart, b: BasePart, tol: number): Vector3?
	if a:IsA("Part") and a.Shape ~= Enum.PartType.Block then
		return nil
	end
	if b:IsA("Part") and b.Shape ~= Enum.PartType.Block then
		-- a cylinder joint pad: its flat ends are its X faces, its round side never lies flat on a plate
		local fa = faces(a)
		local cf, s = b.CFrame, b.Size
		for _, sg in { -1, 1 } do
			local n = cf.RightVector * sg
			local c = cf.Position + n * (s.X / 2)
			for _, f in fa do
				if f.n:Dot(n) > 0.999 and math.abs((c - f.c):Dot(f.n)) < tol and (c - f.c).Magnitude < f.hu + f.hv + s.Y / 2 then
					return c
				end
			end
		end
		return nil
	end
	for _, fa in faces(a) do
		for _, fb in faces(b) do
			if fa.n:Dot(fb.n) > 0.999 and math.abs((fb.c - fa.c):Dot(fa.n)) < tol and rectsOverlap(fa, fb) then
				return fa.c
			end
		end
	end
	return nil
end

-- every map part near a point (own scan: spatial queries and rays skip CanQuery-off parts, which can still be seen)
local function nearParts(centre: Vector3, reach: number, skip: Instance?): { BasePart }
	local list = {}
	for _, d in workspace:GetDescendants() do
		if d:IsA("BasePart") and d ~= workspace.Terrain and not (skip and d:IsDescendantOf(skip)) then
			local r = d.Size.Magnitude / 2
			if (d.Position - centre).Magnitude < reach + r then
				table.insert(list, d)
			end
		end
	end
	return list
end

-- the climb (coasting: AChassis/Arcade's Stick forces only, the engine not counted): the speed at the top of a loop of
-- radius R for v0 at `back` studs before its foot, with or without the pad's push; -1 = stalls on the way up
local function climbModel(): any
	local Shared = ReplicatedStorage:WaitForChild("Shared")
	local DriveConfig = require(Shared:WaitForChild("DriveConfig") :: ModuleScript)
	local Tune = require(Shared:WaitForChild("AChassis"):WaitForChild("Tune") :: ModuleScript)
	local FeatureConfig = require(Shared:WaitForChild("Race"):WaitForChild("FeatureConfig") :: ModuleScript)
	local St = DriveConfig.AChassis.Stick
	local g = if Tune.GravComp > 0 then Tune.GravComp else workspace.Gravity
	return { g = g, s = St.SurfaceGravity, min = St.MinSpeed, add = FeatureConfig.Boost.Add, time = FeatureConfig.Boost.Time }
end
local function topSpeed(M: any, v0: number, R: number, back: number, pad: boolean): number
	local dt = 1 / 480
	local x, v, t, phi = -back, v0, 0, 0
	local acc = M.add / M.time
	while true do
		local push = if pad and t < M.time then acc else 0
		local a
		if x < 0 then
			a = push
			x += v * dt
			if x >= 0 then
				phi = x / R
			end
		else
			a = push * math.cos(phi) - M.s * M.g * math.sin(phi)
			phi += v * dt / R
			if phi >= math.pi then
				return v
			end
		end
		v += a * dt
		t += dt
		if v <= 0 then
			return -1
		end
	end
end
local function needed(M: any, R: number, back: number): number
	local lo, hi = 0, 250
	for _ = 1, 40 do
		local mid = (lo + hi) / 2
		if topSpeed(M, mid, R, back, true) >= M.min then
			hi = mid
		else
			lo = mid
		end
	end
	return hi
end

local function checkPad(p: any, m: Model, own: Instance, rp: RaycastParams, M: any)
	local spec = p.spec
	local plate = m:FindFirstChild("BoostPad") :: BasePart?
	local parts = partsOf(m)
	local back = spec.gap + spec.len
	say(string.format("%s: pad %d x %d, centre (%s, %s, %s), arrow (%s, %s), front edge %d before the loop's foot (foot found %s from the recorded one, %s deg); %d parts",
		spec.key, spec.w, spec.len, f2(p.cf.X), f2(p.y), f2(p.cf.Z), f2(p.look.X), f2(p.look.Z), spec.gap, f2(p.moved), f2(p.turned), #parts))
	if not plate then
		bad("no BoostPad plate")
		return
	end
	-- the pieces: race pad look and flags
	local chev = 0
	for _, q in parts do
		if q.Name == "Chevron" then
			chev += 1
		end
		if q.CanCollide or q.CanQuery or q.CanTouch or q.CastShadow or not q.Anchored then
			bad(q.Name .. " has collision / queries / touches / shadow on or isn't anchored")
		end
		if q.TopSurface ~= Enum.SurfaceType.Smooth or q.BottomSurface ~= Enum.SurfaceType.Smooth then
			bad(q.Name .. " has a studded surface")
		end
	end
	if chev ~= 6 or not CollectionService:HasTag(plate, "RaceBoost") or plate:GetAttribute("MaxAngle") ~= MAX_ANGLE then
		bad(string.format("pad pieces: %d chevrons, RaceBoost %s, MaxAngle %s", chev, tostring(CollectionService:HasTag(plate, "RaceBoost")), tostring(plate:GetAttribute("MaxAngle"))))
	end
	if (plate.CFrame.LookVector - p.look).Magnitude > 1e-3 then
		bad("the plate's arrow isn't the loop's travel")
	end
	-- 1. on the surface: rays over the whole footprint every stud (and its edges), then 1 stud outside its long sides
	local cf = p.cf
	local n, off, ylo, yhi, nmin = 0, 0, math.huge, -math.huge, 1
	local hw, hl = spec.w / 2, spec.len / 2
	local xs, zs = {}, {}
	for x = -hw, hw, 1 do
		table.insert(xs, math.clamp(x, -hw + 0.05, hw - 0.05))
	end
	for z = -hl, hl, 1 do
		table.insert(zs, math.clamp(z, -hl + 0.05, hl - 0.05))
	end
	for _, x in xs do
		for _, z in zs do
			local hit = down(cf * V3(x, 0, z), rp)
			n += 1
			if not hit or hit.Instance:GetFullName() ~= spec.surface then
				off += 1
			else
				ylo, yhi = math.min(ylo, hit.Position.Y), math.max(yhi, hit.Position.Y)
				nmin = math.min(nmin, hit.Normal.Y)
			end
		end
	end
	local side = 0
	for _, z in zs do
		for _, x in { -hw - 1, hw + 1 } do
			local hit = down(cf * V3(x, 0, z), rp)
			if not hit or hit.Instance:GetFullName() ~= spec.surface then
				side += 1
			end
		end
	end
	local plateBottom = (plate.CFrame * V3(0, -plate.Size.Y / 2, 0)).Y
	say(string.format("  surface: %d rays, %d off %s; surface y %s .. %s (normal Y >= %s); the plate %s .. %s over it; 1 stud outside its sides %d of %d rays off it",
		n, off, spec.surface, f2(ylo), f2(yhi), string.format("%.4f", nmin), string.format("%.3f", plateBottom - yhi), string.format("%.3f", plateBottom + plate.Size.Y - ylo), side, 2 * #zs))
	if off > 0 or yhi - ylo > 0.01 or nmin < 0.9999 or side > 0 then
		bad("not flat on " .. spec.surface .. " across the whole footprint")
	end
	-- 2. inside the lane
	local margin = (spec.lane - spec.w) / 2
	say(string.format("  lane: %d wide, the pad %d wide in its middle: %s studs of lane each side", spec.lane, spec.w, f2(margin)))
	if margin < 3 then
		bad("too close to the lane's edge")
	end
	-- 3. what else is there (own scan, CanQuery-off parts included)
	local near = nearParts(cf.Position, math.max(spec.w, spec.len) / 2 + spec.gap + 20, own)
	local shared, inside, inWay, zones = {}, {}, {}, {}
	local clearCf = cf * CFrame.new(0, (0.14 + CLEAR_H) / 2, 0)
	local clearSize = V3(spec.w, CLEAR_H - 0.14, spec.len)
	local pathCf = CFrame.lookAt(p.foot - p.look * (spec.gap / 2) + UP * ((0.14 + CLEAR_H) / 2), p.foot - p.look * (spec.gap / 2) + UP * ((0.14 + CLEAR_H) / 2) + p.look)
	local pathSize = V3(spec.w, CLEAR_H - 0.14, spec.gap)
	for _, q in near do
		-- an invisible, non-solid part (a stunt gate's counting box) draws nothing and stops nothing: only counted below
		local seen = q.Transparency < 1 or q.CanCollide
		for _, mine in parts do
			if not seen then
				break
			end
			local at = sharedFace(mine, q, 0.02)
			if at then
				table.insert(shared, string.format("%s / %s (%s, %s, %s)", mine.Name, q:GetFullName(), f2(at.X), f2(at.Y), f2(at.Z)))
			end
			if boxesMeet(mine.CFrame, mine.Size, q.CFrame, q.Size, 0.001) then
				table.insert(inside, mine.Name .. " in " .. q:GetFullName())
			end
		end
		local hitsClear = boxesMeet(clearCf, clearSize, q.CFrame, q.Size, 0.001) or boxesMeet(pathCf, pathSize, q.CFrame, q.Size, 0.001)
		if hitsClear then
			if q.CanCollide or q.Transparency < 1 then
				table.insert(inWay, string.format("%s (%s, %s, %s)", q:GetFullName(), f2(q.Position.X), f2(q.Position.Y), f2(q.Position.Z)))
			else
				table.insert(zones, q:GetFullName())
			end
		end
	end
	local function list(label: string, rows: { string }, isProblem: boolean)
		if #rows == 0 then
			say("  " .. label .. ": none")
		else
			local s = string.format("  %s: %d: %s", label, #rows, table.concat(rows, "; ", 1, math.min(#rows, 6)))
			if isProblem then
				bad(s)
			else
				say(s)
			end
		end
	end
	list("faces in one plane with a map part (z-fighting, within 0.02)", shared, true)
	list("pad pieces inside a map part", inside, true)
	list(string.format("solid or visible parts over the pad or between it and the loop (up to %d over the surface)", CLEAR_H), inWay, true)
	list("invisible non-solid zones there (stunt gates: count only)", zones, false)
	-- own pieces: every chevron's top 0.08 over the plate's top (the race pad's own build since 2026-11-07; under 0.04 they
	-- z-fight: map/overlaps.lua's MinSep 0.03) and its bottom inside the plate (none floats); each chevron's two arms meet
	-- at its tip in one plane (same colour SmoothPlastic, as on every race pad)
	local plateTop = (plate.CFrame * V3(0, plate.Size.Y / 2, 0)).Y
	local gapLo, gapHi, bottomHi = math.huge, -math.huge, -math.huge
	for _, q in parts do
		if q.Name == "Chevron" then
			local up = plate.CFrame.UpVector
			local c = (q.CFrame.Position - plate.CFrame.Position):Dot(up) - plate.Size.Y / 2
			local half = 0
			for _, ax in { { q.CFrame.RightVector, q.Size.X }, { q.CFrame.UpVector, q.Size.Y }, { q.CFrame.LookVector, q.Size.Z } } do
				local d = math.abs(ax[1]:Dot(up))
				if d > 0.9 then
					half = ax[2] / 2
				end
			end
			gapLo = math.min(gapLo, c + half)
			gapHi = math.max(gapHi, c + half)
			bottomHi = math.max(bottomHi, c - half)
		end
	end
	local own = string.format("  own pieces: chevron tops %s .. %s over the plate's top, their bottoms at most %s from it", string.format("%.3f", gapLo), string.format("%.3f", gapHi), string.format("%.3f", bottomHi))
	if gapLo < 0.04 or bottomHi > 0 then
		bad(own .. " (want 0.04+ and inside the plate)")
	else
		say(own)
	end
	local _ = plateTop
	-- 4. the climb
	if M then
		local plain = math.sqrt(M.min * M.min + 2 * M.s * M.g * 2 * spec.r)
		local withPad = needed(M, spec.r, back)
		say(string.format("  climb (coasting, engine not counted; along-surface gravity %s x %s, let go under %s on the overhang): round from %s studs/s at the loop's foot without a pad; with it from %s at the pad's back edge (%d before the foot); e.g. 40 there: %s at the top with the pad, %s without",
			f2(M.s), f2(M.g), f2(M.min), f2(plain), f2(withPad), back, f2(topSpeed(M, 40, spec.r, back, true)), f2(topSpeed(M, 40, spec.r, back, false))))
	end
end

---------------------------------------------------------------------------------------------------------------------
-- races: the six city tracks through the loops, built out of the world, against the pads
---------------------------------------------------------------------------------------------------------------------
local function raceCheck(pads: Instance)
	local Shared = ReplicatedStorage:WaitForChild("Shared")
	local race = Shared:WaitForChild("Race")
	local TrackKit = require(race:WaitForChild("TrackKit") :: ModuleScript)
	local Tracks = race:WaitForChild("Tracks")
	local mine = partsOf(pads)
	for _, id in RACES do
		local mod = Tracks:FindFirstChild(id)
		if not mod then
			bad("no race track " .. id)
			continue
		end
		local track = require(mod :: ModuleScript)
		local holder = Instance.new("Folder")
		local ok, res = pcall(TrackKit.build, track, holder)
		if not ok then
			bad(id .. ": TrackKit.build failed: " .. tostring(res))
			holder:Destroy()
			continue
		end
		local rparts = partsOf(holder)
		local meets, shared, zones = {}, {}, {}
		local near = {}
		for _, q in rparts do
			local seen = q.Transparency < 1 or q.CanCollide
			for _, pp in mine do
				if (q.Position - pp.Position).Magnitude < q.Size.Magnitude / 2 + pp.Size.Magnitude / 2 then
					if boxesMeet(pp.CFrame, pp.Size, q.CFrame, q.Size, 0.001) then
						table.insert(if seen then meets else zones, string.format("%s.%s / %s", pp.Parent and pp.Parent.Name or "?", pp.Name, q.Name))
					end
					if seen and sharedFace(pp, q, 0.02) then
						table.insert(shared, string.format("%s.%s / %s", pp.Parent and pp.Parent.Name or "?", pp.Name, q.Name))
					end
				end
			end
		end
		if #zones > 0 then
			say(string.format("  %s: invisible zones of its own over a loop pad (count only): %s", id, table.concat(zones, "; ", 1, math.min(#zones, 6))))
		end
		-- the track's own boost pads near a loop pad: how far apart along the road
		for _, q in rparts do
			if q.Name == "BoostPad" then
				for _, pm in pads:GetChildren() do
					local pl = pm:FindFirstChild("BoostPad") :: BasePart?
					if pl and (q.Position - pl.Position).Magnitude < 160 then
						local lp = pl.CFrame:PointToObjectSpace(q.Position)
						table.insert(near, string.format("%s: its pad %s studs behind ours (centre to centre, %s to the side)", pm.Name, f2(lp.Z), f2(lp.X)))
					end
				end
			end
		end
		say(string.format("%s: %d parts built; meeting a loop pad: %d; faces in one plane with a loop pad: %d%s", id, #rparts, #meets, #shared, if #near > 0 then "; the race's own pad near: " .. table.concat(near, "; ") else ""))
		if #meets > 0 then
			bad(id .. ": " .. table.concat(meets, "; ", 1, math.min(#meets, 6)))
		end
		if #shared > 0 then
			bad(id .. " shared faces: " .. table.concat(shared, "; ", 1, math.min(#shared, 6)))
		end
		holder:Destroy()
	end
end

---------------------------------------------------------------------------------------------------------------------
-- modes
---------------------------------------------------------------------------------------------------------------------
local function planAll(rp: RaycastParams): { any }
	local plans = {}
	for _, spec in SPECS do
		local p, why = plan(spec, rp)
		if p then
			table.insert(plans, p)
		else
			bad(spec.key .. ": NOT BUILT, " .. tostring(why))
		end
	end
	return plans
end

return function(mode: string?): string
	mode = mode or "dry"
	table.clear(out)
	problems = 0
	assert(game.PlaceId == PLACE_ID, "loopboosts.lua refused: not the main place (PlaceId " .. tostring(game.PlaceId) .. ")")
	assert(not RunService:IsRunning(), "loopboosts.lua refused: run it in edit mode, not in a play test")
	assert(mode == "dry" or mode == "apply" or mode == "undo" or mode == "check" or mode == "races", "mode: dry | apply | undo | check | races")
	local t0 = os.clock()
	say("loopboosts.lua " .. mode)
	local existing = map():FindFirstChild(NAME)
	if mode == "undo" then
		CHS:SetWaypoint("Before loop boosts undo")
		local n = 0
		if existing then
			n = #partsOf(existing)
			existing:Destroy()
		end
		CHS:SetWaypoint("Loop boosts undo")
		say(string.format("removed Map.%s (%d parts)", NAME, n))
	elseif mode == "races" then
		if existing then
			raceCheck(existing)
		else
			-- not built yet: against the pads "apply" would build (out of the world)
			local holder = Instance.new("Folder")
			holder.Name = NAME
			for _, p in planAll(rayParams({})) do
				build(holder, p)
			end
			say("Map." .. NAME .. " is not built: checking the pads it would build")
			raceCheck(holder)
			holder:Destroy()
		end
	else
		local M = climbModel()
		if mode == "check" then
			if not existing then
				bad("Map." .. NAME .. " is not built")
			else
				local rp = rayParams({ existing })
				local plans = planAll(rp)
				for _, p in plans do
					local m = existing:FindFirstChild(p.spec.key)
					if not m then
						bad(p.spec.key .. ": pad missing")
						continue
					end
					-- the built pad = what the builder would build now
					local fresh = Instance.new("Folder")
					local f = build(fresh, p)
					local a, b = partsOf(m :: Model), partsOf(f)
					local same = #a == #b
					if same then
						for i = 1, #a do
							if (a[i].Position - b[i].Position).Magnitude > 1e-3 or (a[i].Size - b[i].Size).Magnitude > 1e-3 or a[i].Color ~= b[i].Color or a[i].Material ~= b[i].Material then
								same = false
							end
						end
					end
					fresh:Destroy()
					if not same then
						bad(p.spec.key .. ": the built pad differs from a fresh build (rerun apply)")
					end
					checkPad(p, m :: Model, existing, rp, M)
				end
				local extra = {}
				for _, c in existing:GetChildren() do
					local known = false
					for _, spec in SPECS do
						known = known or spec.key == c.Name
					end
					if not known then
						table.insert(extra, c.Name)
					end
				end
				if #extra > 0 then
					bad("unknown children in Map." .. NAME .. ": " .. table.concat(extra, ", "))
				end
			end
		elseif mode == "dry" then
			local holder = Instance.new("Folder")
			holder.Name = NAME
			local rp = rayParams(if existing then { existing } else {})
			local plans = planAll(rp)
			for _, p in plans do
				local m = build(holder, p)
				checkPad(p, m, holder, rp, M)
			end
			say(string.format("would build (nothing changed%s): %d pads, %d parts", if existing then "; Map." .. NAME .. " exists and would be rebuilt" else "", #holder:GetChildren(), #partsOf(holder)))
			holder:Destroy()
		else -- apply
			local rp = rayParams(if existing then { existing } else {})
			local plans = planAll(rp)
			CHS:SetWaypoint("Before loop boosts")
			local removed = 0
			if existing then
				removed = #partsOf(existing)
				existing:Destroy()
			end
			local holder = Instance.new("Folder")
			holder.Name = NAME
			for _, p in plans do
				build(holder, p)
			end
			holder.Parent = map()
			CHS:SetWaypoint("Loop boosts")
			say(string.format("built Map.%s: %d pads, %d parts (%d removed first)", NAME, #holder:GetChildren(), #partsOf(holder), removed))
			local rp2 = rayParams({ holder })
			for _, p in plans do
				checkPad(p, holder:FindFirstChild(p.spec.key) :: Model, holder, rp2, M)
			end
		end
	end
	say(string.format("%d problems (%.2fs)", problems, os.clock() - t0))
	return table.concat(out, "\n")
end
