--!strict
-- Race/TrackKit (sky agent, races local copy 2026-11-06): turns a race track's data (Race/Tracks/<Id>, SPEC
-- 4.1) into pure route data (resolve) and into the track's parts (build). Server, ui and city agents use it.
--
--   local TrackKit = require(ReplicatedStorage.Shared.Race.TrackKit)
--   local R = TrackKit.resolve(track)   -- pure data, no instances, cached by id, the same on server and client:
--     R.id, R.name, R.kind, R.order, R.laps, R.allowFly, R.closed (a circuit: the grid stands behind the last
--     checkpoint, the start / finish line; else a sprint from a start line to the finish)
--     R.grid    = { CFrame x8 }   on the road surface, LookVector = race direction
--     R.cps     = { { cf, size, respawn, style } }   one lap in order; the last = start / finish line (circuit) or
--                 the finish (sprint). cf on the road surface centre, LookVector = travel. The box STANDS on cf:
--                 local X within +-size.X/2, local Y from -4 up to size.Y, local Z within +-size.Z/2 (use
--                 TrackKit.inGate / TrackKit.crossedGate). respawn = a CFrame on the road surface (lift the car
--                 by its ride height), style "Gate" | "Hoop"
--     R.catch   = { { cf, size } }   catch boxes: a car inside one = back to its last checkpoint (TrackKit.inCatch).
--                 Empty on the sky tracks since 2026-11-06 (no catch pads: user, "Remove them"); only a track's own
--                 Platform { catch = true } features make one
--     R.killY   = number?    below this = back to the last checkpoint (backstop; sky: the lowest road minus
--                 FeatureConfig.SkyKillBelow)
--     R.length  = studs of one lap (circuit) / start line to finish (sprint). Every race is 1 lap since 2026-11-06
--                 (user: "Make races 1 lap"); a circuit stays a circuit (track.closed / road.closed = true)
--     R.bounds  = { min = Vector3, max = Vector3 }   a box round the whole track
--     R.focus   = Vector3    the grid's middle (streaming / previews)
--     R.features = { feature }   every placed feature, resolved to world CFrames (catch pads included)
--   TrackKit.build(track, parent) -> Model   server: road (sky), features, gates, arches, grid marks;
--     named the track id, tag "RaceTrack", attributes TrackId, Parts, BuildMs. Built out of the world, then
--     parented once.
--   TrackKit.destroy(model)
--
-- Track data: GROUND tracks give grid, checkpoints and features explicitly (world CFrames). SKY tracks give
-- road = { start, width, chain } (TrackKit/Spine: straights, banked turns, climbs, gaps, loops, wall rides,
-- a Dubins close) and get the road, checkpoints (every corner, after every stunt) and the grid from it; explicit
-- grid / checkpoints / features still override or add. (Their catch pads, TrackKit/Catch, are no longer built:
-- 2026-11-06; TrackKit.padsFor still computes them for tools.)
-- Every race allows FLY (2026-11-06): allowFly defaults to true on every kind (a track can still say false).
-- A checkpoint's optional `arch` = { w, x, h, base, none } is the drawn gate (FeatureConfig.Gate); a Hoop feature's
-- optional `floor` = the world Y of the surface it stands in (the ring is drawn above it only, so a big ring spans a
-- road with its lower part under the surface); a Float's optional `floor` brings its corner posts down to the ground.
-- Placed feature kinds (SPEC 4.2): Hoop { cf, r }, Float { cf, size, lift? }, Boost { cf, size? }, Loop { cf,
-- r?, w?, shift?, side? }, Wall { cf, len, side, R?, H?, o0?, gap? }, Ramp { cf, len, w, h, lip? }, Road { a, b,
-- w, bank? }, Platform { cf (top face centre), size (X, thickness, Z), catch? }.

local CollectionService = game:GetService("CollectionService")

local FeatureConfig = require(script.Parent:WaitForChild("FeatureConfig"))
local Spine = require(script:WaitForChild("Spine"))
local Catch = require(script:WaitForChild("Catch"))
local Geo = require(script:WaitForChild("Geo"))
local Pieces = require(script:WaitForChild("Pieces"))

local TrackKit = {}

TrackKit.Kinds = { "Hoop", "Float", "Boost", "Loop", "Wall", "Ramp", "Road", "Platform" }
TrackKit.GroundWidth = 36 -- a city street: the default gate width on ground tracks is this + Gate.Extra

local cache: { [string]: any } = {}

local function boundsOf(points: { Vector3 }, pad: number): any
	local mn = Vector3.new(math.huge, math.huge, math.huge)
	local mx = -mn
	for _, p in points do
		mn = mn:Min(p)
		mx = mx:Max(p)
	end
	if mn.X == math.huge then
		mn, mx = Vector3.zero, Vector3.zero
	end
	local e = Vector3.new(pad, pad, pad)
	return { min = mn - e, max = mx + e }
