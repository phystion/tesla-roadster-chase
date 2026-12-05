--!strict
-- TaskTrailController (2026-11-07, the arcs agent): the task arrows. The user, play testing: "i dont see ground arrows from car
-- to the 1st spot in parkour", "for skyline too add arrows on ground up building too to the 1st jump location", then "the
-- arrows you put are not what im talking about not random decals on ground for everyone to see. Arrows you get only when you
-- get the task -> moving constantly and it should be on surfaces only starting from your car ending to that location"; then
-- "make the ground arrow not stutter when i move make it more smmooth and make it come from my car to ground" and "on some
-- platforms when im doing the parkour like last platforms of skyline i see the ground arrow pointing elsewhere i shouldnt even
-- see it"; then "the ground arrow pathing for quests isnt right right now its having 2 pathways which is weird that also dont
-- align well".
--   * Only on this client and only while this player has a parkour task (Missions/TaskTrails: FIRST FLIGHT, THE ENGINEER,
--     SKYLINE, CRUSHER or FRESH CATCH running; or, with no quest running, a ping on THE BOSS / SKYE: the way up to the Sky
--     Deck, by the building first) and is on the way to its start. NONE AT ALL ON THE COURSE: on any of its pads (Places:
--     its decks, platforms and roofs; not the ground it starts from), in the air over its pads' area at their height
--     (between them), at its first spot, and from there on until the body is back on the ground away from it (under the
--     pads' height or outside their area; with the run armed, FlyFloor, the same); then the trail comes back while the task
--     runs. Nobody else sees it; with no such task only a 4 Hz look at a few attributes runs.
--   * ONE TRAIL, ONE LINE: from the car to the start, evenly spaced, each arrow pointing at the next, no second branch.
--   * The way: from where the body joins it (already on the lead: from there; straight onto a near lead point with nothing
--     in the way; else onto the road at its nearest point and along RoadNetwork.route) along the parkour's lead (TaskTrails)
--     to its first spot. FIXED IN THE WORLD: every arrow sits at a distance D from the way's END on one lattice gliding
--     toward the end at Speed, so the same way laid again leaves every arrow where it was. Its surface points are found on
--     a fixed grid of D (Grid studs; exactly at corners and over big steps) once each and kept. Every Relay s the way is laid
--     again from the body; a new one is taken only where it really differs (another road, a straighter way, the body
--     OffTail off it), never two at once: the old way's own part fades out first (at most CrossOut s), then the new one's
--     fades in (Cross s); their common part stays as it is.
--   * From the car (the NEAR part, it rides with the car and carries the same lattice): in the air, down from the car to
--     the ground under it (facing the camera); then from under it along the ground onto the way, joining it ahead (at least
--     HeadLen: an arrow is always just out of the car); up a wall, across its face. The way's own arrows start where it
--     joins. Driving faster than the glide the car overtakes them (they fade at the car), as with anything on the ground.
--   * The arrows: the platforms' cyan chevron (TaskTrails.Look.Image) on a SurfaceGui, unlit, lying on the surface (Lift
--     over it), Ahead studs of them from the car, fading in at the car, out at the far end and at the first spot. Placed
--     every rendered frame (BindToRenderStep after the camera). One pool, made the first time; client-only parts in
--     Workspace.TaskTrailLocal (in edit mode only a check's own folder: never the place).
-- Test hooks: TaskTrailController.debug.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TaskTrailController = {}

local player = Players.LocalPlayer
local Y = Vector3.yAxis
local RENDER_NAME = "RoadsterTaskTrail"

local Trails: any = nil
local Road: any = nil
local Places: any, People: any = nil, nil
local MapMarkers: any = nil
local L: any = nil
local ROAD_TOP = Vector3.new(0, 0.4, 0)

-- (code checks: { player = a stand-in, world = a Folder, body = () -> Vector3?, camera = () -> Vector3?,
-- waypoint = () -> Vector3?, clock = () -> number, data = { Trails, Road, Places, People } })
local D: any = nil

local function shared(): Instance?
	return ReplicatedStorage:FindFirstChild("Shared")
end
local function loadData(): boolean
	if D and D.data then
		Trails, Road, Places, People = D.data.Trails, D.data.Road, D.data.Places, D.data.People
		L = Trails and Trails.Look
		ROAD_TOP = Vector3.new(0, (Road and Road.ROAD_TOP) or 0.4, 0)
		return Trails ~= nil and Road ~= nil
	end
	if Trails and Road then
		return true
	end
	local ok = pcall(function()
		local sh = shared() :: Instance
		local m = sh:FindFirstChild("Missions") :: Instance
		Trails = require(m:FindFirstChild("TaskTrails") :: ModuleScript)
		Road = require(sh:FindFirstChild("RoadNetwork") :: ModuleScript)
		Places = require(m:FindFirstChild("Places") :: ModuleScript)
		People = (require(m:FindFirstChild("Config") :: ModuleScript) :: any).People
	end)
	L = Trails and Trails.Look
	ROAD_TOP = Vector3.new(0, (Road and Road.ROAD_TOP) or 0.4, 0)
	return ok and Trails ~= nil and Road ~= nil
end
local function me(): any
	return if D and D.player then D.player else player
end
local function now(): number
	return if D and D.clock then D.clock() else os.clock()
end
local function waypoint(): Vector3?
	if D and D.waypoint then
		return D.waypoint()
	end
	if MapMarkers == nil then
		MapMarkers = false
		pcall(function()
			local ui = (script.Parent :: Instance).Parent and ((script.Parent :: Instance).Parent :: Instance):FindFirstChild("UI")
			local mm = ui and ui:FindFirstChild("MapMarkers")
			if mm then
				MapMarkers = require(mm :: ModuleScript)
			end
		end)
	end
	if MapMarkers and MapMarkers.waypoint then
		local ok, wp = pcall(MapMarkers.waypoint)
		return if ok and typeof(wp) == "Vector3" then wp else nil
	end
	return nil
end
-- where the trail starts: the car (driving) or the body
local function bodyPos(): Vector3?
	if D and D.body then
		return D.body()
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	if seat then
		return seat.AssemblyRootPart and seat.AssemblyRootPart.Position or seat.Position
	end
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	return if hrp and hrp:IsA("BasePart") then hrp.Position else nil
end
local function cameraPos(): Vector3?
	if D and D.camera then
		return D.camera()
	end
	local cam = workspace.CurrentCamera
	return cam and cam.CFrame.Position or nil
end

local function flat(v: Vector3): number
	return math.sqrt(v.X * v.X + v.Z * v.Z)
end

---------------------------------------------------------------------------------------------------------------------
-- Surfaces
---------------------------------------------------------------------------------------------------------------------
local folder: Instance? = nil
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true
local filterAt = -math.huge
local function refreshFilter(force: boolean?)
	if not force and now() - filterAt < 1 then
		return
	end
	filterAt = now()
	local list: { Instance } = {}
	for _, n in { "Cars", "LocalTraffic", "LocalEffects", "HeistNpcs", "MissionLocal", "HeistPingLocal", "WorldBillboards", "TaskTrailLocal" } do
		local f = workspace:FindFirstChild(n)
		if f then
			table.insert(list, f)
		end
	end
	if folder then
		table.insert(list, folder)
	end
	if workspace.CurrentCamera then
		table.insert(list, workspace.CurrentCamera)
	end
	for _, pl in Players:GetPlayers() do
		if pl.Character then
			table.insert(list, pl.Character)
		end
	end
	rayParams.FilterDescendantsInstances = list
end
-- the surface under a point: (hit, normal) or nil; invisible collidable parts (a car's own helper ramps) are looked through
local function surfaceDown(x: number, z: number, top: number, len: number): (Vector3?, Vector3?)
	local origin = Vector3.new(x, top, z)
	for _ = 1, 4 do
		local r = workspace:Raycast(origin, Vector3.new(0, -len, 0), rayParams)
		if not r then
			return nil, nil
		end
		local inst = r.Instance
		if inst:IsA("BasePart") and inst.Transparency >= 0.95 then
			len -= (origin.Y - r.Position.Y) + 0.05
			origin = r.Position - Vector3.new(0, 0.05, 0)
			if len <= 0 then
				return nil, nil
			end
		else
			return r.Position, r.Normal
		end
	end
	return nil, nil
end
-- is this point inside something solid (a ray that starts inside a part never finds it: a pole on a corner)?
local tinyProbe = Instance.new("Part")
tinyProbe.Anchored = true
tinyProbe.CanCollide, tinyProbe.CanQuery, tinyProbe.CanTouch = false, false, false
tinyProbe.Size = Vector3.new(0.06, 0.06, 0.06)
local insideParams = OverlapParams.new()
insideParams.FilterType = Enum.RaycastFilterType.Exclude
insideParams.RespectCanCollide = true
local function insideSolid(p: Vector3): boolean
	tinyProbe.CFrame = CFrame.new(p)
	insideParams.FilterDescendantsInstances = rayParams.FilterDescendantsInstances
	for _, part in workspace:GetPartsInPart(tinyProbe, insideParams) do
		if part.Transparency < 0.95 then
			return true
		end
	end
	return false
end
-- is the straight way a -> b on the ground clear for a car (nothing it hits, no step up it can't take)? (exact shapes: a
-- probe part the size of a car's box, never in the DataModel; a bounding-box query would take a ramp's slope for a wall)
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
overlap.RespectCanCollide = true
local probe = Instance.new("Part")
probe.Anchored = true
probe.CanCollide, probe.CanQuery, probe.CanTouch = false, false, false
probe.Size = Vector3.new(7, 3.4, 2)
local function clearGround(a: Vector3, b: Vector3): boolean
	local len = flat(b - a)
	if len < 1 then
		return true
	end
	local dir = Vector3.new(b.X - a.X, 0, b.Z - a.Z).Unit
	overlap.FilterDescendantsInstances = rayParams.FilterDescendantsInstances
	local steps = math.max(1, math.ceil(len / 6))
	local lastY: number? = nil
	for i = 1, steps do
		local q = a:Lerp(b, i / steps)
		local hit = surfaceDown(q.X, q.Z, math.max(a.Y, b.Y) + 6, math.abs(a.Y - b.Y) + 18)
		if not hit then
			return false
		end
		if lastY and hit.Y - lastY > 2.4 then
			return false -- (a step up a car won't take)
		end
		lastY = hit.Y
		-- the car's box, its bottom 0.8 over the surface (a kerb under that is driven over): anything visible and solid in it
		local c = hit + Y * 2.5
		probe.CFrame = CFrame.lookAt(c, c + dir)
		for _, part in workspace:GetPartsInPart(probe, overlap) do
			if part.Transparency < 0.95 then
				return false
			end
		end
	end
	return true
end
-- the surface under the body (from just under its centre: a car's own parts and people are filtered out)
local function groundUnder(p: Vector3): Vector3?
	return (surfaceDown(p.X, p.Z, p.Y - 0.5, 900))
end

---------------------------------------------------------------------------------------------------------------------
-- Which trail, if any
---------------------------------------------------------------------------------------------------------------------
local function spotOf(npc: string): Vector3?
	local person = People and People[npc]
	local spot = person and Places and Places.Spots and Places.Spots[person.spot]
	return spot and spot.cf and spot.cf.Position or nil
end

-- (id, parkour) the player has a task for now, or nil
local function wantedTrail(): (string?, any?)
	if not loadData() then
		return nil, nil
	end
	local p = me()
	local cm = p:GetAttribute("ClientMode")
	if cm ~= "Driving" and cm ~= "OnFoot" then
		return nil, nil
	end
	if p:GetAttribute("TalkActive") == true or p:GetAttribute("TutorialActive") == true then
		return nil, nil
	end
	local rs = p:GetAttribute("RaceState")
	if rs == "Racing" or rs == "Grid" then
		return nil, nil
	end
	local mid = p:GetAttribute("MissionId")
	if type(mid) == "string" then
		for id, pk in Trails.Parkours do
			if pk.missions and table.find(pk.missions, mid) then
				return id, pk
			end
		end
		return nil, nil
	end
	local wp = waypoint()
	if wp then
		for id, pk in Trails.Parkours do
			for _, npc in pk.people or {} do
				local sp = spotOf(npc)
				if sp and flat(wp - sp) < L.Near and math.abs(wp.Y - sp.Y) < L.Near then
					return id, pk
				end
			end
		end
	end
	return nil, nil
end

---------------------------------------------------------------------------------------------------------------------
-- On the course: its pads (Places: Courses[id] / Climbs[id], not the ground it starts from), the box round them
---------------------------------------------------------------------------------------------------------------------
local courses: { [string]: any } = {}
local function courseOf(id: string): any
	local c = courses[id]
	if c ~= nil then
		return c or nil
	end
	local src = Places and ((Places.Courses and Places.Courses[id]) or (Places.Climbs and Places.Climbs[id]))
	local pads = {}
	local x0, x1, z0, z1, top = math.huge, -math.huge, math.huge, -math.huge, math.huge
	for _, pad in (src and src.pads) or {} do
		if not pad.ground and pad.cf and pad.size then
			table.insert(pads, pad)
			for _, sx in { -1, 1 } do
				for _, sz in { -1, 1 } do
					local w = (pad.cf * CFrame.new(sx * pad.size.X / 2, 0, sz * pad.size.Z / 2)).Position
					x0, x1, z0, z1 = math.min(x0, w.X), math.max(x1, w.X), math.min(z0, w.Z), math.max(z1, w.Z)
				end
			end
			top = math.min(top, pad.cf.Position.Y)
		end
	end
	local m = L.CourseMargin
	c = if #pads > 0 then { pads = pads, x0 = x0 - m, x1 = x1 + m, z0 = z0 - m, z1 = z1 + m, top = top } else false
	courses[id] = c
	return c or nil
end
local function inBox(c: any, pos: Vector3): boolean
	return pos.X >= c.x0 and pos.X <= c.x1 and pos.Z >= c.z0 and pos.Z <= c.z1 and pos.Y > c.top - 2
end
-- on one of its pads, or in the air over its pads' area at their height (between them)
local function onCourse(id: string, pos: Vector3, g: Vector3?): boolean
	local c = courseOf(id)
	if not c then
		return false
	end
	for _, pad in c.pads do
		local lp = pad.cf:PointToObjectSpace(pos)
		if math.abs(lp.X) <= pad.size.X / 2 + L.PadGrow and math.abs(lp.Z) <= pad.size.Z / 2 + L.PadGrow and lp.Y >= -0.5 and lp.Y <= L.PadUp then
			return true
		end
	end
	return inBox(c, pos) and (not g or pos.Y - g.Y > L.AirUp)
end
-- back on the ground away from it: on a surface, under its pads' height or outside their area
local function onGround(id: string, pos: Vector3, g: Vector3?): boolean
	if not g or pos.Y - g.Y > L.AirUp then
		return false
	end
	local c = courseOf(id)
	return not c or not inBox(c, pos)
end
-- nothing to show now (the latch keeps it so from the course until the ground)
local S: any
local function courseHidden(id: string, pk: any, pos: Vector3, g: Vector3?): boolean
	local last = pk.lead[#pk.lead].p
	if flat(pos - last) < L.Reach and math.abs(pos.Y - last.Y) < 6 then
		return true
	end
	if onCourse(id, pos, g) then
		S.latch = id
		return true
	end
	if onGround(id, pos, g) then
		if S.latch == id then
			S.latch = nil
		end
		return false
	end
	if me():GetAttribute("FlyFloor") ~= nil then
		S.latch = id
		return true
	end
	return S.latch == id
end

---------------------------------------------------------------------------------------------------------------------
-- The way (the tail): its points, distances from its end, its surface grid
---------------------------------------------------------------------------------------------------------------------
-- the closest point of segment a-b to x
local function closest(a: Vector3, b: Vector3, x: Vector3): (Vector3, number)
	local ab = b - a
	local l2 = ab:Dot(ab)
	local t = if l2 > 1e-6 then math.clamp((x - a):Dot(ab) / l2, 0, 1) else 0
	return a + ab * t, t
end

-- (the route from where the body is: the same road, within 10 studs and 2 s, is the same route)
local roadCache: any = { key = "", pts = nil, at = -math.huge }
local function roadWay(from: Vector3, to: Vector3): { Vector3 }
	local key = ""
	local ok, _, a1, b1 = pcall(Road.nearestOnRoad, from)
	if ok then
		key = tostring(a1) .. "|" .. tostring(b1) .. "|" .. string.format("%.0f,%.0f|%.0f,%.0f", to.X, to.Z, from.X / 10, from.Z / 10)
	end
	if roadCache.key == key and roadCache.pts and now() - roadCache.at < 2 then
		return roadCache.pts
	end
	local okR, pts = pcall(Road.route, from, to)
	pts = if okR and type(pts) == "table" then pts else {}
	roadCache = { key = key, pts = pts, at = now() }
	return pts
end
-- the name of the road network's point at p, if one is there
local function nodeAt(p: Vector3): string?
	for name, q in (Road.Nodes or {}) :: any do
		if (q - p).Magnitude < 0.5 then
			return name
		end
	end
	return nil
end

-- the way from `from` onto the parkour and along its lead: { verts, kinds (stretch i -> i + 1), norms, fixedFrom (its first
-- point that doesn't move with the body), how }
local function layTail(pk: any, from: Vector3): any
	refreshFilter(true)
	local lead = pk.lead
	local verts, kinds, norms = {}, {}, {}
	local function push(p: Vector3, k: string?, n: Vector3?)
		if #verts > 0 and (p - verts[#verts]).Magnitude < 0.05 then
			return
		end
		if #verts > 0 then
			table.insert(kinds, k or "ground")
			table.insert(norms, n or false)
		end
		table.insert(verts, p)
	end
	local function leadFrom(k: number)
		for i = k + 1, #lead do
			push(lead[i].p, lead[i].k, lead[i].n)
		end
	end
	local function done(fixedFrom: number, how: string): any
		return { verts = verts, kinds = kinds, norms = norms, fixedFrom = fixedFrom, how = how }
	end
	-- 1) on the lead already (up the ramp, up the wall, across the cap)
	local bestD, bestK, bestP = math.huge, nil, nil
	for k = 1, #lead - 1 do
		local c = closest(lead[k].p, lead[k + 1].p, from)
		local d = flat(c - from)
		if d < L.OnLead and math.abs(c.Y - from.Y) < L.Up + (if lead[k + 1].k == "wall" then 4 else 0) and d < bestD then
			bestD, bestK, bestP = d, k, c
		end
	end
	if bestK and bestP then
		push(bestP, lead[bestK + 1].k, lead[bestK + 1].n)
		leadFrom(bestK)
		return done(2, "lead")
	end
	-- the way starts on the ground under the body (in the air the head comes down to it)
	local start = groundUnder(from) or from
	-- 2) straight onto the lead: its furthest ground point within Direct with nothing in the way: a ground key point, or the
	-- point of a ground stretch nearest the body (from beside the giver: onto the stretch, not back to the lead's start)
	for k = #lead, 1, -1 do
		if lead[k].k == "ground" then
			local cands = { { at = lead[k].p, k = k, fixed = true } }
			if k > 1 and lead[k - 1].k == "ground" then
				table.insert(cands, { at = (closest(lead[k - 1].p, lead[k].p, start)), k = k - 1, fixed = false })
			end
			for _, cd in cands do
				if flat(cd.at - start) <= L.Direct and clearGround(start, cd.at) then
					push(start)
					push(cd.at)
					if cd.fixed then
						leadFrom(cd.k)
					else
						push(lead[cd.k + 1].p, lead[cd.k + 1].k, lead[cd.k + 1].n)
						leadFrom(cd.k + 1)
					end
					return done(if cd.fixed then 2 else 3, "direct")
				end
			end
		end
	end
	-- 3) the roads to the lead's first point: the whole road the body is on, from its far end, then node to node (the
	-- route's last point is the lead's first: put in from the lead). Only fixed points: moving along that road (either way)
	-- lays the very same way again; when the route's first point isn't an end of that road (its first junction left out as
	-- passed) it goes through the end of it the route goes on from (never across the block)
	local way = roadWay(start, lead[1].p)
	local okQ, qRoad, qa, qb = pcall(Road.nearestOnRoad, start)
	local NA, NB = nil, nil
	if okQ and Road.Nodes then
		NA, NB = Road.Nodes[qa], Road.Nodes[qb]
	end
	if NA and NB then
		local first = way[1]
		if #way > 1 and (first - NA).Magnitude <= 0.5 then
			push(NB + ROAD_TOP)
		elseif #way > 1 and (first - NB).Magnitude <= 0.5 then
			push(NA + ROAD_TOP)
		elseif #way > 1 then
			local fn = nodeAt(first)
			local viaA = if fn and Road.edgeBetween(qa, fn) then true elseif fn and Road.edgeBetween(qb, fn) then false
				else (first - NA).Magnitude < (first - NB).Magnitude
			push((if viaA then NB else NA) + ROAD_TOP)
			push((if viaA then NA else NB) + ROAD_TOP)
		else
			-- (no junction between: from the end of this road farther from the lead's first point)
			push((if (NA - lead[1].p).Magnitude > (NB - lead[1].p).Magnitude then NA else NB) + ROAD_TOP)
		end
	elseif okQ and typeof(qRoad) == "Vector3" then
		push(qRoad + ROAD_TOP)
	end
	for i = 1, #way - 1 do
		push(way[i] + ROAD_TOP)
	end
	push(lead[1].p)
	leadFrom(1)
	return done(if NA and NB then 1 else 2, "road")
end

-- a tail: its distances from the end at each point (summed from the end: the same points give the same numbers), an empty
-- surface grid; nil when there is no way to draw
local function newTail(t: any): any
	local verts = t.verts
	if #verts < 2 then
		return nil
	end
	local Dv = {}
	Dv[#verts] = 0
	for i = #verts - 1, 1, -1 do
		Dv[i] = Dv[i + 1] + (verts[i + 1] - verts[i]).Magnitude
	end
	t.D = Dv
	t.grid = {}
	t.shown = {}
	t.j = nil
	t.dj = nil
	return t
end

-- the stretch a distance D from the end falls on: (index i: verts[i] -> verts[i + 1], t along it)
local function stretchAt(T: any, Dv: number): (number, number)
	local Ds = T.D
	local lo, hi = 1, #T.verts - 1
	while lo < hi do
		local mid = (lo + hi + 1) // 2
		if Ds[mid] >= Dv then
			lo = mid
		else
			hi = mid - 1
		end
	end
	local span = Ds[lo] - Ds[lo + 1]
	return lo, if span > 1e-6 then math.clamp((Ds[lo] - Dv) / span, 0, 1) else 0
end
local function pointAt(T: any, Dv: number): Vector3
	local i, t = stretchAt(T, math.clamp(Dv, 0, T.D[1]))
	return T.verts[i]:Lerp(T.verts[i + 1], t)
end

-- the surface point at D, exact (a ray, or the wall's face): (p, n, stretch) or nil
local function snapAt(T: any, Dv: number): (Vector3?, Vector3?, number)
	local i, t = stretchAt(T, Dv)
	local a, b = T.verts[i], T.verts[i + 1]
	local q = a:Lerp(b, t)
	local kind = T.kinds[i]
	local p, n = nil, nil
	if kind == "wall" then
		-- (on the stretch's line, its measured points modelling the face's steps; where a ray finds no face within 0.75 of
		-- it, under a jetty on posts, no arrow)
		local nn = T.norms[i] or Y
		local r = workspace:Raycast(q + nn * 1.5, -nn * 3, rayParams)
		if r and (r.Position - q).Magnitude < 0.75 then
			p, n = q, nn
		end
	elseif kind == "ground" then
		p, n = surfaceDown(q.X, q.Z, math.max(a.Y, b.Y) + 6, math.abs(a.Y - b.Y) + 18)
	else -- ramp / top: the surface just under the stretch (nothing above it is taken)
		p, n = surfaceDown(q.X, q.Z, q.Y + 3, 8)
	end
	if p and insideSolid(p + (n or Y) * (L.Lift + 0.12)) then
		p = nil
	end
	return p, n, i
end

-- the grid's surface point k (D = k * Grid), found once
local function gridAt(T: any, k: number): any
	local g = T.grid[k]
	if g == nil then
		local p, n, i = snapAt(T, math.min(k * L.Grid, T.D[1]))
		g = { p = p, n = n or Y, seg = i, gap = p == nil }
		T.grid[k] = g
	end
	return g
end

-- an arrow at D on the tail: (place, normal, way on, its fade next to a gap) or nil (no surface there)
local function tailPoint(T: any, Dv: number): (Vector3?, Vector3?, Vector3?, number)
	if Dv < 0 or Dv > T.D[1] then
		return nil, nil, nil, 0
	end
	local k0 = math.floor(Dv / L.Grid)
	local a, b = gridAt(T, k0), gridAt(T, k0 + 1)
	if a.gap or b.gap then
		return nil, nil, nil, 0
	end
	local t = (Dv - k0 * L.Grid) / L.Grid
	local p: Vector3
	-- (the normal and the way on blend between the two grid points: round a corner, onto a wall, they turn, never flip)
	local nn = a.n:Lerp(b.n, t)
	local n = if nn.Magnitude > 1e-3 then nn.Unit else Y
	local i = stretchAt(T, Dv)
	local dir: Vector3
	if a.seg ~= b.seg or math.abs(a.p.Y - b.p.Y) > L.Step then
		-- (a corner, or a big step, between the two grid points: the exact point, so it lies on its own surface)
		local ep = snapAt(T, Dv)
		if not ep then
			return nil, nil, nil, 0
		end
		p = ep
		local da = (T.verts[a.seg + 1] - T.verts[a.seg]).Unit
		local db = (T.verts[b.seg + 1] - T.verts[b.seg]).Unit
		dir = da:Lerp(db, t)
	else
		p = a.p:Lerp(b.p, t)
		dir = T.verts[i + 1] - T.verts[i]
	end
	-- the way on (toward the end), along the surface
	dir -= n * dir:Dot(n)
	if dir.Magnitude < 1e-3 then
		return nil, nil, nil, 0
	end
	-- next to a gap (no surface, or inside something solid) an arrow fades out before it and in after it
	local fade = 1
	local G = L.Grid
	if k0 >= 1 and gridAt(T, k0 - 1).gap then
		fade = math.clamp((Dv - (k0 - 1) * G - G) / G, 0, 1)
	end
	if (k0 + 2) * G <= T.D[1] + G and gridAt(T, k0 + 2).gap then
		fade = math.min(fade, math.clamp(((k0 + 2) * G - Dv - G) / G, 0, 1))
	end
	return p, n, dir.Unit, fade
end

-- the body's place on the tail: D there (the closest point, searched near the last one)
local function project(T: any, pos: Vector3): number
	local from, to = 1, #T.verts - 1
	if T.j then
		from, to = math.max(1, T.j - 4), math.min(#T.verts - 1, T.j + 60)
	end
	local best, bestI, bestT = math.huge, from, 0
	for i = from, to do
		local c, t = closest(T.verts[i], T.verts[i + 1], pos)
		local d = (c - pos).Magnitude
		if d < best then
			best, bestI, bestT = d, i, t
		end
	end
	T.j = bestI
	local Ds = T.D
	return Ds[bestI] - (Ds[bestI] - Ds[bestI + 1]) * bestT
end
-- ... followed smoothly: never faster than the body moves (+ Track a second), so where the closest point jumps (inside a
-- corner) the place runs round it
local function track(T: any, pos: Vector3, lim: number)
	local raw = project(T, pos)
	if T.dj == nil then
		T.dj = raw
	else
		T.dj += math.clamp(raw - T.dj, -lim, lim)
	end
end

-- where the new way b is the old way a too: the D (the same on both) its common part, from the end, starts at
local function sharedFrom(a: any, b: any): number
	local i, j = #b.verts, #a.verts
	if (a.verts[j] - b.verts[i]).Magnitude > 0.05 then
		return -1
	end
	while i > 1 and j > 1 and (a.verts[j - 1] - b.verts[i - 1]).Magnitude <= 0.05 and a.kinds[j - 1] == b.kinds[i - 1] do
		i -= 1
		j -= 1
	end
	local Dsh = b.D[i]
	-- the stretch before it may run on along the same line (two starts on one road): that much more in common
	if i > 1 and j > 1 and a.kinds[j - 1] == b.kinds[i - 1] then
		local db = b.verts[i] - b.verts[i - 1]
		local da = a.verts[j] - a.verts[j - 1]
		if db.Magnitude > 1e-3 and da.Magnitude > 1e-3 and db.Unit:Dot(da.Unit) > 0.99999 then
			Dsh += math.min(db.Magnitude, da.Magnitude)
		end
	end
	return Dsh
end
-- b's fixed points are a's last ones (the same way, only its start moved with the body)
local function fixedSame(a: any, b: any): boolean
	local n = #b.verts - b.fixedFrom
	local j0 = #a.verts - n
	if n < 0 or j0 < 1 then
		return false
	end
	for k = 0, n do
		if (a.verts[j0 + k] - b.verts[b.fixedFrom + k]).Magnitude > 0.05 then
			return false
		end
	end
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- The arrows: ONE line from the car to the start
---------------------------------------------------------------------------------------------------------------------
local pools: { [string]: { any } } = { line = {} }
local function freshState(): any
	return { id = nil, pk = nil, wantId = nil, wantPk = nil, tail = nil, next = nil, prev = nil, dsh = 0, crossAt = 0,
		switchAt = -math.huge, appearAt = 0, checkAt = -math.huge, shown = false, latch = nil, lastPos = nil, offDist = 0,
		lays = 0, adopts = 0, near = nil, arrows = {} }
end
S = freshState()

local function ensureFolder(): Instance
	if not folder then
		local f = Instance.new("Folder")
		f.Name = "TaskTrailLocal"
		folder = f
		refreshFilter(true)
	end
	return folder :: Instance
end
local function makePool(name: string, n: number)
	local pool = pools[name]
	if #pool > 0 then
		return
	end
	local f = ensureFolder()
	for i = 1, n do
		local part = Instance.new("Part")
		part.Name = name .. i
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.CastShadow = false
		part.Transparency = 1
		part.Size = Vector3.new(L.Size, L.Size, 0.05)
		part.CFrame = CFrame.new(0, -5000, 0)
		part.Parent = f
		local sg = Instance.new("SurfaceGui")
		sg.Name = "Chevron"
		sg.Face = Enum.NormalId.Front
		sg.LightInfluence = 0
		sg.Brightness = 1.5
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 24
		sg.AlwaysOnTop = false
		sg.Enabled = false
		sg.Parent = part
		local img = Instance.new("ImageLabel")
		img.Name = "Image"
		img.BackgroundTransparency = 1
		img.Size = UDim2.fromScale(1, 1)
		img.Image = L.Image
		img.ImageTransparency = 0
		img.Parent = sg
		table.insert(pool, { part = part, gui = sg, img = img, on = false, tr = 0, used = false })
	end
end

local function parentFolder(on: boolean)
	if not folder then
		return
	end
	local want: Instance? = nil
	if on then
		want = if D and D.world then D.world elseif RunService:IsRunning() then workspace else nil
	end
	if folder.Parent ~= want then
		(folder :: Instance).Parent = want
	end
end

local function hidePool(pool: { any })
	for _, a in pool do
		if a.on then
			a.on = false
			a.gui.Enabled = false
		end
	end
end
local function hideAll()
	for _, pool in pools do
		hidePool(pool)
	end
	parentFolder(false)
	S.shown = false
end

-- one arrow: lying on the surface (n out of it), its tip along dir
local function setArrow(a: any, p: Vector3, n: Vector3, dir: Vector3, alpha: number)
	if alpha < 0.004 then
		return
	end
	local Z = -n
	local X = dir:Cross(Z)
	a.part.CFrame = CFrame.fromMatrix(p + n * L.Lift, X, dir, Z)
	local tr = 1 - math.clamp(alpha, 0, 1)
	if math.abs(tr - a.tr) > 0.01 then
		a.tr = tr
		a.img.ImageTransparency = tr
	end
	if not a.on then
		a.on = true
		a.gui.Enabled = true
	end
	a.used = true
end
local function pulse(x: number): number
	return 0.82 + 0.18 * math.sin(x / 30 - now() * 3)
end
local function offUnused(pool: { any })
	for _, a in pool do
		if not a.used and a.on then
			a.on = false
			a.gui.Enabled = false
		end
	end
end

-- The NEAR part: the car's own short line onto the way, carrying the SAME lattice as the way (D past Dm, measured back from
-- where it joins the way, Jp), so the near part and the way are one evenly spaced line. On the ground: from the ground under
-- the car (in the air: from the car straight down to it first) to Jp, at least HeadLen long (MergeK x how far off the way
-- the car is, at most MergeMax; that length eased by MergeRate studs/s, the drop's by DropRate: a ledge changes the ground
-- under the car at once); up a wall, across its face. On the way (in its lane's middle) it lies along the way itself.
local function nearOf(T: any, pos: Vector3, g: Vector3?, dt: number): any
	local Dc = T.dj
	local Jc = pointAt(T, Dc)
	local i = stretchAt(T, Dc)
	local along = T.verts[i + 1] - T.verts[i]
	along = if along.Magnitude > 1e-3 then along.Unit else Vector3.zero
	-- (how far off the way: across it only, so the body's place catching up along it never counts)
	local function across(d: Vector3): number
		return (d - along * d:Dot(along)).Magnitude
	end
	-- (it never joins past a change between the ground and a wall: onto a wall it joins at the wall's foot, up a wall at its
	-- top, so it never runs flat over the ground to a point up a wall or out off a wall's top)
	local wallHere = T.kinds[i] == "wall"
	local reach = L.MergeMax
	if wallHere then
		-- (up a wall: within the stretch the body is on, whose line lies on the face; the next one may be a proud band)
		reach = math.max(0, Dc - T.D[i + 1])
	else
		for k = i, #T.verts - 1 do
			if T.D[k] < Dc - L.MergeMax then
				break
			end
			if T.kinds[k] == "wall" then
				reach = math.max(0, Dc - T.D[k])
				break
			end
		end
	end
	local function joinAt(lateral: number): number
		local m = math.min(math.max(math.sqrt(math.max(0, L.HeadLen * L.HeadLen - lateral * lateral)), L.MergeK * lateral), L.MergeMax, reach)
		if T.mergeS == nil or dt <= 0 then
			T.mergeS = m
		else
			T.mergeS += math.clamp(m - T.mergeS, -L.MergeRate * dt, L.MergeRate * dt)
		end
		-- (never past its reach, however fast the body comes up to a wall's foot or a wall's top)
		T.mergeS = math.min(T.mergeS, reach)
		return math.max(0, Dc - T.mergeS)
	end
	if T.kinds[i] == "wall" then
		local n = T.norms[i] or Vector3.xAxis
		local pw = pos - n * (pos - Jc):Dot(n)
		local Dm = joinAt(across(pw - Jc))
		local Jp = pointAt(T, Dm)
		local d = pw - Jp
		local len = d.Magnitude
		return { mode = "wall", Dm = Dm, Jp = Jp, from = pw, n = n, u = if len > 1e-3 then d.Unit else Vector3.zero, lenG = len, up = 0, total = len }
	end
	local upRaw = if g then pos.Y - g.Y else 0
	if T.upS == nil or dt <= 0 then
		T.upS = upRaw
	else
		T.upS += math.clamp(upRaw - T.upS, -L.DropRate * dt, L.DropRate * dt)
	end
	local up = if T.upS > L.DropMin then T.upS else 0
	local gp = if up > 0 then pos - Y * up else (g or (pos - Y * 2.5))
	local dd = gp - Jc
	local Dm = joinAt(across(Vector3.new(dd.X, 0, dd.Z)))
	local Jp = pointAt(T, Dm)
	local uxz = Vector3.new(gp.X - Jp.X, 0, gp.Z - Jp.Z)
	local lenG = uxz.Magnitude
	return { mode = "ground", Dm = Dm, Jp = Jp, g = gp, top = pos, u = if lenG > 1e-3 then uxz.Unit else Vector3.zero, lenG = lenG,
		up = up, dropFade = math.clamp((T.upS - L.DropMin) / L.DropFade, 0, 1), total = lenG + up,
		rayTop = math.max(gp.Y, Jp.Y) + 6, rayLen = math.abs(gp.Y - Jp.Y) + 18 }
end

-- a near arrow h studs back from Jp toward the car: (place, normal, its way on, its fade, kind)
local NEAR_SAMPLES = { -1.5, -0.5, 0.5, 1.5 }
local function nearPoint(nr: any, h: number): (Vector3, Vector3, Vector3, number, string)
	-- (one the car has gone past, past the near part's car end, goes on along the same line behind it while it fades: the
	-- spacing stays even)
	if nr.mode == "wall" then
		-- (in the face's plane: it joins within the stretch the body is on, whose line lies on the face; a ray confirms a face
		-- is there, else it fades out where it would be)
		local q = nr.Jp + nr.u * h
		local r = workspace:Raycast(q + nr.n * 1.5, -nr.n * 3, rayParams)
		return q, nr.n, -nr.u, if r and (r.Position - q).Magnitude < 0.75 and h <= nr.lenG then 1 else 0, "near"
	end
	if h <= nr.lenG or nr.up <= 0 then
		local x, z = nr.Jp.X + nr.u.X * h, nr.Jp.Z + nr.u.Z * h
		local fade = if h > nr.lenG then 0 else 1
		-- (the surface at 4 points 3 studs along the line round it, its height averaged: over an edge, a kerb, a road slab
		-- over a ditch, it ramps across as the way's own arrows do instead of stepping in a frame)
		local sumY, sumN, got = 0, Vector3.zero, 0
		for _, off in NEAR_SAMPLES do
			local d = h + off
			local p, n = surfaceDown(nr.Jp.X + nr.u.X * d, nr.Jp.Z + nr.u.Z * d, nr.rayTop, nr.rayLen)
			if p and not insideSolid(p + (n or Y) * (L.Lift + 0.12)) then
				sumY += p.Y
				sumN += n or Y
				got += 1
			end
		end
		if got > 0 then
			-- (at the edge of a gap only some of them: going out as it goes on)
			return Vector3.new(x, sumY / got, z), if sumN.Magnitude > 1e-3 then sumN.Unit else Y, -nr.u, fade * got / #NEAR_SAMPLES, "near"
		end
		-- (no surface here, or inside something: it fades out where it would be)
		local t = if nr.lenG > 1e-3 then math.clamp(h / nr.lenG, 0, 1) else 0
		return Vector3.new(x, nr.Jp.Y + (nr.g.Y - nr.Jp.Y) * t, z), Y, -nr.u, 0, "near"
	end
	-- the drop, up from the ground under the car to it (facing the camera, pointing down to the next one)
	local d = math.min(h - nr.lenG, nr.up)
	local cam = cameraPos()
	local toCam = if cam then Vector3.new(cam.X - nr.top.X, 0, cam.Z - nr.top.Z) else Vector3.zero
	local nn = if toCam.Magnitude > 1e-3 then toCam.Unit else Vector3.zAxis
	return nr.g + Y * d - nn * L.Lift, nn, -Y, if h - nr.lenG > nr.up then 0 else nr.dropFade, "drop"
end

-- THE trail, one line from the car onto the way and along it to the start. Every arrow is a place on one lattice (m: D =
-- m x Spacing - Speed x t from the way's end; past Dm it is on the near part), so the line is evenly spaced through the join,
-- and each arrow points at the next one. Its own visibility (T.shown[m]) follows what is asked by at most FadeRate a second,
-- so however fast the car goes an arrow fades, never pops. own (a change of way): { lim, k }: the arrows off the two ways'
-- common part (on the way at D <= lim) shown at k (0 while the old one's go)
local function drawLine(T: any, nr: any, dt: number, kShow: number, own: any?)
	local pool = pools.line
	for _, a in pool do
		a.used = false
	end
	local Sp = L.Spacing
	local base = now() * L.Speed
	local Dm = nr.Dm
	local Dtop = Dm + nr.total
	local loRaw = Dtop - L.Ahead
	local N = #pool
	local mHi = math.floor((Dtop + base) / Sp)
	local mLo = math.max(math.ceil((math.max(0, loRaw) + base) / Sp), mHi - N + 1)
	local shown = T.shown
	local ms: { number } = {}
	for m = mHi, mLo, -1 do
		table.insert(ms, m)
	end
	for m in shown do
		if m > mHi or m < mLo then
			table.insert(ms, m)
		end
	end
	table.sort(ms, function(x, y)
		return x > y
	end)
	-- where each one is, what is asked of it
	local items = {}
	for _, m in ms do
		local Dv = m * Sp - base
		local w = 0
		if m <= mHi and m >= mLo then
			w = math.clamp((Dtop - Dv) / L.FadeIn, 0, 1) * math.clamp((Dv - loRaw) / L.FadeOut, 0, 1) * math.clamp(Dv / L.FadeEnd, 0, 1)
		end
		local p, n, fdir, gf, kind = nil, nil, nil, 0, "way"
		if Dv > Dm then
			p, n, fdir, gf, kind = nearPoint(nr, Dv - Dm)
		elseif Dv >= 0 then
			p, n, fdir, gf = tailPoint(T, Dv)
		end
		if own and not (kind == "way" and Dv <= own.lim) then
			w *= own.k
		end
		table.insert(items, { m = m, D = Dv, p = p, n = n, fdir = fdir, w = kShow * w * (gf or 0), kind = kind })
	end
	-- each one eased to it, pointing at the next one along the line (toward the end) when that one has a place
	local step = L.FadeRate * dt
	local drawn = {}
	for i, it in items do
		local cur = shown[it.m] or 0
		local nxt = cur + math.clamp(it.w - cur, -step, step)
		if it.p and it.n and nxt > 0.004 then
			shown[it.m] = nxt
			local dir: Vector3? = it.fdir
			local nb = items[i + 1]
			if nb and nb.m == it.m - 1 and nb.p then
				local d = nb.p - it.p
				d -= it.n * d:Dot(it.n)
				if d.Magnitude > 0.5 then
					dir = d.Unit
				end
			end
			if dir then
				local a = pool[(it.m % N) + 1]
				if not a.used then
					setArrow(a, it.p, it.n, dir, nxt * pulse(it.D))
					table.insert(drawn, { m = it.m, D = it.D, kind = it.kind, alpha = nxt, part = a })
				end
			end
		else
			shown[it.m] = nil
		end
	end
	S.arrows = drawn
	offUnused(pool)
end

local function render(pos: Vector3, g: Vector3?, dt: number)
	parentFolder(true)
	S.shown = true
	local t = now()
	local move = if S.lastPos then (pos - S.lastPos).Magnitude else 0
	S.lastPos = pos
	local lim = move + L.Track * dt
	local kShow = math.clamp((t - S.appearAt) / L.Cross, 0, 1)
	local T = S.tail
	track(T, pos, lim)
	local nr = nearOf(T, pos, g, dt)
	S.near = nr
	S.offDist = flat(pos - pointAt(T, T.dj))
	if S.next then
		-- a change of way, never two at once: first the old way's own part goes (its common part with the new one stays as
		-- it is) ...
		local limA = math.min(S.dsh, nr.Dm)
		drawLine(T, nr, dt, kShow, { lim = limA, k = 0 })
		local base = t * L.Speed
		local left = false
		for m, alpha in T.shown do
			if alpha > 0.004 and m * L.Spacing - base > limA then
				left = true
				break
			end
		end
		if not left or t - S.crossAt >= L.CrossOut then
			-- ... then the new one's comes (from the next frame); the common part's arrows go over to it as they are shown
			local b = S.next
			track(b, pos, math.huge)
			local nb = nearOf(b, pos, g, 0)
			local limB = math.min(S.dsh, limA, nb.Dm)
			for m, alpha in T.shown do
				if m * L.Spacing - base <= limB then
					b.shown[m] = alpha
				end
			end
			S.prev, S.tail, S.next = T, b, nil
			S.switchAt = t
		end
	else
		-- (the new way's own arrows start unseen and come in by their own FadeRate)
		if t - S.switchAt > 0.5 then
			S.prev = nil
		end
		drawLine(T, nr, dt, kShow, nil)
	end
end

-- lay the way again from the body: kept when it is the same way, else taken (the old way's own part going first)
local function relay(pos: Vector3)
	S.checkAt = now() + L.Relay
	local b = newTail(layTail(S.pk, pos))
	S.lays += 1
	if not b then
		return
	end
	local a = S.tail
	if not a then
		S.tail = b
		S.appearAt = now()
		return
	end
	local Dsh = sharedFrom(a, b)
	local dja = a.dj or project(a, pos)
	local djb = project(b, pos)
	-- what is drawn is the same (the body on their common part): keep the old one, nothing changes on screen
	if dja <= Dsh + 0.01 and djb <= Dsh + 0.01 then
		return
	end
	-- the same way, only its start moved with the body, and the body near it: keep it (the near part joins it)
	if fixedSame(a, b) and S.offDist <= L.OffTail then
		return
	end
	if S.next then
		S.checkAt = now() + 0.2 -- (a change is still under way: this one right after it)
		return
	end
	S.next, S.crossAt, S.dsh = b, now(), Dsh
	S.adopts += 1
end

-- the 4 Hz look, the course, the re-lays and the frame
local acc = 1
local function frame(dt: number)
	acc += dt
	if acc >= 0.25 then
		acc = 0
		S.wantId, S.wantPk = wantedTrail()
	end
	local id, pk = S.wantId, S.wantPk
	local pos = bodyPos()
	local hidden = id == nil or pos == nil
	local g: Vector3? = nil
	if not hidden then
		refreshFilter()
		g = groundUnder(pos :: Vector3)
		hidden = courseHidden(id :: string, pk, pos :: Vector3, g)
	end
	if hidden then
		S.id, S.pk, S.tail, S.next, S.prev = nil, nil, nil, nil, nil
		S.arrows = {}
		if S.shown then
			hideAll()
		end
		return
	end
	if id ~= S.id then
		S.id, S.pk, S.tail, S.next, S.prev = id, pk, nil, nil, nil
		S.checkAt = -math.huge
	end
	makePool("line", L.Pool)
	if not S.tail or now() >= S.checkAt then
		relay(pos :: Vector3)
	end
	if not S.tail then
		if S.shown then
			hideAll()
		end
		return
	end
	render(pos :: Vector3, g, dt)
	if S.offDist > L.OffTail and S.checkAt > now() + 0.25 then
		S.checkAt = now() + 0.25
	end
end

function TaskTrailController:Start()
	if not RunService:IsClient() then
		return
	end
	local last = os.clock()
	RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 25, function()
		local t = os.clock()
		local dt = math.min(t - last, 0.25)
		last = t
		local ok, err = pcall(frame, dt)
		if not ok then
			warn("[TaskTrailController]", err)
		end
	end)
end

-- (code checks)
TaskTrailController.debug = {
	setup = function(d: any)
		D = d
		loadData()
		roadCache = { key = "", pts = nil, at = -math.huge }
		courses = {}
		S = freshState()
		acc = 1
	end,
	tick = function(dt: number)
		frame(dt)
	end,
	wanted = function(): (string?, any?)
		return wantedTrail()
	end,
	hidden = function(id: string, pk: any, pos: Vector3): boolean
		loadData()
		refreshFilter(true)
		return courseHidden(id, pk, pos, groundUnder(pos))
	end,
	onCourse = function(id: string, pos: Vector3): boolean
		loadData()
		refreshFilter(true)
		return onCourse(id, pos, groundUnder(pos))
	end,
	-- the way laid from a place, sampled every 3 studs from the body's place on it toward its end (Ahead + 30 of it):
	-- ({ { p, n, s, gap } }, how, the tail)
	lay = function(pk: any, from: Vector3): ({ any }, string, any)
		loadData()
		local T = newTail(layTail(pk, from))
		if not T then
			return {}, "none", nil
		end
		local Dc = project(T, from)
		local pts = {}
		local s = 0
		while true do
			local Dv = Dc - s
			if Dv <= 0 or s > L.Ahead + 30 then
				Dv = math.max(Dv, 0)
				local p, n = snapAt(T, Dv)
				table.insert(pts, { p = p or pointAt(T, Dv), n = n or Y, s = Dc - Dv, gap = p == nil })
				break
			end
			local p, n = snapAt(T, Dv)
			table.insert(pts, { p = p or pointAt(T, Dv), n = n or Y, s = s, gap = p == nil })
			s += 3
		end
		return pts, T.how, T
	end,
	tailPoint = function(T: any, Dv: number): (Vector3?, Vector3?, Vector3?, number)
		return tailPoint(T, Dv)
	end,
	-- (arrows: this frame's drawn ones, { m, D, kind = "way" | "near" | "drop", alpha, part }; changing: a change of way under
	-- way, prev / next: the way going / coming)
	state = function(): any
		return { id = S.id, how = S.tail and S.tail.how, tail = S.tail, next = S.next, prev = S.prev, lays = S.lays, adopts = S.adopts,
			latch = S.latch, offDist = S.offDist, dj = S.tail and S.tail.dj, near = S.near, arrows = S.arrows,
			changing = S.next ~= nil or (now() - S.switchAt) < 0.3 }
	end,
	-- every arrow part
	pool = function(): { any }
		return pools.line
	end,
	pools = function(): any
		return pools
	end,
	folder = function(): Instance?
		return folder
	end,
	destroy = function()
		if folder then
			folder:Destroy()
		end
		folder = nil
		pools = { line = {} }
		D = nil
	end,
}

return TaskTrailController
