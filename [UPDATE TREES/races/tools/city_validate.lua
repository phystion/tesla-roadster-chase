-- city agent: validator for the 7 GROUND race routes (races.rbxl, EDIT mode, touches nothing: queries only).
-- Loads each track module from src/ReplicatedStorage/Shared/Race/Tracks/<Id>.lua (or from Studio with opts.studio),
-- the route lines from tools/city_paths.json (written by tools/city_design.py: every path point with its surface Y)
-- and RoadNetwork from pre/ (pure data). Checks:
--   shape      kind Ground, allowFly not false (every race allows FLY since 2026-11-06), order even 2..14, 8 grid
--              slots, ids start with "City"
--   inside     every checkpoint, respawn, grid slot and feature inside the city's EdgeWall (8 rays out must hit it)
--   path       a drivable line between consecutive checkpoints: ground under every 4 studs (no hole, no water), no steep
--              ground, no step over 2.4 studs, nothing solid in a car-sized box along it (stunt segments skipped:
--              loops, jumps); poles / posts are warnings, blocks are failures
--   gates      the box covers the road it stands on (RoadNetwork width), posts not inside a building, nothing drivable
--              open beside a gate a car could pass by (warning)
--   lanes      no collidable feature (Ramp / Loop / Wall / Road / Platform) on a traffic lane
--   grid       8 slots on flat ground, clear (VehicleService's spawn guard rule), behind the start / finish line on
--              its road (tracks2: the grid stands in the lanes; racers ghost the traffic), a clear run ahead
--   respawn    on the ground (within 1 stud of its Y, flat), clear (spawn guard rule)
--   features   hoops reachable (from the road, a wall ride or a jump), float zones can't hold a car (lift vs gravity)
-- Run:
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/races/tools/city_validate.lua", true))()(
--       { post = "http://127.0.0.1:58773/validate_out.json" })
-- opts.ids = { "CityRing" } limits the run; opts.studio = true reads the modules pushed into Studio instead of src/.
local HS = game:GetService("HttpService")
local CS = game:GetService("CollectionService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/races/"
local IDS = { "CityDowntown", "CityRing", "CityCoast", "CityUptown", "CityIndustry", "CityPark", "CityViaduct" }
local Y = Vector3.yAxis

-- VehicleService's spawn guard (pre/ServerScriptService/Services/VehicleService.lua blockedAt), ported
local FOOT = Vector3.new(8, 5, 17)
local FOOT_LIFT, LOW_LIFT, PATH_AHEAD = 0.8, 0.25, 8
local NOT_SOLID_TAGS = { "PlayerSpawn", "PoliceSpawn", "GarageZone", "StuntGate" }
local FLOAT_GRAVITY = 0.3 -- FeatureConfig.Float.Gravity (share of the car's gravity left)
local HOOP_MARGIN = 2 -- FeatureConfig.Hoop.Margin
local RIDE = 1.85 -- AChassis Tune.Rig.ChassisY: the chassis centre over the road

local function thin(p: BasePart): boolean
	local s = p.Size
	local a, b, c = s.X, s.Y, s.Z
	local lo1 = math.min(a, b, c)
	local lo2
	if lo1 == a then
		lo2 = math.min(b, c)
	elseif lo1 == b then
		lo2 = math.min(a, c)
	else
		lo2 = math.min(a, b)
	end
	return lo2 < 4
end

local function blocking(part: BasePart): boolean
	if part.Transparency >= 0.9 and not part.CanCollide then
		return false
	end
	for _, tag in NOT_SOLID_TAGS do
		if CS:HasTag(part, tag) then
			return false
		end
	end
	return true
end

local function boxesOverlap(ca: CFrame, ha: Vector3, cb: CFrame, hb: Vector3): boolean
	local A = { ca.RightVector, ca.UpVector, ca.LookVector }
	local B = { cb.RightVector, cb.UpVector, cb.LookVector }
	local axes = { A[1], A[2], A[3], B[1], B[2], B[3] }
	for i = 1, 3 do
		for j = 1, 3 do
			local c = A[i]:Cross(B[j])
			if c.Magnitude > 1e-4 then
				table.insert(axes, c.Unit)
			end
		end
	end
	local d = cb.Position - ca.Position
	local ea = { ha.X, ha.Y, ha.Z }
	local eb = { hb.X, hb.Y, hb.Z }
	for _, ax in axes do
		local ra = 0
		for i = 1, 3 do
			ra += ea[i] * math.abs(A[i]:Dot(ax))
		end
		local rb = 0
		for i = 1, 3 do
			rb += eb[i] * math.abs(B[i]:Dot(ax))
		end
		if math.abs(d:Dot(ax)) > ra + rb then
			return false
		end
	end
	return true
end

-- oriented box vs wedge (VehicleService wedgeOverlaps, ported)
local function wedgeOverlaps(ca: CFrame, ha: Vector3, w: BasePart): boolean
	local cf, h = w.CFrame, w.Size / 2
	local pts = {
		cf * Vector3.new(-h.X, -h.Y, -h.Z), cf * Vector3.new(h.X, -h.Y, -h.Z),
		cf * Vector3.new(-h.X, -h.Y, h.Z), cf * Vector3.new(h.X, -h.Y, h.Z),
		cf * Vector3.new(-h.X, h.Y, h.Z), cf * Vector3.new(h.X, h.Y, h.Z),
	}
	local slope = cf:VectorToWorldSpace(Vector3.new(0, h.Z, -h.Y))
	slope = if slope.Magnitude > 1e-4 then slope.Unit else cf.UpVector
	local slopeDir = cf:VectorToWorldSpace(Vector3.new(0, h.Y, h.Z)).Unit
	local axes = { ca.RightVector, ca.UpVector, ca.LookVector, cf.RightVector, cf.UpVector, cf.LookVector, slope }
	for _, e1 in { ca.RightVector, ca.UpVector, ca.LookVector } do
		for _, e2 in { cf.RightVector, cf.UpVector, cf.LookVector, slopeDir } do
			local c = e1:Cross(e2)
			if c.Magnitude > 1e-4 then
				table.insert(axes, c.Unit)
			end
		end
	end
	for _, ax in axes do
		local c = ca.Position:Dot(ax)
		local r = math.abs(ca.RightVector:Dot(ax)) * ha.X + math.abs(ca.UpVector:Dot(ax)) * ha.Y + math.abs(ca.LookVector:Dot(ax)) * ha.Z
		local lo, hi = math.huge, -math.huge
		for _, q in pts do
			local d = q:Dot(ax)
			lo, hi = math.min(lo, d), math.max(hi, d)
		end
		if hi < c - r or lo > c + r then
			return false
		end
	end
	return true
end

local function skipList(): { Instance }
	local list = {}
	for _, n in { "Races", "RideAssist", "LocalTraffic", "LocalEffects", "Wrecks" } do
		local f = workspace:FindFirstChild(n)
		if f then
			table.insert(list, f)
		end
	end
	-- every agent's edit-mode race previews (RacePreview_city, RacePreview_sky, ...) are not the city
	for _, c in workspace:GetChildren() do
		if string.sub(c.Name, 1, 12) == "RacePreview_" then
			table.insert(list, c)
		end
	end
	return list
end

local function groundParams(): RaycastParams
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	p.RespectCanCollide = true
	p.IgnoreWater = false
	p.FilterDescendantsInstances = skipList()
	return p
end

-- first non-thin collidable surface under p (from p.Y + up down by up + down)
local function groundAt(p: Vector3, up: number?, down: number?): RaycastResult?
	local params = groundParams()
	local u, d = up or 12, down or 40
	local origin = p + Vector3.new(0, u, 0)
	for _ = 1, 6 do
		local res = workspace:Raycast(origin, Vector3.new(0, -(u + d), 0), params)
		if not res then
			return nil
		end
		local inst = res.Instance
		if inst:IsA("Terrain") or not (inst:IsA("BasePart") and thin(inst)) then
			return res
		end
		params:AddToFilter(inst)
		origin = Vector3.new(p.X, res.Position.Y - 0.05, p.Z)
	end
	return nil
end

-- VehicleService.blockedAt, ported (edit mode: no traffic, players or wrecks to skip)
local guardParams = OverlapParams.new()
guardParams.FilterType = Enum.RaycastFilterType.Exclude
guardParams.RespectCanCollide = false
local function blockedAt(ground: CFrame): BasePart?
	local list = skipList()
	local base = ground
	local fp = groundParams()
	local fl = workspace:Raycast(ground.Position + Vector3.new(0, 3, 0), Vector3.new(0, -8, 0), fp)
	if fl and fl.Normal.Y > 0.7 then
		table.insert(list, fl.Instance)
		local up = fl.Normal
		local look = Vector3.new(ground.LookVector.X, 0, ground.LookVector.Z).Unit
		look = (look - up * look:Dot(up)).Unit
		base = CFrame.fromMatrix(fl.Position, look:Cross(up), up)
	end
	guardParams.FilterDescendantsInstances = list
	local cf = base * CFrame.new(0, FOOT_LIFT + FOOT.Y / 2, 0)
	for _, part in workspace:GetPartBoundsInBox(cf, FOOT, guardParams) do
		if blocking(part) and (if part:IsA("WedgePart") then wedgeOverlaps(cf, FOOT / 2, part) else boxesOverlap(cf, FOOT / 2, part.CFrame, part.Size / 2)) then
			return part
		end
	end
	local boxes = {
		{ base * CFrame.new(0, LOW_LIFT + (FOOT_LIFT - LOW_LIFT) / 2, 0), Vector3.new(FOOT.X, FOOT_LIFT - LOW_LIFT, FOOT.Z) },
		{ base * CFrame.new(0, LOW_LIFT + 2, -(FOOT.Z / 2 + PATH_AHEAD / 2)), Vector3.new(FOOT.X - 0.6, 4, PATH_AHEAD) },
	}
	for _, box in boxes do
		for _, part in workspace:GetPartBoundsInBox(box[1], box[2], guardParams) do
			if part.CanCollide and blocking(part) and (if part:IsA("WedgePart") then wedgeOverlaps(box[1], box[2] / 2, part) else boxesOverlap(box[1], box[2] / 2, part.CFrame, part.Size / 2)) then
				return part
			end
		end
	end
	return nil
end

local function short(inst: Instance?): string
	if not inst then
		return "?"
	end
	if inst:IsA("Terrain") then
		return "Terrain"
	end
	local s = inst:GetFullName()
	s = string.gsub(s, "^Workspace%.Map%.", "")
	return s
end

local function r1(v: number): number
	return math.floor(v * 10 + 0.5) / 10
end

local function fmtV(v: Vector3): string
	return string.format("(%d, %d, %d)", math.floor(v.X + 0.5), math.floor(v.Y + 0.5), math.floor(v.Z + 0.5))
end

-- traffic edges as 2D segments with half widths
local function laneSegments(RN: any): { any }
	local out = {}
	for _, e in RN.Edges do
		if e.traffic then
			local a, b = RN.Nodes[e.a], RN.Nodes[e.b]
			table.insert(out, { a = a, b = b, hw = e.width / 2, e = e })
		end
	end
	return out
end

local function distSeg2(p: Vector3, a: Vector3, b: Vector3): (number, number)
	local ax, az, bx, bz = a.X, a.Z, b.X, b.Z
	local dx, dz = bx - ax, bz - az
	local L = dx * dx + dz * dz
	local t = if L > 1e-9 then math.clamp(((p.X - ax) * dx + (p.Z - az) * dz) / L, 0, 1) else 0
	local qx, qz = ax + dx * t, az + dz * t
	local yq = a.Y + (b.Y - a.Y) * t
	return math.sqrt((p.X - qx) ^ 2 + (p.Z - qz) ^ 2), yq
end

-- the nearest traffic lane (edge) to p at about p's level: distance to its centre line, its half width, the edge
local function nearestLane(lanes: { any }, p: Vector3): (number, number, any)
	local best, hw, be = math.huge, 0, nil
	for _, s in lanes do
		local d, yq = distSeg2(p, s.a, s.b)
		if math.abs(yq + 0.4 - p.Y) < 9 and d < best then
			best, hw, be = d, s.hw, s.e
		end
	end
	return best, hw, be
end

-- The EdgeWall runs along the city's west, north and east edges (the sea closes the south): "inside" = inside the
-- convex hull of its parts (XZ). Returns the distance inside (negative = outside).
local hullCache: { Vector2 }? = nil
local function edgeHull(): { Vector2 }
	if hullCache then
		return hullCache
	end
	local pts = {}
	for _, n in { "EdgeWall", "EdgeWallNorth" } do
		local f = workspace.Map:FindFirstChild(n)
		if f then
			for _, p in f:GetDescendants() do
				if p:IsA("BasePart") then
					table.insert(pts, Vector2.new(p.Position.X, p.Position.Z))
				end
			end
		end
	end
	table.sort(pts, function(a, b)
		return if a.X == b.X then a.Y < b.Y else a.X < b.X
	end)
	local function cross(o: Vector2, a: Vector2, b: Vector2): number
		return (a.X - o.X) * (b.Y - o.Y) - (a.Y - o.Y) * (b.X - o.X)
	end
	local lower, upper = {}, {}
	for _, p in pts do
		while #lower >= 2 and cross(lower[#lower - 1], lower[#lower], p) <= 0 do
			table.remove(lower)
		end
		table.insert(lower, p)
	end
	for i = #pts, 1, -1 do
		local p = pts[i]
		while #upper >= 2 and cross(upper[#upper - 1], upper[#upper], p) <= 0 do
			table.remove(upper)
		end
		table.insert(upper, p)
	end
	table.remove(lower)
	table.remove(upper)
	local hull = lower
	for _, p in upper do
		table.insert(hull, p)
	end
	hullCache = hull
	return hull
end

local function insideEdge(p: Vector3): number
	local hull = edgeHull()
	local q = Vector2.new(p.X, p.Z)
	local best = math.huge
	for i = 1, #hull do
		local a, b = hull[i], hull[(i % #hull) + 1]
		local e = b - a
		-- counter-clockwise hull: inside is on the left of every edge
		local c = (e.X * (q.Y - a.Y) - e.Y * (q.X - a.X)) / e.Magnitude
		best = math.min(best, c)
	end
	return best
end

-- solid things on the line from a to b (surface points): rays at three heights and three offsets across a car's
-- width, so a MeshPart counts only where its collision geometry really is
local lineParams = RaycastParams.new()
lineParams.FilterType = Enum.RaycastFilterType.Exclude
lineParams.RespectCanCollide = true
local function lineHits(a: Vector3, b: Vector3): { BasePart }
	local d = b - a
	local flat = Vector3.new(d.X, 0, d.Z)
	if flat.Magnitude < 0.5 then
		return {}
	end
	local right = flat.Unit:Cross(Y)
	lineParams.FilterDescendantsInstances = skipList()
	local out = {}
	for _, h in { 1.6, 3.0, 4.4 } do
		for _, o in { -3, 0, 3 } do
			local s = a + Y * h + right * o
			local res = workspace:Raycast(s, (b + Y * h + right * o) - s, lineParams)
			if res and res.Instance:IsA("BasePart") and not res.Instance:IsA("Terrain") then
				local inst = res.Instance
				if not CS:HasTag(inst, "Stick") and not CS:HasTag(inst, "Ramp") and res.Normal.Y < 0.7 then
					table.insert(out, inst)
				end
			end
		end
	end
	return out
end

return function(opts: any?)
	opts = opts or {}
	local ids = opts.ids or IDS
	local t0 = os.clock()
	local RN = loadstring(HS:GetAsync(BASE .. "pre/ReplicatedStorage/Shared/RoadNetwork.lua", true))()
	local lanes = laneSegments(RN)
	local paths = HS:JSONDecode(HS:GetAsync(BASE .. "tools/city_paths.json", true))
	local report = {}
	local summary = {}
	local seenIds, seenOrders = {}, {}

	for _, id in ids do
		local rec = { id = id, fail = {}, warn = {}, info = {} }
		table.insert(report, rec)
		local function F(s: string)
			table.insert(rec.fail, s)
		end
		local function W(s: string)
			table.insert(rec.warn, s)
		end
		local function I(s: string)
			table.insert(rec.info, s)
		end
		local src
		if opts.studio then
			local m = game:GetService("ReplicatedStorage"):FindFirstChild("Shared")
			m = m and m:FindFirstChild("Race")
			m = m and m:FindFirstChild("Tracks")
			m = m and m:FindFirstChild(id)
			src = m and (m :: any).Source
		else
			local ok, body = pcall(function()
				return HS:GetAsync(BASE .. "src/ReplicatedStorage/Shared/Race/Tracks/" .. id .. ".lua", true)
			end)
			src = ok and body or nil
		end
		if not src then
			F("module not found")
			continue
		end
		local fn, err = loadstring(src, "=" .. id)
		if not fn then
			F("does not compile: " .. tostring(err))
			continue
		end
		local okT, T = pcall(fn)
		if not okT or type(T) ~= "table" then
			F("does not return a table: " .. tostring(T))
			continue
		end

		-- shape ------------------------------------------------------------------------------------------
		if T.id ~= id then
			F("id " .. tostring(T.id) .. " ~= module name")
		end
		if string.sub(tostring(T.id), 1, 4) ~= "City" then
			F("id must start with City")
		end
		if seenIds[T.id] then
			F("duplicate id")
		end
		seenIds[T.id] = true
		if T.kind ~= "Ground" then
			F("kind " .. tostring(T.kind))
		end
		if T.allowFly == false then
			F("allowFly must not be false (every race allows FLY)")
		end
		if type(T.order) ~= "number" or T.order % 2 ~= 0 or T.order < 2 or T.order > 14 then
			F("order " .. tostring(T.order) .. " (ground = even 2..14)")
		elseif seenOrders[T.order] then
			F("order " .. T.order .. " used twice")
		end
		seenOrders[T.order or -1] = true
		local words = #string.split(tostring(T.name), " ")
		if words > 2 or string.find(string.lower(tostring(T.name)), "tesla", 1, true) then
			F("name '" .. tostring(T.name) .. "' (1-2 short words, no Tesla)")
		end
		if type(T.grid) ~= "table" or #T.grid ~= 8 then
			F("grid needs 8 slots")
		end
		local cps = T.checkpoints or {}
		if #cps < 3 then
			F("fewer than 3 checkpoints")
		end
		local laps = T.laps or 1
		local closed = T.closed == true or laps > 1

		-- inside the EdgeWall --------------------------------------------------------------------------------
		local minHits, worst = math.huge, ""
		local function inside(p: Vector3, what: string)
			local h = insideEdge(p)
			if h < minHits then
				minHits, worst = h, what
			end
			if h < 20 then
				F(string.format("%s %s outside the EdgeWall or within 20 studs of it (%.0f inside)", what, fmtV(p), h))
			end
		end
		for i, cp in cps do
			inside(cp.cf.Position, "cp " .. i)
			if cp.respawn then
				inside(cp.respawn.Position, "respawn " .. i)
			end
		end
		for i, g in T.grid or {} do
			inside(g.Position, "grid " .. i)
		end
		for i, f in T.features or {} do
			inside(f.cf.Position, "feature " .. i .. " " .. tostring(f.kind))
		end
		I(string.format("inside the EdgeWall's hull: closest point %.0f studs inside (%s)", minHits, worst))

		-- the route line between checkpoints -------------------------------------------------------------------
		local P = paths[id]
		local samples, holes, steep, steps, poles, blocks = 0, 0, 0, 0, {}, {}
		local maxStep, length = 0, 0
		if not P then
			F("no route line in tools/city_paths.json")
		else
			local pts = P.path
			local n = #pts
			local last = if closed then n else n - 1
			for k = 1, last do
				local a, b = pts[k], pts[(k % n) + 1]
				local A, B = Vector3.new(a.x, a.y, a.z), Vector3.new(b.x, b.y, b.z)
				length += (B - A).Magnitude
				if a.feature or b.feature or (a.gap and b.gap) then
					continue -- a stunt span (loop, air gate) or a jump's gap: the gates check those
				end
				local d = Vector3.new(B.X - A.X, 0, B.Z - A.Z)
				local L = d.Magnitude
				local steps_n = math.max(1, math.ceil(L / 4))
				local prevY = nil
				local prevG: Vector3? = nil
				for s = 0, steps_n do
					local t = s / steps_n
					local q = A:Lerp(B, t)
					-- two rays half a stud apart, the higher hit wins (a ray down a hairline joint between two deck
					-- slabs would read the pier cap under them)
					local res = groundAt(q, 14, 30)
					local res2 = groundAt(q + Vector3.new(0.6, 0, 0.6), 14, 30)
					if res2 and (not res or res2.Position.Y > res.Position.Y + 0.3) then
						res = res2
					end
					samples += 1
					if not res then
						holes += 1
						if holes <= 6 then
							F(string.format("no ground under the line at %s (between path points %d and %d)", fmtV(q), k, (k % n) + 1))
						end
						prevY = nil
						prevG = nil
						continue
					end
					if res.Material == Enum.Material.Water then
						holes += 1
						F("water under the line at " .. fmtV(q))
					end
					if res.Normal.Y < 0.75 and not CS:HasTag(res.Instance, "Ramp") and not CS:HasTag(res.Instance, "Stick") then
						steep += 1
						if steep <= 4 then
							W(string.format("steep ground (%.2f) at %s on %s", res.Normal.Y, fmtV(res.Position), short(res.Instance)))
						end
					end
					if prevY then
						local dy = math.abs(res.Position.Y - prevY)
						maxStep = math.max(maxStep, dy)
						if dy > 2.4 then
							steps += 1
							if steps <= 6 then
								W(string.format("a %.1f-stud step at %s (%s)", dy, fmtV(res.Position), short(res.Instance)))
							end
						end
					end
					prevY = res.Position.Y
					if prevG then
						for _, part in lineHits(prevG, res.Position) do
							local key = short(part)
							local bucket = if thin(part) then poles else blocks
							if not bucket[key] then
								bucket[key] = string.format("%s (part at %s, size %s)", fmtV(res.Position), fmtV(part.Position), fmtV(part.Size))
							end
						end
					end
					prevG = res.Position
				end
			end
			for key, at in blocks do
				F("solid part on the line: " .. key .. " at " .. at)
			end
			for key, at in poles do
				W("pole / post on the line: " .. key .. " at " .. at)
			end
		end
		I(string.format("route line: %d samples, lap %.0f studs, %d holes, %d steep, %d steps (max %.1f)", samples, length, holes, steep, steps, maxStep))

		-- every gate faces along the route: the line arrives at it and leaves it going the gate's way (a gate set
		-- against the route, or the next one placed behind it, makes a racer turn back)
		if P then
			local pts = P.path
			local n = #pts
			local ci = 0
			local facing = 0
			for k = 1, n do
				local q = pts[k]
				if q.cp then
					ci = q.cp
					local cp = cps[ci]
					if cp and cp.cf.UpVector.Y > 0.5 then
						local look = Vector3.new(cp.cf.LookVector.X, 0, cp.cf.LookVector.Z).Unit
						local here = Vector3.new(q.x, 0, q.z)
						local prev = if k > 1 then pts[k - 1] elseif closed then pts[n] else nil
						local nxt = if k < n then pts[k + 1] elseif closed then pts[1] else nil
						local bad = {}
						if prev then
							local d = here - Vector3.new(prev.x, 0, prev.z)
							if d.Magnitude > 1 and d.Unit:Dot(look) < 0.2 then
								table.insert(bad, string.format("arrives at %.0f deg", math.deg(math.acos(math.clamp(d.Unit:Dot(look), -1, 1)))))
							end
						end
						if nxt then
							local d = Vector3.new(nxt.x, 0, nxt.z) - here
							if d.Magnitude > 1 and d.Unit:Dot(look) < 0.2 then
								table.insert(bad, string.format("leaves at %.0f deg", math.deg(math.acos(math.clamp(d.Unit:Dot(look), -1, 1)))))
							end
						end
						if #bad > 0 then
							F(string.format("cp %d faces against the route: the line %s to its heading", ci, table.concat(bad, " and ")))
						else
							facing += 1
						end
					end
				end
			end
			I(string.format("gates facing along the route: %d", facing))
		end

		-- gates ------------------------------------------------------------------------------------------------
		local postBad, openSide = 0, 0
		rec.corridor = {}
		for i, cp in cps do
			local cf: CFrame = cp.cf
			local size: Vector3 = cp.size or Vector3.new(46, 26, 10)
			if cf.UpVector.Y < 0.5 then
				I(string.format("cp %d is a loop-top gate at %s (only a car riding the loop crosses it)", i, fmtV(cf.Position)))
				continue
			end
			-- the drivable corridor across the gate: walk out each side until something solid, a bank / drop or
			-- no ground (used by city_design.py to fit the gate widths)
			local base = groundAt(cf.Position, 4, 30)
			local cor = {}
			for _, sx in { -1, 1 } do
				local reach = 0
				local from = (base and base.Position) or cf.Position
				local dir = cf.RightVector * sx
				for step = 2, 70, 2 do
					local q = from + dir * step
					local g = groundAt(q, 6, 10)
					if not g or g.Material == Enum.Material.Water or math.abs(g.Position.Y - from.Y) > 2.6 or g.Normal.Y < 0.8 then
						break
					end
					local h = workspace:Raycast(from + dir * (step - 2) + Y * 2.6, dir * 2, groundParams())
					if h and not thin(h.Instance) then
						break
					end
					reach = step
				end
				table.insert(cor, reach)
			end
			rec.corridor[i] = cor
			-- the road under it: the gate covers its full width
			local d, hw, e = nearestLane(lanes, cf.Position)
			if e and d < hw then
				local across = math.abs(cf.RightVector:Dot((RN.Nodes[e.b] - RN.Nodes[e.a]).Unit))
				if across < 0.5 and size.X < e.width + 2 then
					F(string.format("cp %d gate %.0f wide on a %d-wide road (%s)", i, size.X, e.width, tostring(e.road)))
				end
			end
			-- posts (the drawn arch's pylons, visual only: cp.arch w / x / yl / yr, else the box's edges): a ray down the
			-- post's line must reach the post's foot first, and no solid face may stand within 1 stud of it (Hoop-style
			-- gates and arch none have no posts)
			local A = cp.arch
			local noPosts = cp.style == "Hoop" or (A and A.none)
			for _, sx in (if noPosts then {} else { -1, 1 }) :: { number } do
				local half = if A and A.w then A.w / 2 else size.X / 2
				local foot = if A then (if sx < 0 then A.yl else A.yr) or -(A.base or 0) else 0
				local post = (cf * CFrame.new((if A and A.x then A.x else 0) + sx * half, foot, 0)).Position
				local top = workspace:Raycast(post + Y * 30, Y * -40, groundParams())
				local bad = nil
				if top and top.Position.Y > post.Y + 1 and top.Position.Y < post.Y + 27 and not CS:HasTag(top.Instance, "Stick") then
					bad = short(top.Instance)
				end
				if not bad then
					for _, dir in { cf.RightVector, -cf.RightVector, cf.LookVector, -cf.LookVector } do
						local h = workspace:Raycast(post + Y * 6 - dir * 1.2, dir * 2.4, groundParams())
						if h and not h.Instance:IsA("Terrain") and not thin(h.Instance) and not CS:HasTag(h.Instance, "Stick") then
							bad = short(h.Instance)
							break
						end
					end
				end
				if bad then
					postBad += 1
					W(string.format("cp %d post (%s) in or under %s", i, if sx < 0 then "left" else "right", bad))
				end
			end
			-- open ground beside the gate a car could drive round it by (a gate already reaching 40+ studs out on that
			-- side is fitted to its cap: the open ground beyond is a field, counted as info)
			for _, sx in { -1, 1 } do
				local o = cf.Position + Y * 3
				local dir = cf.RightVector * sx
				local hit = workspace:Raycast(o, dir * (size.X / 2 + 14), groundParams())
				if not hit then
					local beyond = cf.Position + dir * (size.X / 2 + 8)
					local g = groundAt(beyond, 6, 8)
					if g and g.Normal.Y > 0.9 and math.abs(g.Position.Y - cf.Position.Y) < 2.5 then
						openSide += 1
						local msg = string.format("cp %d (%.0f wide): flat ground open %s of the gate (%s)", i, size.X, if sx < 0 then "left" else "right", short(g.Instance))
						if size.X / 2 >= 40 then
							I(msg .. ", beyond its 40+ stud reach")
						else
							W(msg .. " - a car could pass beside it")
						end
					end
				end
			end
		end
		I(string.format("gates: %d posts inside something, %d sides open", postBad, openSide))

		-- features on traffic lanes ------------------------------------------------------------------------------
		local onLane = {}
		for i, f in T.features or {} do
			local kind = tostring(f.kind)
			local solid = kind == "Ramp" or kind == "Loop" or kind == "Wall" or kind == "Road" or kind == "Platform"
			local cf: CFrame = f.cf
			local pts = { cf.Position }
			if kind == "Ramp" then
				local look, right = cf.LookVector, cf.RightVector
				for _, u in { 0, 0.5, 1 } do
					for _, s in { -0.5, 0, 0.5 } do
						table.insert(pts, cf.Position + look * (f.len * u) + right * (f.w * s))
					end
				end
			end
			local worstD, whw, we = math.huge, 0, nil
			for _, p in pts do
				local dd, hh, ee = nearestLane(lanes, p)
				if ee and dd - hh < worstD - whw then
					worstD, whw, we = dd, hh, ee
				end
			end
			if we and worstD < whw + 1 then
				if solid then
					F(string.format("feature %d (%s) is collidable and stands on a traffic lane (%s)", i, kind, tostring(we.road)))
				else
					table.insert(onLane, kind)
				end
			elseif solid then
				I(string.format("feature %d (%s) %.0f studs clear of the nearest traffic lane", i, kind, worstD - whw))
			end
		end
		if #onLane > 0 then
			I(#onLane .. " non-collidable features stand over traffic lanes (CanCollide false: " .. table.concat(onLane, ", ") .. ")")
		end

		-- grid ---------------------------------------------------------------------------------------------------
		local ys = {}
		for i, g in T.grid or {} do
			local res = groundAt(g.Position, 6, 12)
			if not res then
				F("grid " .. i .. " has no ground under it")
				continue
			end
			table.insert(ys, res.Position.Y)
			if math.abs(res.Position.Y - g.Position.Y) > 0.6 then
				F(string.format("grid %d stored Y %.2f, ground %.2f", i, g.Position.Y, res.Position.Y))
			end
			if res.Normal.Y < 0.96 then
				F(string.format("grid %d not flat (normal %.2f)", i, res.Normal.Y))
			end
			local b = blockedAt(g)
			if b then
				F("grid " .. i .. " blocked by " .. short(b))
			end
			-- behind the start / finish line (the last checkpoint), in its lanes
			local sf = cps[#cps]
			if sf and sf.cf then
				local lp = sf.cf:PointToObjectSpace(g.Position)
				if lp.Z < 4 or lp.Z > 110 or math.abs(lp.X) > sf.size.X / 2 then
					F(string.format("grid %d not behind the start / finish line (%.0f behind it, %.0f off its centre)", i, lp.Z, lp.X))
				end
			end
			-- a clear run: nothing solid in the first 48 studs ahead of the slot
			local prev = g.Position
			for s = 1, 6 do
				local q = g.Position + g.LookVector * (s * 8)
				local gr = groundAt(q, 6, 12)
				if gr then
					local hits = lineHits(prev, gr.Position)
					if #hits > 0 then
						W(string.format("grid %d: %s %d studs ahead", i, short(hits[1]), s * 8))
						break
					end
					prev = gr.Position
				end
			end
		end
		if #ys > 0 then
			local lo, hi = math.huge, -math.huge
			for _, y in ys do
				lo, hi = math.min(lo, y), math.max(hi, y)
			end
			if hi - lo > 1.5 then
				F(string.format("grid not level: Y %.2f..%.2f", lo, hi))
			end
			I(string.format("grid: %d slots on %s, Y %.2f..%.2f", #ys, short((groundAt((T.grid[1] :: CFrame).Position, 6, 12) :: any).Instance), lo, hi))
		end

		-- respawns -------------------------------------------------------------------------------------------------
		local rsOk = 0
		for i, cp in cps do
			local rs: CFrame? = cp.respawn
			if not rs then
				W("cp " .. i .. " has no respawn (TrackKit's default: 14 past the gate)")
				continue
			end
			local res = groundAt(rs.Position, 6, 12)
			if not res then
				F("respawn " .. i .. " has no ground under it")
				continue
			end
			local bad = false
			if math.abs(res.Position.Y - rs.Position.Y) > 1.0 then
				F(string.format("respawn %d stored Y %.2f, ground %.2f (%s)", i, rs.Position.Y, res.Position.Y, short(res.Instance)))
				bad = true
			end
			if res.Normal.Y < 0.9 then
				W(string.format("respawn %d on a slope (normal %.2f, %s)", i, res.Normal.Y, short(res.Instance)))
				bad = true
			end
			local b = blockedAt(rs)
			if b then
				F("respawn " .. i .. " blocked by " .. short(b))
				bad = true
			end
			if not bad then
				rsOk += 1
			end
		end
		I(string.format("respawns: %d/%d on clear flat ground", rsOk, #cps))

		-- features ----------------------------------------------------------------------------------------------------
		for i, f in T.features or {} do
			local kind = tostring(f.kind)
			local cf: CFrame = f.cf
			if kind == "Hoop" then
				local r = math.max(f.r or 14, 10)
				local g = groundAt(cf.Position, 2, 80)
				local how = nil
				if g then
					local carY = g.Position.Y + RIDE
					if math.abs(carY - cf.Position.Y) <= r + HOOP_MARGIN - 1 then
						how = string.format("from the ground (car centre %.1f below the ring centre, r %d)", cf.Position.Y - carY, r)
					end
				end
				if not how then
					local params = OverlapParams.new()
					params.FilterType = Enum.RaycastFilterType.Exclude
					params.FilterDescendantsInstances = skipList()
					for _, p in workspace:GetPartBoundsInRadius(cf.Position, r + 3, params) do
						if CS:HasTag(p, "Stick") then
							how = "on a wall ride (" .. short(p) .. " within the ring)"
							break
						end
					end
				end
				if not how then
					for _, o in T.features do
						if o.kind == "Float" and (o.cf.Position - cf.Position).Magnitude < 60 then
							how = "in the air over a jump (float zone)"
							break
						end
					end
				end
				if how then
					I(string.format("hoop %d reachable %s", i, how))
				else
					W(string.format("hoop %d at %s: no road, wall ride or jump within reach", i, fmtV(cf.Position)))
				end
			elseif kind == "Float" then
				local lift = f.lift or 0
				local net = FLOAT_GRAVITY * 90 - lift
				local g = groundAt(cf.Position, 2, 120)
				local bottom = cf.Position.Y - f.size.Y / 2
				local above = if g then bottom - g.Position.Y else math.huge
				if net <= 0 then
					F(string.format("float %d: lift %.0f >= the gravity left (%.0f): a car could hang in it", i, lift, FLOAT_GRAVITY * 90))
				else
					I(string.format("float %d: net gravity %.0f studs/s^2 down (a car always sinks out), bottom %.1f over the ground", i, net, above))
				end
			elseif kind == "Boost" then
				local g = groundAt(cf.Position, 3, 6)
				if not g or math.abs(g.Position.Y - cf.Position.Y) > 0.8 then
					W(string.format("boost %d not on the surface (%s)", i, if g then string.format("ground %.2f vs %.2f", g.Position.Y, cf.Position.Y) else "no ground"))
				end
			elseif kind == "Ramp" then
				local g = groundAt(cf.Position, 3, 6)
				if not g or math.abs(g.Position.Y - cf.Position.Y) > 0.8 then
					W(string.format("ramp %d low edge not on the ground", i))
				end
			end
		end

		summary[id] = { fail = #rec.fail, warn = #rec.warn, lap = r1(length), laps = laps, cps = #cps, features = #(T.features or {}) }
	end

	local lines = {}
	for _, rec in report do
		local s = summary[rec.id]
		if s then
			table.insert(lines, string.format("%s: %d FAIL, %d WARN, lap %.0f x %d, %d cps, %d features", rec.id, s.fail, s.warn, s.lap, s.laps, s.cps, s.features))
		else
			table.insert(lines, rec.id .. ": " .. table.concat(rec.fail, "; "))
		end
	end
	local out = { summary = summary, report = report, seconds = os.clock() - t0 }
	if opts.post then
		pcall(function()
			HS:PostAsync(opts.post, HS:JSONEncode(out), Enum.HttpContentType.ApplicationJson)
		end)
	end
	return table.concat(lines, "\n") .. string.format("\n(%.1f s)", os.clock() - t0)
end