end

local function addBox(points: { Vector3 }, cf: CFrame, size: Vector3)
	local h = size / 2
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				table.insert(points, cf * Vector3.new(h.X * sx, h.Y * sy, h.Z * sz))
			end
		end
	end
end

local function featureBox(f: any): (CFrame?, Vector3?)
	local k = f.kind
	if k == "Hoop" then
		local r = f.r or 14
		return f.cf, Vector3.new(2 * r + 4, 2 * r + 4, 2)
	elseif k == "Float" or k == "Platform" then
		return f.cf, f.size
	elseif k == "Boost" then
		return f.cf, f.size or Vector3.new(12, 1, 26)
	elseif k == "Loop" then
		local r = f.r or 36
		return f.cf * CFrame.new(0, r, 0), Vector3.new(2 * ((f.shift or 34) + (f.w or 28)), 2 * r + 6, 2 * r + 6)
	elseif k == "Wall" then
		return f.cf * CFrame.new(0, 17, -(f.len or 0) / 2), Vector3.new(2 * ((f.o0 or 20) + 30), 40, f.len or 0)
	elseif k == "Ramp" then
		return f.cf * CFrame.new(0, (f.h or 0) / 2, -(f.len or 0) / 2), Vector3.new(f.w or 0, f.h or 0, f.len or 0)
	elseif k == "Road" then
		local a: Vector3, b: Vector3 = f.a, f.b
		return CFrame.lookAt((a + b) / 2, b), Vector3.new(f.w or 36, 4, (b - a).Magnitude)
	end
	return nil, nil
end

local function catchFromPlatforms(features: { any }): { any }
	local C = FeatureConfig.Catch
	local out = {}
	for _, f in features do
		if f.kind == "Platform" and f.catch then
			local size: Vector3 = f.size
			table.insert(out, { cf = f.cf * CFrame.new(0, (C.Above - C.Below) / 2, 0), size = Vector3.new(size.X, C.Above + C.Below, size.Z) })
		end
	end
	return out
end

local function gridMiddle(grid: { CFrame }): Vector3
	local sum = Vector3.zero
	for _, cf in grid do
		sum += cf.Position
	end
	return if #grid > 0 then sum / #grid else Vector3.zero
end

local function explicitCheckpoints(list: { any }, height: number, width: number): { any }
	local G = FeatureConfig.Gate
	local out = {}
	for _, c in list do
		local cf: CFrame = c.cf
		table.insert(out, {
			cf = cf,
			size = c.size or Vector3.new(width + G.Extra, height, G.Depth),
			respawn = c.respawn or (cf * CFrame.new(0, 0, -G.Respawn)),
			style = c.style or "Gate",
			arch = if type(c.arch) == "table" then table.clone(c.arch) else nil,
		})
	end
	return out
end

-- GROUND (and any track without a road): explicit world data
local function resolveExplicit(track: any): (any, any)
	local G = FeatureConfig.Gate
	local grid = table.clone(track.grid or {})
	local cps = explicitCheckpoints(track.checkpoints or {}, G.Height, TrackKit.GroundWidth)
	local features = {}
	for _, f in track.features or {} do
		table.insert(features, table.clone(f))
	end
	local laps = track.laps or 1
	local closed = track.closed == true or laps > 1
	local length = track.length
	if not length then
		length = 0
		local prev = if closed and #cps > 0 then cps[#cps].cf.Position else gridMiddle(grid)
		for _, c in cps do
			length += (c.cf.Position - prev).Magnitude
			prev = c.cf.Position
		end
	end
	local pts = {}
	for _, cf in grid do
		table.insert(pts, cf.Position)
	end
	for _, c in cps do
		addBox(pts, c.cf * CFrame.new(0, c.size.Y / 2, 0), c.size)
	end
	for _, f in features do
		local cf, size = featureBox(f)
		if cf and size then
			addBox(pts, cf, size)
		end
	end
	local R = {
		id = track.id, name = track.name, kind = track.kind or "Ground", order = track.order, laps = laps,
		allowFly = track.allowFly ~= false, closed = closed,
		grid = grid, cps = cps, catch = catchFromPlatforms(features), killY = track.killY, length = length,
		bounds = boundsOf(pts, 10), focus = gridMiddle(grid), features = features,
	}
	local line: CFrame?
	if not closed and #grid >= 2 then
		local mid = (grid[1].Position + grid[2].Position) / 2
		line = CFrame.fromMatrix(mid, grid[1].RightVector, grid[1].UpVector, -grid[1].LookVector) * CFrame.new(0, 0, -14)
	end
	return R, { startLine = line, lineWidth = TrackKit.GroundWidth }
end

