--!nonstrict
-- AChassis/WallRide (owning client): drive up and along building walls (2026-10-23, user:
-- "make it so the car can drive sideways on buildings too"; round 2 the same day: "make it so
-- you can climb buildings not only when you drive into them - > but also flying into them.
-- make it so you can climb them driving from an angle too not just directly"). Numbers:
-- DriveConfig.AChassis.BuildingRide (.Air for flying in); faces: AChassis/WallFaces
-- ("RideWall" buildings).
-- A building meets the street at a hard 90 degree corner and its facade is lumpy (window
-- frames, cornices, recesses), so the car can't drive onto it as it is. When the car, on the
-- ground at EntrySpeed or faster, heads into a rideable face (at least MinIn of its speed
-- into it, up to MaxAngle off head-on) and will reach it within LeadTime, this client lays,
-- for this car only (AChassis/Assist): a quarter-pipe from the street up the face (Segments
-- flat strips, like the highway walls' R 22 pipes) and a flat wall on the face's ride plane up
-- to its ride top. Both count as Stick surfaces for AChassis/Arcade, so from there it is the
-- existing wall ride: surface gravity, grace while a surface is in reach, letting go when too
-- slow, the camera swivelling with the car, air tilt after leaving.
-- The pipe's radius is Radius x cos(approach)^2 (at least RadiusSide): along the car's own path
-- its curve is then as gentle as head-on's (the nose clears the wall), while a glancing car
-- rolls onto the wall in a few car lengths instead of skating along a wide pipe. It is never
-- lower than where the facade is solid (a recessed shopfront / arcade: the car would ride in
-- the air in front of it). A glancing car reaches the pipe well before the face (the wheels
-- nearest the face first): the pipe reaches back past the face's end on that side as far as
-- needed (Extend at most; only the tyres touch it), the wall stays on the face, and the wheels
-- must meet the wall inside the face. Below GuardAngle off the wall (cruising along a street
-- of buildings) nothing is laid while the player steers or the car turns away from the face.
-- Head-on the car climbs; glancing it rides along (the pipe carries it up with only
-- FilletSurfaceGravity of the downhill pull); steering down brings it back to the street
-- through the same pipe; off a corner it is in the air; over the top (still climbing) it
-- keeps at most LipUp of its climb and gets LipIn towards the building, so it lands on the
-- roof (the climb on a Stick wall is fast: it would otherwise fly ~50 studs up and slam
-- down). Slower than EntrySpeed nothing is laid: hitting a building stays a normal bump /
-- crash. Police never get any of this (it only ever exists on the driver's own client).
-- AIRBORNE (a jump, or FLY) heading into a rideable face (Air.MinIn+ into it): the same helpers
-- are laid (a head-on pipe at the face's foot, so riding back down meets the street smoothly)
-- and the car ROLLS onto the face (a.attach, flown by Arcade): AirAssist turns it from how it
-- flies to wheels-on-the-surface (most of the turn early, so the nose clears the facade), its
-- speed into the face turns uphill on the way (same speed, no drop: gravity is held off), and it
-- touches at SoftIn, nose along where it is going (up the wall head-on, along it glancing).
-- The flight ends there (a.endFly: DriveController ends the FLY meter and ignores the held key
-- until it is let go). Low down (the pipe's foot) the car just comes down onto the pipe.
-- The pipe is only laid where it doesn't cut into a tyre (else a tighter one, down to
-- MinRadius, or none; the body box passes through it). It is cleared once the car hasn't
-- touched it for KeepAfter s (or turned away before reaching it).
-- TERRAIN BANKS (2026-10-24, user: "the object im against make sure i can climb up it with car"
-- / "make sure i dont start climbing like sidwalks just these weird structures"): a steep
-- Terrain bank ahead (BuildingRide.Terrain) is measured into a face on the spot
-- (WallFaces.terrainFace) and gets exactly the same entries, pipe, wall, lip and lifetime.
-- ANY WALL (2026-11-03, user: "this wall the player should be able to climb too", "make it so car can
-- climb up buildings even with things sticking out. So buildings that arent flat you need to make it so
-- it can climb them regardless"): the same trigger finds a wall of parts where no stored face took the
-- car (WallFaces.wallFace, BuildingRide.Walls), so there is no list of what can be climbed any more; a
-- stepped tower is climbed a storey at a time. WHAT STICKS OUT (BuildingRide.Phase, phaseStep): riding a
-- wall, what stands in front of it near the car stops colliding on this client while it is near.
--
-- API: WallRide.new() -> W ; WallRide.reset(W) ; WallRide.release(W)
--      WallRide.step(W, a, input?) -> kick?   entry + lifetime (a = the Arcade state, after its
--         probes); kick = a velocity change for the whole car (the lip over the top)
--      WallRide.attachTarget(at, vel, D) -> CFrame   the roll's orientation now (Arcade)
--      WallRide.faces(inst) -> { worldFace }? (cached; for tests)
--      WallRide.debug -> { opened, attached, lastWhy, last, lastAttach }

local CollectionService = game:GetService("CollectionService")

local cfgAll = require(script.Parent.Parent:WaitForChild("DriveConfig"))
local B = cfgAll.AChassis.BuildingRide
local AIR = B.Air
local Assist = require(script.Parent:WaitForChild("Assist"))
local WallFaces = require(script.Parent:WaitForChild("WallFaces"))

local WallRide = {}
local Y = Vector3.yAxis
WallRide.debug = { opened = 0, attached = 0, lastWhy = "", analysed = 0 }

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude < 1e-4 then Vector3.new(0, 0, -1) else f.Unit
end

-- Face cache, per tagged building (shared by every car on this client). Plain table keyed by
-- the instance, cleaned when the tag goes away (never a weak-keyed table of Instances).
local cache = {} -- [Instance] = { faces = {...}?, pivot = CFrame, centre = Vector3, radius = number, busy = bool }
local tagged = {} -- [Instance] = true
local watching = false
local analysing = false

local function watch()
	if watching then
		return
	end
	watching = true
	for _, inst in CollectionService:GetTagged(B.Tag) do
		tagged[inst] = true
	end
	CollectionService:GetInstanceAddedSignal(B.Tag):Connect(function(inst)
		tagged[inst] = true
	end)
	CollectionService:GetInstanceRemovedSignal(B.Tag):Connect(function(inst)
		tagged[inst] = nil
		cache[inst] = nil
	end)
end

local function sameSpot(a: CFrame, b: CFrame): boolean
	return (a.Position - b.Position).Magnitude < 0.05 and a.LookVector:Dot(b.LookVector) > 0.9999
end

-- Rough centre / radius of a building from its faces (for the nearby check).
local function bounds(faces)
	local sum, n = Vector3.zero, 0
	for _, f in faces do
		sum += f.P
		n += 1
	end
	if n == 0 then
		return Vector3.zero, 0
	end
	local c = sum / n
	local r = 0
	for _, f in faces do
		r = math.max(r, (f.P - c).Magnitude + f.hw)
	end
	return c, r
end

-- Faces of a building in world space: from its RideFaces attribute, else analysed here once
-- (in a background thread, yielding; nil until done).
function WallRide.faces(inst: Instance)
	local e = cache[inst]
	local pivot = WallFaces.pivot(inst)
	if e and e.faces and sameSpot(e.pivot, pivot) then
		return e.faces, e
	end
	if e and e.busy then
		return nil, e
	end
	local faces = WallFaces.decode(inst)
	if faces then
		local c, r = bounds(faces)
		e = { faces = faces, pivot = pivot, centre = c, radius = r }
		cache[inst] = e
		return faces, e
	end
	-- no stored analysis (a rebuilt map without build/map/ridewalls.lua): do it here, one
	-- building at a time
	if analysing then
		return nil, e
	end
	analysing = true
	e = { busy = true, pivot = pivot }
	cache[inst] = e
	task.spawn(function()
		local ok, res = pcall(WallFaces.analyse, inst, B, { yieldEvery = 96, step = B.ScanStep * 1.5 })
		local list = if ok and res then WallFaces.decode(inst, WallFaces.encode(res)) else nil
		WallRide.debug.analysed += 1
		analysing = false
		if cache[inst] == e then
			local c, r = bounds(list or {})
			cache[inst] = { faces = list or {}, pivot = pivot, centre = c, radius = r }
		end
	end)
	return nil, e
end

function WallRide.new()
	watch()
	return { near = {}, nearAt = -math.huge, phased = {}, phaseAt = 0 }
end

-- Everything passed through collides again (the car is gone, or somewhere else).
function WallRide.release(W)
	for part in W.phased do
		W.phased[part] = nil
		if part.Parent then
			part.CanCollide = true
		end
	end
end

function WallRide.reset(W)
	W.nearAt = -math.huge
	WallRide.release(W)
end

-- The car's lowest tyre contact (its street level).
local function groundY(a): number
	local y = math.huge
	local r = a.tune.Rig.WheelRadius
	for _, w in a.wheels do
		local hit = a.wheelHits and a.wheelHits[w]
		y = math.min(y, if hit then hit.Position.Y else w.Position.Y - r)
	end
	return y
end

-- The tyres must be outside the pipe when it is laid (only they touch it; the body passes
-- through): wheel centres with the tyre radius.
local function carPoints(a)
	local pts = {}
	for _, w in a.wheels do
		table.insert(pts, { w.Position, a.tune.Rig.WheelRadius - 0.04 })
	end
	return pts
end

-- The largest pipe radius (<= want) that leaves every car point in the open; the pipe runs
-- from sLo to sHi along the face.
local function fitRadius(a, face, yBase: number, want: number, sLo: number, sHi: number): number
	local pts = carPoints(a)
	local R = want
	for _ = 1, 4 do
		local ok = true
		for _, pr in pts do
			local x = pr[1]
			local rel = x - face.P
			local d = rel:Dot(face.n) -- in front of the ride plane
			local s = rel:Dot(face.t)
			if d < R and s > sLo - 1 and s < sHi + 1 then
				-- inside the pipe's corner square: must be within the open part of the circle
				local dx = R - d
				local dy = (yBase + R) - x.Y
				if dy > 0 and math.sqrt(dx * dx + dy * dy) > R - pr[2] then
					ok = false
					R = math.min(R, d - pr[2] - B.Clearance)
				end
			end
		end
		if ok then
			return R
		end
	end
	return -1
end

-- How high above the face's base the facade is solid (within MaxGap of the ride plane on at
-- least RowCover of a row, and every row above it up to the analysed band): a recessed
-- shopfront or arcade under it would leave the car riding in the air in front of it. A few
-- rays, once per face on this client (cached on the face).
local SOLID_ROWS = { 2, 4.5, 7, 9.5, 12, 14.5, 17, 19.5 }
local SOLID_COLS = { -0.8, -0.4, 0, 0.4, 0.8 }
local solidParams = RaycastParams.new()
solidParams.FilterType = Enum.RaycastFilterType.Include
solidParams.RespectCanCollide = true
local function solidFrom(face): number
	if face.solid then
		return face.solid
	end
	local H = face.yTop - face.yBot
	local from = math.min(SOLID_ROWS[#SOLID_ROWS] + 0.5, H)
	if not face.inst or not face.inst.Parent then
		return from
	end
	solidParams.FilterDescendantsInstances = { face.inst }
	for i = #SOLID_ROWS, 1, -1 do
		local h = SOLID_ROWS[i]
		if h > H - 1 then
			continue -- above the face's ride top
		end
		local near = 0
		for _, k in SOLID_COLS do
			local o = face.P + face.t * (face.hw * k) + Y * h + face.n * 3
			local res = workspace:Raycast(o, -face.n * (3 + B.MaxGap), solidParams)
			if res then
				near += 1
			end
		end
		if near / #SOLID_COLS < B.RowCover then
			break
		end
		from = h
	end
	face.solid = from
	return from
end

-- Lay the helpers: the quarter-pipe from sLo to sHi along the face (it may reach past the
-- face's end on a glancing car's side) and the flat wall on the face itself.
local function open(W, a, face, R: number, yBase: number, sLo: number, sHi: number)
	-- (a stored ride can stop well below where its wall goes on)
	if not face.terrain and B.Walls and B.Walls.Enabled then
		WallFaces.extendTop(face, B.Walls)
	end
	local as = a.assist
	local n, t = face.n, face.t
	-- (a hair in front of the ride plane: on a flat wall the helper and the real wall would
	-- otherwise be the same surface)
	local P0 = Vector3.new(face.P.X, yBase, face.P.Z) + n * 0.06
	local A = P0 + t * ((sLo + sHi) / 2) + n * R + Y * R -- the pipe's axis (along t)
	local width = sHi - sLo
	local parts = {}
	local N = B.Segments
	for i = 0, N - 1 do
		local th0, th1 = (i / N) * math.pi / 2, ((i + 1) / N) * math.pi / 2
		local q0 = A - Y * (R * math.cos(th0)) - n * (R * math.sin(th0))
		local q1 = A - Y * (R * math.cos(th1)) - n * (R * math.sin(th1))
		local thm = (th0 + th1) / 2
		local nm = (Y * math.cos(thm) + n * math.sin(thm)).Unit -- the surface's normal (to the axis)
		local chord = q1 - q0
		local centre = (q0 + q1) / 2 - nm * (B.Thickness / 2)
		local p = Assist.part(as, Vector3.new(width, B.Thickness, chord.Magnitude + B.Overlap), CFrame.fromMatrix(centre, t, nm))
		table.insert(parts, p)
	end
	-- the wall: the ride plane from the pipe's top to the face's ride top (the face only)
	local y0, y1 = yBase + R - 0.6, face.yTop
	local wallC = Vector3.new(P0.X, (y0 + y1) / 2, P0.Z) - n * (B.Thickness / 2)
	local wall = Assist.part(as, Vector3.new(face.hw * 2, y1 - y0, B.Thickness), CFrame.fromMatrix(wallC, t, Y))
	wall:SetAttribute("StickGuide", "climb") -- Arcade: a car heading up the face turns on up it
	local data = { face = face, R = R, yBase = yBase, P = P0, sLo = sLo, sHi = sHi }
	local item = Assist.add(as, "wall", parts, data, B.FilletSurfaceGravity)
	-- the flat wall carries the full Stick surface gravity (a separate item, cleared with it)
	local wallItem = Assist.add(as, "wallface", { wall }, data, 1)
	item.data.wallItem = wallItem
	WallRide.debug.opened += 1
	WallRide.debug.last = { face = face, R = R, yBase = yBase, sLo = sLo, sHi = sHi, at = os.clock() }
	return item
end

-- Lifetime: keep while the car touches it (or is still on its way into it). Returns a
-- velocity change when the car has just gone over the top of the wall (the lip).
local function update(W, a): Vector3?
	local as = a.assist
	local now = os.clock()
	local ch = a.chassis
	local pos = ch.Position
	local vel = ch.AssemblyLinearVelocity
	local r = a.tune.Rig.WheelRadius
	local kick = nil
	for _, item in Assist.list(as, "wall") do
		local d = item.data
		local face = d.face
		local wallTouched = if d.wallItem then d.wallItem.touched else -math.huge
		local touched = math.max(item.touched, wallTouched)
		local rel = pos - d.P
		local dist = rel:Dot(face.n)
		local vIn = -vel:Dot(face.n)
		-- over the top, still climbing: keep a little of the climb and carry it onto the roof
		if not d.lipped and now - wallTouched < 0.6 and vel.Y > B.LipMinUp and math.abs(rel:Dot(face.t)) < face.hw + B.LipSpan then
			local lowest = math.huge
			for _, w in a.wheels do
				lowest = math.min(lowest, w.Position.Y - r)
			end
			if lowest > face.yTop + B.LipClear then
				d.lipped = true
				-- (round 2) and not off the roof's side: the speed along the face is trimmed (at
				-- most LipAlongMax) so it comes down within LipEdge of the face's ends
				local s = rel:Dot(face.t)
				local vt = vel:Dot(face.t)
				local lim = face.hw - B.LipEdge
				local land = s + vt * B.LipTime
				local wantT = if land > lim then (lim - s) / B.LipTime elseif land < -lim then (-lim - s) / B.LipTime else vt
				local dT = math.clamp(wantT - vt, -B.LipAlongMax, B.LipAlongMax)
				kick = Y * (math.min(vel.Y, B.LipUp) - vel.Y) + face.n * (-B.LipIn - vel:Dot(face.n)) + face.t * dT
				WallRide.debug.lips = (WallRide.debug.lips or 0) + 1
			end
		end
		local s = rel:Dot(face.t)
		local coming = touched < item.born and vIn >= B.MinIn * 0.5 and dist > 0 and dist < d.R + 80 and s > d.sLo - 15 and s < d.sHi + 15
		local rolling = a.attach ~= nil and a.attach.face == face
		local keep = now - touched < B.KeepAfter or ((coming or rolling) and now - item.born < 4) or now - item.born < 0.25
		if not keep or now - item.born > B.MaxLife and now - touched > 3 then
			if d.wallItem then
				Assist.remove(as, d.wallItem)
			end
			Assist.remove(as, item)
		end
	end
	return kick
end

-- WHAT STICKS OUT (BuildingRide.Phase): a ledge, a cornice, a sign, a stoop, a wing a few studs out. The car rides
-- the helper wall, so what is in front of that wall is all that can stop it: near the car and along the face, it
-- stops colliding, on this client only (the car's physics are its own), until the car is past it. What the car is
-- above stays solid: it still lands on a roof, and nothing near the ride changes for anyone else. The wall itself
-- goes only low down, while the nose can reach it on the curve (a slow car's pipe is tight: Nose); higher up it stays
-- solid, or the lip would push the car inside a building whose wall goes on above the ride's top.
local PH = B.Phase
local phaseParams = OverlapParams.new()
phaseParams.FilterType = Enum.RaycastFilterType.Exclude
phaseParams.RespectCanCollide = false
phaseParams.MaxParts = 0

local function phaseFilter()
	local ignore: { Instance } = { workspace.Terrain }
	for _, name in { "Cars", "LocalTraffic", "LocalEffects", "ChaseFx", Assist.FOLDER } do
		local c = workspace:FindFirstChild(name)
		if c then
			table.insert(ignore, c)
		end
	end
	phaseParams.FilterDescendantsInstances = ignore
end

-- May this part go for this ride? -> { top, flush = it is the wall itself }, or false (asked once per part per ride).
local function phaseInfo(d, part: BasePart)
	d.phaseInfo = d.phaseInfo or {}
	local info = d.phaseInfo[part]
	if info == nil then
		info = false
		if not WallFaces.stuntPiece(part) then
			local cf, half = part.CFrame, part.Size / 2
			local function extent(v: Vector3): number
				return math.abs(cf.RightVector:Dot(v)) * half.X + math.abs(cf.UpVector:Dot(v)) * half.Y + math.abs(cf.LookVector:Dot(v)) * half.Z
			end
			local face = d.face
			local rel = cf.Position - d.P
			local out = rel:Dot(face.n) + extent(face.n)
			local s, et = rel:Dot(face.t), extent(face.t)
			local span = face.hw + PH.SpanMargin
			if out > PH.Nose and (out <= PH.MaxOut or extent(Y) * 2 <= PH.Deck) and s + et > -span and s - et < span then
				info = { top = cf.Position.Y + extent(Y), flush = out <= PH.Proud }
			end
		end
		d.phaseInfo[part] = info
	end
	return info
end

local function phaseStep(W, a, now: number)
	local ride = nil
	for _, item in Assist.list(a.assist, "wall") do
		if not ride or item.born > ride.born then
			ride = item
		end
	end
	if (not ride and next(W.phased) == nil) or now < W.phaseAt then
		return
	end
	W.phaseAt = now + PH.Every
	phaseFilter()
	local ch = a.chassis
	local ahead = ch.AssemblyLinearVelocity * PH.Ahead
	local size = Vector3.new(PH.Box + math.abs(ahead.X), PH.Box + math.abs(ahead.Y), PH.Box + math.abs(ahead.Z))
	local inBox = workspace:GetPartBoundsInBox(CFrame.new(ch.Position + ahead / 2), size, phaseParams)
	local lowest = math.huge
	local r = a.tune.Rig.WheelRadius
	for _, w in a.wheels do
		lowest = math.min(lowest, w.Position.Y - r)
	end
	-- (the wall itself only low down: the nose on the curve)
	local low = ride ~= nil and ch.Position.Y < ride.data.yBase + ride.data.R + PH.NoseRoom
	local near = {}
	for _, part in inBox do
		near[part] = true
		if ride and part.CanCollide and not W.phased[part] then
			local info = phaseInfo(ride.data, part)
			if info and info.top > lowest + PH.Over and (low or not info.flush) then
				part.CanCollide = false
				W.phased[part] = true
			end
		end
	end
	-- back to solid: out of the box; the car above it; up past the curve (the wall itself); or the ride over and the
	-- car clear of it
	local touching = nil
	for part in W.phased do
		local keep = near[part] == true
		if keep and ride then
			local info = phaseInfo(ride.data, part)
			keep = info ~= false and info.top > lowest + 0.3 and (low or not info.flush)
		elseif keep then
			if not touching then
				touching = {}
				for _, p in workspace:GetPartBoundsInBox(ch.CFrame, ch.Size + Vector3.new(2, 2, 2), phaseParams) do
					touching[p] = true
				end
			end
			keep = touching[part] == true
		end
		if not keep then
			W.phased[part] = nil
			if part.Parent then
				part.CanCollide = true
			end
		end
	end
end

-- Buildings near enough to matter (refreshed 4x a second).
local function refreshNear(W, pos: Vector3, now: number)
	if now - W.nearAt <= 0.25 then
		return
	end
	W.nearAt = now
	table.clear(W.near)
	for inst in tagged do
		if inst.Parent and (WallFaces.pivot(inst).Position - pos).Magnitude < B.SeeAhead + 220 then
			local faces, e = WallRide.faces(inst)
			if faces and e and (e.centre - pos).Magnitude < e.radius + B.SeeAhead then
				table.insert(W.near, inst)
			end
		end
	end
end

-- Parallel-cruise guard: a shallow approach (c = sin of the angle off the face < sin GuardAngle)
-- while the player steers away from the face, or the car turns away from it.
local function turningAway(a, input, face, c: number): boolean
	if c >= math.sin(B.GuardAngle) then
		return false
	end
	local ch = a.chassis
	local side = flat(ch.CFrame.RightVector):Dot(-face.n) -- > 0: the face is on the car's right
	local steer = (input and input.steer) or 0
	local yawToward = -ch.AssemblyAngularVelocity.Y * side -- rad/s of turn towards the face
	return steer * side < -B.SteerAway or yawToward < -B.YawAway
end

-- One face, on the ground: heading into it fast enough -> lay its pipe and wall (-> true).
-- face.topRoom / face.minRadius override TopRoom / MinRadius (terrain banks).
local function tryGround(W, a, input, face, vh: Vector3, speed: number, pos: Vector3, yBase: number): boolean
	local cosMax = math.cos(if speed < B.SlowBelow then B.SlowAngle else B.MaxAngle)
	local n, t = face.n, face.t
	local vIn = -vh:Dot(n)
	if vIn < B.MinIn or vIn < speed * cosMax then
		return false
	end
	if vh:Dot(a.chassis.CFrame.LookVector) < 0 then
		return false -- (reversing into it)
	end
	local rel = pos - face.P
	local dist = rel:Dot(n)
	if dist <= 0 or dist > B.SeeAhead then
		return false
	end
	WallRide.debug.lastFace = face
	if math.abs(face.yBot - yBase) > B.BaseTolerance then
		WallRide.debug.lastWhy = "base"
		return false
	end
	local c = vIn / speed -- sin of the angle off the face (1 = head-on)
	if turningAway(a, input, face, c) then
		WallRide.debug.lastWhy = "turning away"
		return false
	end
	-- the pipe's radius: Radius x c^2 (its curve along the car's path as gentle as
	-- head-on's), at least RadiusSide, above a recessed ground floor, but never so big
	-- that rolling over it takes longer than RollTime (a glancing car would skate along
	-- the whole face on it), TopRoom of wall left
	local rMin = math.max(B.MinRadiusSide, (face.minRadius or (face.low and B.LowRadius) or B.RideMinRadius) * c * c)
	local want = math.max(B.RadiusSide, B.Radius * c * c, solidFrom(face) + (face.yBot - yBase) + 0.6 - B.SolidTolerance)
	want = math.min(want, math.max(B.RadiusSide, B.RollTime * vIn * 2 / math.pi), face.yTop - yBase - (face.topRoom or (face.low and B.LowTopRoom) or B.TopRoom))
	if want < rMin then
		WallRide.debug.lastWhy = "radius"
		return false
	end
	-- along the face (dir = the way the car travels along it): where its centre and each
	-- wheel will meet the wall's plane, and where each wheel will reach the pipe's foot
	local along = vh:Dot(t) / vIn
	local dir = if along >= 0 then 1 else -1
	local sHit = dir * (rel:Dot(t) + along * dist)
	local lim = face.hw - B.EdgeMargin
	if sHit > lim or sHit < -lim then
		WallRide.debug.lastWhy = "edge"
		return false
	end
	-- rolling over the pipe the car keeps going along the face ((pi/2 - 1) R cot more than
	-- the straight line says) before it is up on the wall; from there it needs ClimbRun
	-- (x cos of the angle off the face) of face to turn up it, or it goes off the end
	local sOn = sHit + (math.pi / 2 - 1) * want * math.abs(along)
	if sOn + B.ClimbRun * math.abs(along) / math.sqrt(1 + along * along) > lim then
		WallRide.debug.lastWhy = "no run"
		return false
	end
	local firstHit, firstIn = math.huge, math.huge
	for _, w in a.wheels do
		local wr = w.Position - face.P
		local dw, sw = wr:Dot(n), dir * wr:Dot(t)
		firstHit = math.min(firstHit, sw + math.abs(along) * dw)
		firstIn = math.min(firstIn, sw + math.abs(along) * math.max(dw - want, 0))
	end
	-- the first wheels to reach the wall must reach it on the face
	if firstHit < -(face.hw - B.WheelMargin) then
		WallRide.debug.lastWhy = "wheels"
		return false
	end
	-- the pipe reaches back past the face's end to where the first wheels run onto it
	local lo = math.min(-face.hw, firstIn - B.ExtendMargin)
	if -face.hw - lo > B.Extend then
		WallRide.debug.lastWhy = "extend"
		return false
	end
	-- not yet: lay it LeadTime before the car's nearest tyre reaches it
	local lead = math.huge
	for _, w in a.wheels do
		lead = math.min(lead, (w.Position - face.P):Dot(n))
	end
	if (lead - want) / vIn > B.LeadTime then
		return false
	end
	local sLo, sHi = if dir > 0 then lo else -face.hw, if dir > 0 then face.hw else -lo
	local R = fitRadius(a, face, yBase, want, sLo, sHi)
	if R < rMin then
		WallRide.debug.lastWhy = "no room"
		return false
	end
	open(W, a, face, R, yBase, sLo, sHi)
	return true
end

-- On the ground: heading into a face fast enough -> lay its pipe and wall (buildings near by,
-- then a terrain bank ahead).
local terrainGround
local function groundEntry(W, a, input, busy, now: number)
	local ch = a.chassis
	local vel = ch.AssemblyLinearVelocity
	local vh = Vector3.new(vel.X, 0, vel.Z)
	local speed = vh.Magnitude
	if speed < B.EntrySpeed or ch.CFrame.UpVector.Y < 0.8 then
		return
	end
	local pos = ch.Position
	local yBase = groundY(a)
	for _, inst in W.near do
		local faces = WallRide.faces(inst)
		if faces then
			for _, face in faces do
				if not busy[face] and tryGround(W, a, input, face, vh, speed, pos, yBase) then
					return
				end
			end
		end
	end
	terrainGround(W, a, input, busy, vh, speed, pos, yBase, now)
end

-- Where the car's centre, going straight on (p + v tau), first touches a face's helpers offset
-- by its ride height: the flat wall above the pipe, or the quarter-pipe (axis along the face R
-- out and R up from its base line, at yBase). -> tau, the point on the surface, the surface
-- normal N (towards the open side), its uphill direction u; nil when moving away from it or
-- coming down on the street in front of the pipe first.
local function contactAhead(p: Vector3, v: Vector3, face, yBase: number, R: number, ride: number)
	local n = face.n
	local P0 = Vector3.new(face.P.X, yBase, face.P.Z) + n * 0.06
	local A = P0 + n * R + Y * R
	local rel = p - A
	local x0, y0 = rel:Dot(n), rel.Y
	local wx, wy = v:Dot(n), v.Y
	if wx > -1e-3 then
		return nil
	end
	-- the flat wall: x = -R + ride, above the pipe's axis
	local tw = (-R + ride - x0) / wx
	if tw > 0 and y0 + wy * tw >= 0 then
		return tw, p + v * tw - n * ride, n, Y
	elseif tw <= 0 and y0 >= 0 then
		return nil -- already at the wall
	end
	-- the pipe: where the path leaves the circle (radius R - ride round the axis) in the
	-- quarter between the street and the wall
	local rho = R - ride
	local qa = wx * wx + wy * wy
	local qb = 2 * (x0 * wx + y0 * wy)
	local qc = x0 * x0 + y0 * y0 - rho * rho
	local disc = qb * qb - 4 * qa * qc
	if disc < 0 then
		return nil
	end
	local tp = (-qb + math.sqrt(disc)) / (2 * qa)
	if tp <= 0 then
		return nil
	end
	local xe, ye = x0 + wx * tp, y0 + wy * tp
	if xe > 1e-3 or ye > 1e-3 then
		return nil -- over the street in front of the pipe (it lands first)
	end
	local radial = (n * xe + Y * ye) / rho -- from the axis out to the surface
	local N = -radial
	local u = n * (-N.Y) + Y * N:Dot(n)
	return tp, p + v * tp + radial * ride, N, u
end

-- Where the roll will touch, recomputed every frame from the car's path now (the real
-- quarter-pipe / wall shape: the pipe is concave, so a fixed tangent plane comes too late, and
-- the path bends up as the roll turns the speed uphill): D = studs to go along the surface
-- normal N there, u = its uphill direction. Not heading into it any more: the surface nearest
-- the car instead.
function WallRide.attachSurface(at, pos: Vector3, vel: Vector3?): (number, Vector3, Vector3)
	if vel then
		local tau, _, N, u = contactAhead(pos, vel, at.face, at.yBase, at.R, at.ride)
		if tau then
			return math.max(-vel:Dot(N) * tau, 0), N, u
		end
	end
	local n, R = at.n, at.R
	local rel = pos - at.A
	local x, y = rel:Dot(n), rel.Y
	if y >= 0 then
		return x + R - at.ride, n, Y -- the flat wall
	end
	if x > 0 then
		return y + R - at.ride, Y, -n -- over the street in front of the pipe's foot
	end
	local rho = math.sqrt(x * x + y * y)
	local radial = (n * x + Y * y) / math.max(rho, 1e-3)
	local N = -radial
	return R - rho - at.ride, N, n * (-N.Y) + Y * N:Dot(n)
end

-- The car's orientation at the end of the roll: up = the surface normal, nose along where it
-- will be going (its speed along the surface, plus what the roll turns uphill).
local function attachFinal(at, vel: Vector3): CFrame
	local N, u = at.N, at.u
	local vN = -vel:Dot(N)
	local fwd = vel + N * vN + u * math.max(vN - at.soft, 0)
	fwd -= N * fwd:Dot(N)
	if fwd.Magnitude < 5 then
		fwd = u
	end
	return CFrame.lookAt(Vector3.zero, fwd.Unit, N)
end

-- The roll's orientation now, D = studs still to go to the touch: most of the turn early
-- (ease-out), so a nose pointing at the facade swings up and clear of it first.
function WallRide.attachTarget(at, vel: Vector3, D: number): CFrame
	local f = math.clamp(1 - D / at.D0, 0, 1)
	local k = 1 - (1 - f) * (1 - f)
	return at.rot0:Lerp(attachFinal(at, vel), k)
end

-- One face, in the air: heading into it -> lay its helpers (item = the ones it already has)
-- and roll the car onto it (-> true once done).
local function tryAir(W, a, input, item, now: number, face, x): boolean
	local cf, pos, vel, hs, ride, half = x.cf, x.pos, x.vel, x.hs, x.ride, x.half
	local cosMax = math.cos(if a.flying then AIR.FlyMaxAngle else AIR.MaxAngle)
	local n, t = face.n, face.t
	local vIn = -vel:Dot(n)
	if vIn < AIR.MinIn or vIn < hs * cosMax then
		return false
	end
	local rel = pos - face.P
	local dist = rel:Dot(n)
	if dist <= 0 or dist > AIR.SeeAhead then
		return false
	end
	if turningAway(a, input, face, vIn / math.max(hs, 1e-3)) then
		WallRide.debug.lastWhy = "air: turning away"
		return false
	end
	-- the helpers it gets (or already has): a head-on pipe at the face's foot + the wall
	local yBase = if item then item.data.yBase else face.yBot
	local R = if item then item.data.R else math.min(B.Radius, face.yTop - face.yBot - (face.topRoom or (face.low and B.LowTopRoom) or B.TopRoom))
	if R < B.MinRadiusSide then
		return false
	end
	local tau, q, N, u = contactAhead(pos, vel, face, yBase, R, ride)
	if not tau then
		return false
	end
	local vN = -vel:Dot(N)
	if vN <= 1 then
		return false
	end
	local D0 = vN * tau -- studs to go along N
	local soft = math.min(AIR.SoftIn, vN)
	local T = 2 * D0 / (vN + soft)
	-- where it will really touch: on the way the roll turns its speed into the face uphill
	local q2 = q + (vel + N * vN) * (T - tau) + u * ((vN - soft) * T / 2)
	local s2 = (q2 - face.P):Dot(t)
	-- and room on the face to turn up it after the touch (ClimbRun along where it goes)
	local fwd = vel + N * vN + u * (vN - soft)
	local frac = if fwd.Magnitude > 1e-3 then fwd:Dot(t) / fwd.Magnitude else 0
	if math.abs(s2 + B.ClimbRun * frac) > face.hw - B.EdgeMargin or math.abs(s2) > face.hw - B.EdgeMargin or q2.Y > face.yTop - AIR.TopRoom then
		return false
	end
	if math.atan2(N:Dot(n), N.Y) < AIR.MinSlope then
		-- low over the pipe's foot: it comes down onto the pipe wheels first (a drive-in)
		if not item and tau <= B.LeadTime + 0.2 then
			local Rf = fitRadius(a, face, yBase, R, -face.hw, face.hw)
			if Rf >= R - 0.5 then
				open(W, a, face, R, yBase, -face.hw, face.hw)
				return true
			end
		end
		return false
	end
	-- the body's reach towards the surface now: the turn needs that much room
	local reach = half.X * math.abs(cf.RightVector:Dot(N)) + ride * math.abs(cf.UpVector:Dot(N)) + half.Z * math.abs(cf.LookVector:Dot(N))
	local need = reach - ride + AIR.Clear
	if D0 > math.max(need + AIR.StartWindow, AIR.Lead * (vN + soft) / 2) then
		return false -- not yet
	end
	if D0 < need then
		WallRide.debug.lastWhy = "air: too close"
		return false
	end
	-- the roll follows the real helper surface (Arcade asks attachSurface every frame)
	local at = { face = face, n = n, R = R, yBase = yBase, ride = ride, soft = soft, rot0 = cf.Rotation }
	at.A = Vector3.new(face.P.X, yBase, face.P.Z) + n * (0.06 + R) + Y * R
	at.D0, at.N, at.u = math.max(D0, 0.5), N, u
	local turn = select(2, cf.Rotation:ToObjectSpace(attachFinal(at, vel)):ToAxisAngle())
	if math.abs(turn) > AIR.MaxTurn then
		WallRide.debug.lastWhy = "air: turn"
		return false
	end
	if not item then
		local Rf = fitRadius(a, face, yBase, R, -face.hw, face.hw)
		if Rf < R - 0.5 then
			WallRide.debug.lastWhy = "air: no room"
			return false
		end
		open(W, a, face, R, yBase, -face.hw, face.hw)
	end
	at.start = now
	at.timeout = now + T + AIR.Timeout
	a.attach = at
	a.endFly = true -- the flight ends here (DriveController ends the FLY meter)
	a.flying = false
	a.stickBlockUntil = 0
	WallRide.debug.attached += 1
	WallRide.debug.lastAttach = { face = face, D0 = D0, T = T, vN = vN, N = N, slope = math.deg(math.atan2(N:Dot(n), N.Y)), at = now }
	return true
end

-- In the air: heading into a face -> lay its helpers and roll the car onto it (buildings near
-- by, then a terrain bank ahead).
local terrainAir
local function airEntry(W, a, input, busy, now: number)
	local ch = a.chassis
	local cf = ch.CFrame
	local vel = ch.AssemblyLinearVelocity
	if vel.Magnitude < AIR.MinSpeed then
		return
	end
	local x = {
		cf = cf,
		pos = cf.Position,
		vel = vel,
		hs = Vector3.new(vel.X, 0, vel.Z).Magnitude,
		ride = a.tune.Rig.ChassisY,
		half = a.tune.Rig.Collider / 2,
	}
	for _, inst in W.near do
		local faces = WallRide.faces(inst)
		if faces then
			for _, face in faces do
				if tryAir(W, a, input, busy[face], now, face, x) then
					return
				end
			end
		end
	end
	terrainAir(W, a, input, busy, now, x)
end

-- TERRAIN BANKS (DriveConfig BuildingRide.Terrain): one ray a frame along the car's path; a
-- steep Terrain hit is measured into a face (AChassis/WallFaces.terrainFace, cached: a refused
-- bank for Rescan s, a measured one for Reuse s while the ray still meets it within ReuseDist)
-- and then goes through the same tryGround / tryAir as a building face. One terrain helper at
-- a time (its face object is reused by the air path, so busy[face] matches).
local TB = B.Terrain
local function bankAt(W, res: RaycastResult, yBase: number, now: number)
	local c = W.tscan
	if c and math.abs(c.yBase - yBase) < 1 and (c.hit - res.Position).Magnitude < TB.ReuseDist and now - c.at < (if c.face then TB.Reuse else TB.Rescan) then
		return c.face or nil
	end
	local face, why, rays
	if res.Instance == workspace.Terrain then
		face, why, rays = WallFaces.terrainFace(res.Position, res.Normal, yBase, TB)
	else
		face, why, rays = WallFaces.wallFace(res.Position, res.Normal, yBase, B.Walls)
	end
	W.tscan = { at = now, hit = res.Position, yBase = yBase, face = face or false }
	local d = WallRide.debug
	d.terrainScans = (d.terrainScans or 0) + 1
	d.terrainRays = (d.terrainRays or 0) + rays
	d.terrainWhy = why or "ok"
	d.terrainFace = face
	return face
end

-- the trigger: a steep surface first along the way, Terrain or a wall of parts
local function steepTerrain(a, o: Vector3, dir: Vector3, len: number): RaycastResult?
	local res = workspace:Raycast(o, dir * len, a.rayParams)
	if not res then
		return nil
	end
	if res.Instance == workspace.Terrain then
		return if res.Normal.Y <= TB.MaxNormalY then res else nil
	end
	local W2 = B.Walls
	if W2 and W2.Enabled and math.abs(res.Normal.Y) <= W2.MaxNormalY and WallFaces.climbable(res.Instance, res.Normal) then
		return res
	end
	return nil
end

local function terrainBusy(busy)
	for face, item in busy do
		if face.terrain then
			return face, item
		end
	end
	return nil, nil
end

function terrainGround(W, a, input, busy, vh: Vector3, speed: number, pos: Vector3, yBase: number, now: number)
	if not TB or not TB.Enabled or not a.rayParams or terrainBusy(busy) then
		return
	end
	local dir = vh / speed
	local len = math.clamp(speed * TB.LookTime + B.Radius, TB.LookMin, TB.LookMax)
	local res = steepTerrain(a, Vector3.new(pos.X, yBase + TB.ProbeHeight, pos.Z), dir, len)
	if not res then
		return
	end
	local vIn = -vh:Dot(flat(res.Normal))
	if vIn < B.MinIn or vIn < speed * math.cos(B.MaxAngle) then
		return
	end
	local face = bankAt(W, res, yBase, now)
	if face then
		tryGround(W, a, input, face, vh, speed, pos, yBase)
	end
end

function terrainAir(W, a, input, busy, now: number, x)
	if not TB or not TB.Enabled or not a.rayParams then
		return
	end
	local face, item = terrainBusy(busy)
	if face then
		tryAir(W, a, input, item, now, face, x)
		return
	end
	local vel = x.vel
	local res = steepTerrain(a, x.pos, vel.Unit, AIR.SeeAhead)
	if not res then
		return
	end
	local n = flat(res.Normal)
	if -vel:Dot(n) < AIR.MinIn then
		return
	end
	-- the bank's foot: the ground just in front of it
	local foot = workspace:Raycast(res.Position + n * TB.FootOut + Y * 2, -Y * TB.FootDrop, a.rayParams)
	if not foot then
		return
	end
	face = bankAt(W, res, foot.Position.Y, now)
	if face then
		tryAir(W, a, input, nil, now, face, x)
	end
end

function WallRide.step(W, a, input): Vector3?
	if not B.Enabled or not a.assist then
		return nil
	end
	local kick = update(W, a)
	local now = os.clock()
	phaseStep(W, a, now)
	local ch = a.chassis
	if a.stickActive or a.attach or now < a.wreckUntil then
		return kick
	end
	local airborne = a.flying or not a.grounded
	if airborne then
		if not AIR.Enabled or (not a.flying and a.airTime < AIR.MinAir) then
			return kick
		end
	elseif ch.AssemblyLinearVelocity.Magnitude < B.EntrySpeed then
		return kick
	end
	if not Assist.ready() then
		return kick
	end
	refreshNear(W, ch.Position, now) -- (no buildings near: terrain banks still count)
	local busy = {}
	for _, item in Assist.list(a.assist, "wall") do
		busy[item.data.face] = item
	end
	if airborne then
		airEntry(W, a, input, busy, now)
	else
		groundEntry(W, a, input, busy, now)
	end
	return kick
end

return WallRide