-- SKY: the road chain
local function resolveSky(track: any): (any, any)
	local G = FeatureConfig.Gate
	local road = track.road
	local laps = track.laps or 1
	local closed = if road.closed ~= nil then road.closed == true else laps > 1
	local sp = Spine.build(road, closed)
	for _, w in sp.warnings or {} do
		warn("[TrackKit] " .. track.id .. ": " .. w)
	end
	if closed and ((sp.closeError or 0) > 0.05 or (sp.headingError or 0) > 0.05) then
		warn(("[TrackKit] %s does not close: %.3f studs, %.3f degrees off"):format(track.id, sp.closeError or 0, sp.headingError or 0))
	end
	local cps
	if track.checkpoints then
		cps = explicitCheckpoints(track.checkpoints, G.SkyHeight, sp.width)
	else
		cps = {}
		for _, c in Spine.checkpoints(sp) do
			local i = Spine.indexAt(sp, c.s)
			local a, b = sp.stations[i], sp.stations[math.min(i + 1, #sp.stations)]
			local k = if b.s > a.s then math.clamp((c.s - a.s) / (b.s - a.s), 0, 1) else 0
			local w = a.w + (b.w - a.w) * k
			local rs = c.s + G.Respawn
			if not Spine.roadAt(sp, c.s, G.Respawn + 8) then
				rs = c.s
			end
			table.insert(cps, {
				cf = Spine.cframeAt(sp, c.s),
				size = Vector3.new(w + G.Extra, G.SkyHeight, G.Depth),
				respawn = Spine.cframeAt(sp, rs),
				style = if c.style == "Hoop" then "Hoop" else "Gate",
				s = c.s,
				-- the drawn gate seated on the road (2026-11-07, user: "when u started the HALO race u will see the checkpoint
				-- gate is floating"): its pylons stood 2.2..3.8 off the road's edges with their feet at the surface, posts
				-- hanging in the air beside a floating road; now flush outside the edges, down to the slab's underside (the
				-- counting box is unchanged)
				arch = { w = w + 1.6, yl = -Pieces.ROAD_THICK, yr = -Pieces.ROAD_THICK, sky = true },
			})
		end
	end
	local grid = if track.grid then table.clone(track.grid) else Spine.grid(sp)
	local features = {}
	for _, f in sp.features do
		table.insert(features, f)
	end
	for _, f in track.features or {} do
		table.insert(features, table.clone(f))
	end
	-- no catch pads any more (2026-11-06): the backstop is the lowest road minus SkyKillBelow
	local lowest = math.huge
	for _, a in sp.stations do
		lowest = math.min(lowest, a.p.Y)
	end
	local pts = {}
	for _, a in sp.stations do
		table.insert(pts, a.p + a.r * (a.w / 2) + a.u * 40)
		table.insert(pts, a.p - a.r * (a.w / 2))
	end
	for _, f in features do
		local cf, size = featureBox(f)
		if cf and size then
			addBox(pts, cf, size)
		end
	end
	local R = {
		id = track.id, name = track.name, kind = track.kind or "Sky", order = track.order, laps = laps,
		allowFly = track.allowFly ~= false, closed = closed,
		grid = grid, cps = cps, catch = catchFromPlatforms(features),
		killY = track.killY or (if lowest < math.huge then lowest - FeatureConfig.SkyKillBelow else nil),
		length = if closed then sp.length else sp.length - sp.runout,
		bounds = boundsOf(pts, 10), focus = gridMiddle(grid), features = features,
	}
	-- pads: the baked catch pads (tools only; nothing builds them)
	return R, { sp = sp, pads = road.pads, startLine = sp.startCF, lineWidth = sp.width }
end

local function resolveFull(track: any): (any, any)
	local c = cache[track.id]
	if c then
		return c.R, c.I
	end
	local R, I
	if track.road then
		R, I = resolveSky(track)
	else
		R, I = resolveExplicit(track)
	end
	cache[track.id] = { R = R, I = I }
	return R, I
end

function TrackKit.resolve(track: any): any
	local R = resolveFull(track)
	return R
end

-- (tools) the internal route data: the spine (sky), the pads, the start line
function TrackKit.internal(track: any): any
	local _, I = resolveFull(track)
	return I
end

function TrackKit.clearCache(id: string?)
	if id then
		cache[id] = nil
	else
		table.clear(cache)
	end
end

-- (tools) the catch pads a sky track's road needs: { { x0, z0, x1, z1, top } }
function TrackKit.padsFor(track: any): { any }
	local laps = track.laps or 1
	local road = track.road
	local closed = if road.closed ~= nil then road.closed == true else laps > 1
	return Catch.compute(Spine.build(road, closed))
end

-- true when pos is inside checkpoint cp's box (it stands on cp.cf)
function TrackKit.inGate(cp: any, pos: Vector3): boolean
	local lp = cp.cf:PointToObjectSpace(pos)
	local h = cp.size / 2
	return math.abs(lp.X) <= h.X and lp.Y >= -4 and lp.Y <= cp.size.Y and math.abs(lp.Z) <= h.Z
end

-- true when a car moving from `from` to `to` (one server sample to the next) went forward through cp's
-- plane inside its rectangle, or ended inside its box (fast cars skip a 10-deep box between samples)
function TrackKit.crossedGate(cp: any, from: Vector3, to: Vector3): boolean
	if TrackKit.inGate(cp, to) then
		return true
	end
	local a, b = cp.cf:PointToObjectSpace(from), cp.cf:PointToObjectSpace(to)
	if a.Z > 0 and b.Z <= 0 then -- forward = local -Z
		local k = a.Z / (a.Z - b.Z)
		local p = a:Lerp(b, k)
		return math.abs(p.X) <= cp.size.X / 2 and p.Y >= -4 and p.Y <= cp.size.Y
	end
	return false
end

-- true when pos is inside one of the track's catch boxes (R = TrackKit.resolve(track))
function TrackKit.inCatch(R: any, pos: Vector3): boolean
	for _, c in R.catch do
		local lp = c.cf:PointToObjectSpace(pos)
		local h = c.size / 2
		if math.abs(lp.X) <= h.X and math.abs(lp.Y) <= h.Y and math.abs(lp.Z) <= h.Z then
			return true
		end
	end
	return false
end

local BUILD: { [string]: (Instance, any) -> any } = {
	Hoop = Pieces.hoop,
	Float = Pieces.float,
	Boost = Pieces.boost,
	Loop = Pieces.loop,
	Wall = Pieces.wall,
	Ramp = Pieces.ramp,
	Road = Pieces.road,
	Platform = Pieces.platform,
}

function TrackKit.build(track: any, parent: Instance): Model
	local t0 = os.clock()
	local R, I = resolveFull(track)
	local tResolve = os.clock() - t0
	Geo.reset()
	local m = Instance.new("Model")
	m.Name = track.id
	local function folder(name: string): Folder
		local f = Instance.new("Folder")
		f.Name = name
		f.Parent = m
		return f
	end
	local featF, gateF, startF = folder("Features"), folder("Gates"), folder("Start")
	local catchF: Folder? = nil -- only a track's own catch platforms (the sky tracks have none since 2026-11-06)
	if I.sp then
		Pieces.ribbon(m, I.sp)
	end
	for _, f in R.features do
		local fn = BUILD[f.kind]
		if fn then
			local into: Instance = featF
			if f.kind == "Platform" and f.catch then
				catchF = catchF or folder("Catch")
				into = catchF :: Folder
			end
			fn(into, f)
		else
			warn("[TrackKit] " .. tostring(track.id) .. ": unknown feature kind " .. tostring(f.kind))
		end
	end
	local n = #R.cps
	for i, cp in R.cps do
		if i < n then
			Pieces.gate(gateF, cp, i)
		end
	end
	local last = R.cps[n]
	if last then
		-- the start / finish arch: over the drawn arch's span (cp.arch) when there is one, else over the box
		local w = last.size.X - FeatureConfig.Gate.Extra
		local lineCf = last.cf
		local a = last.arch
		local yl, yr = nil, nil
		if I.sp then
			-- a sky track: the arch over the road's width, its pylons down to the slab's underside (not hanging in the air)
			yl, yr = -Pieces.ROAD_THICK, -Pieces.ROAD_THICK
		elseif a and not a.none and a.w then
			w = a.w - 4
			lineCf = last.cf * CFrame.new(a.x or 0, 0, 0)
			yl, yr = a.yl, a.yr
		end
		if R.closed then
			-- a circuit (any number of laps): one start / finish arch over the line the grid stands behind
			Pieces.arch(startF, lineCf, w, "startfinish", yl, yr)
		else
			Pieces.arch(startF, lineCf, w, "finish", yl, yr)
			if I.startLine then
				Pieces.arch(startF, I.startLine, I.lineWidth or w, "start")
			end
		end
	end
	Pieces.grid(startF, R.grid)
	m:SetAttribute("TrackId", R.id)
	m:SetAttribute("Parts", Geo.count)
	m:SetAttribute("ResolveMs", math.floor(tResolve * 10000 + 0.5) / 10)
	CollectionService:AddTag(m, "RaceTrack")
	m.Parent = parent
	m:SetAttribute("BuildMs", math.floor((os.clock() - t0) * 10000 + 0.5) / 10) -- resolve + parts + parenting
	return m
end

function TrackKit.destroy(model: Instance?)
	if model then
		model:Destroy()
	end
end

return TrackKit
