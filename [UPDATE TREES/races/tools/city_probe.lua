-- city agent (+ tracks2 2026-11-06): surface probe for the ground race routes (races.rbxl, EDIT mode, touches nothing).
-- Reads tools/city_probe_in.json (written by tools/city_design.py: { points = { { id, x, z, yhint, ... } } }), casts
-- straight down at each point from yhint + Up and returns the first collidable surfaces under it (top, normal, part).
-- Thin parts (poles, posts, lamp heads: two sides under 4 studs, VehicleService's rule) and terrain water are reported
-- but skipped as ground. Run:
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/races/tools/city_probe.lua", true))()(
--       { post = "http://127.0.0.1:58773/probe_out.json" })
-- opts.post: POST the JSON result there (the city agent's local receiver) instead of returning it.
--
-- tracks2 additions (a point asks for them; every overlap test uses tools/tracks2_index.lua, a box index of EVERY map
-- part, CanQuery false ones too: lamp arms / heads, signal heads, sign blades, foliage):
--   pt.yaw            corridor (as before) + road = { L, R, road, fam, y }: from the point, walking both ways across the
--                     heading while the surface stays the same (road asphalt / dirt road, else the same part family) and
--                     level (1.2): L / R = reach (studs), road = it is a road; + over = clearance overhead (studs)
--   pt.arch = { kind = "gate"|"sf", cap }   the drawn arch fitted round the surface's centre: each pylon from the
--                     surface edge + Out (2) outward to + 9, then inward to the edge - 3, first spot clear; the beam
--                     lowered from 24 (sf 34) until clear. Returns arch = { pl, pr, h, okL, okR, beam = hit names }
--                     (pl / pr laterals from the point, + = right)
--   pt.ring = "road" | "air" | "wall" (with pt.yaw): road = the ring spanning the road at the point (FeatureConfig-like
--                     maths below, given the road walk); air = { r, cy } given; wall = the quarter pipe on side pt.side
--                     fitted from rays (arc centre, radius) and the ring placed inside it. Returns ring = { cx (lateral),
--                     cy (height over the ground), r, floor, hits = names }
--   pt.pad = { w, len } heights / surfaces under a boost pad (3 x 3) and the centre normal: pad = { ys, road, n }
--   pt.float = { sx, sy, sz, y }: the corner posts from the ground to the top: float = { hits }
--   pt.grid = true    a grid slot: grid = { fam, road, hits = collidable parts in the car's box }
local HS = game:GetService("HttpService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/races/"

local UP, DOWN = 14, 60
local TUBE = 1.6 -- FeatureConfig.Hoop.Tube
local SEG = 7 -- FeatureConfig.Hoop.SegmentLen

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

local function r2(v: number): number
	return math.floor(v * 100 + 0.5) / 100
end

-- the road ring for a road this wide (half width hw): it meets the surface Margin past the road's edge and stands
-- TopK x that tall (clamped), so most of a circle shows; R and the centre height c over the road
local RING = { Margin = 2, TopK = 1.25, TopMin = 22, TopMax = 48 }
local function roadRing(hw: number): (number, number)
	local w = hw + RING.Margin
	local T = math.clamp(RING.TopK * w, RING.TopMin, RING.TopMax)
	local R = (w * w + T * T) / (2 * T)
	return R, T - R
end

-- opts.from / opts.to: probe only points from..to (1-based, inclusive) of the input; opts.budget: ms of work between
-- yields (default 6: the probe gives the frame back often, so a play test in the same Studio never freezes);
-- the map index is kept in _G.tracks2ProbeIndex between calls (opts.fresh = true rebuilds it)
return function(opts: any?)
	opts = opts or {}
	local budget = (opts.budget or 6) / 1000
	local tStart = os.clock()
	local t0 = os.clock()
	local function breathe()
		if os.clock() - t0 > budget then
			task.wait()
			t0 = os.clock()
		end
	end
	local src = HS:GetAsync(BASE .. "tools/city_probe_in.json", true)
	local input = HS:JSONDecode(src)
	local first = opts.from or 1
	local last = math.min(opts.to or #input.points, #input.points)
	local points = {}
	for i = first, last do
		table.insert(points, input.points[i])
	end
	input.points = points
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	params.IgnoreWater = false
	local skipRoots = {}
	for _, c in workspace:GetChildren() do
		if c.Name == "Races" or string.sub(c.Name, 1, 12) == "RacePreview_" then
			table.insert(skipRoots, c) -- built race tracks and every agent's previews are not the city
		end
	end
	local needIndex = false
	for _, pt in input.points do
		if pt.arch or pt.ring or pt.float or pt.grid then
			needIndex = true
			break
		end
	end
	local idx = nil
	if needIndex then
		idx = (_G :: any).tracks2ProbeIndex
		if not idx or opts.fresh then
			local I = loadstring(HS:GetAsync(BASE .. "tools/tracks2_index.lua", true))()
			idx = I.build(nil, breathe)
			;(_G :: any).tracks2ProbeIndex = idx
		end
	end
	local gp = RaycastParams.new()
	gp.FilterType = Enum.RaycastFilterType.Exclude
	gp.RespectCanCollide = true
	gp.FilterDescendantsInstances = skipRoots
	local map = workspace:FindFirstChild("Map")
	local roads = map and map:FindFirstChild("Roads")
	local function down(p: Vector3, up: number, len: number): RaycastResult?
		return workspace:Raycast(p + Vector3.new(0, up, 0), Vector3.new(0, -(up + len), 0), gp)
	end
	local function isRoad(r: RaycastResult?): boolean
		if not r or r.Instance:IsA("Terrain") then
			return false
		end
		local p = r.Instance :: BasePart
		if p.MaterialVariant == "DP Road Wet" then
			return true
		end
		return roads ~= nil and p:IsDescendantOf(roads) and (p.Material == Enum.Material.Ground or p.Material == Enum.Material.Asphalt)
	end
	local function fam(r: RaycastResult?): string
		if not r then
			return "none"
		end
		if r.Instance:IsA("Terrain") then
			return "T:" .. r.Material.Name
		end
		local p = r.Instance :: BasePart
		return p.Material.Name .. "/" .. p.MaterialVariant
	end
	local function names(list: { BasePart }): { string }
		local out = {}
		for i, p in list do
			if i > 6 then
				break
			end
			table.insert(out, p.Name .. "@" .. (if p.Parent then p.Parent.Name else "?"))
		end
		return out
	end
	local function solidHits(cf: CFrame, size: Vector3, minTop: number?): { BasePart }
		if not idx then
			return {}
		end
		local out = {}
		for _, p in idx:hits(cf, size, { minTop = minTop, skipTransparent = true }) do
			-- particle holders and invisible helpers are no clipping
			if p.Name ~= "Motes" and p.Name ~= "Mist" and p.Name ~= "Spray" then
				table.insert(out, p)
			end
		end
		return out
	end
	-- the first collidable surface under (x, z) that is not a thin part or water (the probe's ground rule)
	local function groundAt(x: number, z: number, yh: number, up: number?, len: number?): RaycastResult?
		local filter = table.clone(skipRoots)
		params.FilterDescendantsInstances = filter
		local u = up or UP
		local origin = Vector3.new(x, yh + u, z)
		for _ = 1, 6 do
			local res = workspace:Raycast(origin, Vector3.new(0, -(u + (len or DOWN)), 0), params)
			if not res then
				return nil
			end
			local inst = res.Instance
			local isThin = inst:IsA("BasePart") and not inst:IsA("Terrain") and thin(inst)
			if not isThin and res.Material ~= Enum.Material.Water then
				return res
			end
			table.insert(filter, inst)
			params.FilterDescendantsInstances = filter
			origin = Vector3.new(x, res.Position.Y - 0.05, z)
		end
		return nil
	end
	-- the surface across the heading from c: while it stays the same (road asphalt / dirt road, else the same part
	-- family) and smooth (no step over 0.35 between samples 0.5 apart: a kerb or a barrier stops it, a banked corner
	-- does not; within 8 of c's height): L / R = reach either side (studs)
	local function roadWalk(c: Vector3, right: Vector3): any
		local r0 = down(c, 3, 6)
		local onRoad = isRoad(r0)
		local f0 = fam(r0)
		local ext = {}
		for _, sx in { -1, 1 } do
			local reach = 0
			local prevY = c.Y
			for d = 0.5, 90, 0.5 do
				breathe()
				local r = down(Vector3.new(c.X, prevY, c.Z) + right * (sx * d), 3, 6)
				local same = if onRoad then isRoad(r) else (r ~= nil and fam(r) == f0)
				if not same then
					break
				end
				local y = (r :: RaycastResult).Position.Y
				if math.abs(y - prevY) > 0.35 or math.abs(y - c.Y) > 8 then
					break
				end
				prevY = y
				reach = d
			end
			table.insert(ext, reach)
		end
		return { L = ext[1], R = ext[2], road = onRoad, fam = f0, y = c.Y }
	end
	local function overAt(c: Vector3): number
		local upHit = workspace:Raycast(c + Vector3.new(0, 1, 0), Vector3.new(0, 90, 0), gp)
		return if upHit then upHit.Position.Y - c.Y else 999
	end
	-- the arch over the surface at c: each pylon from the surface edge + Out (2) outward to + 9, then inward to the
	-- edge - 3, the first spot clear (each pylon stands on the ground under it: a banked road, a kerb, a lower verge;
	-- yl / yr = its foot's height off c); the beam no higher than the clearance overhead - 3 and lowered until clear
	-- (never under 12). sf arches (Pieces.arch) are 34 tall, fixed.
	local function fitArch(A: any, c: Vector3, look: Vector3, right: Vector3, roadInfo: any, over: number): any
		local sf = A.kind == "sf"
		local pw = if sf then 3.4 else 1.8 -- pylon width + a little
		local hBeam = A.h or (if sf then 34 else 24)
		if not sf and over < 999 then
			hBeam = math.min(hBeam, over - 3)
		end
		local top = hBeam + (if sf then 5 else 2)
		local o = (roadInfo.R - roadInfo.L) / 2
		local hw = (roadInfo.L + roadInfo.R) / 2
		if A.cap then
			hw = math.min(hw, A.cap)
		end
		if not roadInfo.road then
			-- not a road (a lawn, a plaza, the sand, a stunt pad): centred on the gate's point, the spec's width
			o = 0
			hw = A.cap or hw
		end
		local function pylon(lat: number): (boolean, { BasePart }, number?)
			breathe()
			local base = c + right * lat
			local g = workspace:Raycast(base + Vector3.new(0, top, 0), Vector3.new(0, -(top + 14), 0), gp)
			if not g then
				return false, {}, nil
			end
			local foot = g.Position.Y - c.Y
			if foot > 6 or foot < -10 then
				return false, {}, foot
			end
			local y0 = g.Position.Y + 0.3
			local y1 = c.Y + top
			if y1 - y0 < 4 then
				return false, {}, foot
			end
			local mid = Vector3.new(base.X, (y0 + y1) / 2, base.Z)
			local cf = CFrame.lookAt(mid, mid + look)
			local hh = solidHits(cf, Vector3.new(pw, y1 - y0, pw), y0)
			return #hh == 0, hh, foot
		end
		local res: any = {}
		for _, sx in { -1, 1 } do
			local found, why, footAt = nil, nil, nil
			local start = hw + (A.out or 2)
			local lat = start
			while lat <= hw + 9 do
				local ok, hh, ft = pylon(o + sx * lat)
				if ok then
					found, footAt = lat, ft
					break
				end
				why = why or (if #hh > 0 then hh else nil)
				lat += 0.5
			end
			if not found then
				lat = start - 0.5
				while lat >= hw - 3 do
					local ok, hh, ft = pylon(o + sx * lat)
					if ok then
						found, footAt = lat, ft
						break
					end
					why = why or (if #hh > 0 then hh else nil)
					lat -= 0.5
				end
			end
			if sx < 0 then
				res.pl = o - (found or start)
				res.okL = found ~= nil
				res.whyL = if found then nil else names(why or {})
				res.yl = if footAt then r2(footAt) else nil
			else
				res.pr = o + (found or start)
				res.okR = found ~= nil
				res.whyR = if found then nil else names(why or {})
				res.yr = if footAt then r2(footAt) else nil
			end
		end
		local w = res.pr - res.pl
		local mid = c + right * ((res.pl + res.pr) / 2)
		local h = hBeam
		local beamHit = nil
		while h >= 12 do
			breathe()
			local cf = CFrame.lookAt(mid + Vector3.new(0, h, 0), mid + Vector3.new(0, h, 0) + look)
			local bh = solidHits(cf, Vector3.new(w + pw, if sf then 4.6 else 2.4, if sf then 3.4 else 1.8), nil)
			if #bh == 0 then
				beamHit = nil
				break
			end
			beamHit = beamHit or names(bh)
			if sf then
				break
			end
			h -= 1
		end
		res.h = math.max(h, 12)
		res.beam = beamHit
		res.over = over
		return res
	end
	local out = {}
	for _, pt in input.points do
		breathe()
		local yh = pt.yhint or 0
		local filter = table.clone(skipRoots)
		params.FilterDescendantsInstances = filter
		local origin = Vector3.new(pt.x, yh + (pt.up or UP), pt.z)
		local hits = {}
		local ground = nil
		for _ = 1, 6 do
			local res = workspace:Raycast(origin, Vector3.new(0, -((pt.up or UP) + (pt.down or DOWN)), 0), params)
			if not res then
				break
			end
			local inst = res.Instance
			local isThin = inst:IsA("BasePart") and not inst:IsA("Terrain") and thin(inst)
			local name = if inst:IsA("Terrain") then ("Terrain:" .. res.Material.Name) else inst:GetFullName()
			table.insert(hits, { y = r2(res.Position.Y), n = { r2(res.Normal.X), r2(res.Normal.Y), r2(res.Normal.Z) }, part = name, thin = isThin })
			if not ground and not isThin and res.Material ~= Enum.Material.Water then
				ground = #hits
			end
			if ground then
				break
			end
			table.insert(filter, inst)
			params.FilterDescendantsInstances = filter
			origin = Vector3.new(pt.x, res.Position.Y - 0.05, pt.z)
		end
		local entry: any = { hits = hits, ground = ground }
		local gy = if ground then hits[ground].y else nil
		local look, right = Vector3.new(0, 0, -1), Vector3.new(1, 0, 0)
		if pt.yaw then
			local yaw = math.rad(pt.yaw)
			look = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
			right = look:Cross(Vector3.yAxis)
		end
		-- corridor: for gates (pt.yaw given), how far the drivable ground reaches each side of the centre (stops at
		-- anything solid 2.6 over the ground, a bank or drop over 2.6, steep ground, water or no ground), 70 max
		if pt.yaw and ground and not pt.ring then
			local base = Vector3.new(pt.x, gy, pt.z)
			local cor = {}
			for _, sx in { -1, 1 } do
				local reach = 0
				for step = 2, 70, 2 do
					breathe()
					local q = base + right * (sx * step)
					local g = workspace:Raycast(q + Vector3.new(0, 6, 0), Vector3.new(0, -16, 0), gp)
					if not g or g.Material == Enum.Material.Water or math.abs(g.Position.Y - base.Y) > 2.6 or g.Normal.Y < 0.8 then
						break
					end
					local h = workspace:Raycast(base + right * (sx * (step - 2)) + Vector3.new(0, 2.6, 0), right * (sx * 2), gp)
					if h and not (h.Instance:IsA("BasePart") and not h.Instance:IsA("Terrain") and thin(h.Instance)) then
						break
					end
					reach = step
				end
				table.insert(cor, reach)
			end
			entry.corridor = cor
		end
		-- the surface across the heading (road walk) and the clearance overhead
		local roadInfo = nil
		if pt.yaw and ground then
			local c = Vector3.new(pt.x, gy, pt.z)
			roadInfo = roadWalk(c, right)
			entry.road = roadInfo
			entry.over = r2(overAt(c))
		end
		-- the drawn arch, fitted round the surface's centre; where it can't stand clear there, the gate slides along
		-- the road (pt.slide) to the nearest spot where it can
		if pt.arch and roadInfo and idx then
			local c = Vector3.new(pt.x, gy, pt.z)
			local res = fitArch(pt.arch, c, look, right, roadInfo, entry.over)
			if not (res.okL and res.okR and not res.beam) and pt.slide then
				for _, d in { 6, -6, 12, -12, 18, -18, 24, -24 } do
					local q = c + look * d
					local g = groundAt(q.X, q.Z, gy, 6, 20)
					if g then
						local c2 = Vector3.new(q.X, g.Position.Y, q.Z)
						local road2 = roadWalk(c2, right)
						local res2 = fitArch(pt.arch, c2, look, right, road2, r2(overAt(c2)))
						if res2.okL and res2.okR and not res2.beam then
							res2.slide = d
							res2.gy = r2(c2.Y)
							res2.road = road2
							res = res2
							break
						end
					end
				end
			end
			entry.arch = res
		end
		-- rings
		if pt.ring and ground and idx then
			local floorY = gy
			local cx, cy, r = 0, 0, pt.r or 14
			local ok = true
			-- the ring's segments above the floor against the map (as Pieces.hoop builds them)
			local function ringHits(lat: number, hgt: number, rad: number): { BasePart }
				local hitsR = {}
				local centre = Vector3.new(pt.x, floorY + hgt, pt.z) + right * lat
				local rcf = CFrame.lookAt(centre, centre + look)
				local rc = rad + TUBE / 2
				local n = math.max(12, math.ceil(2 * math.pi * rc / SEG))
				n += n % 2
				local segLen = 2 * rc * math.tan(math.pi / n) + 0.04
				local cutY = floorY - centre.Y
				local seen = {}
				for k = 0, n - 1 do
					breathe()
					local a = (k + 0.5) / n * 2 * math.pi
					local y0, y1 = math.sin(a - math.pi / n) * rc, math.sin(a + math.pi / n) * rc
					if math.max(y0, y1) + TUBE / 2 > cutY then
						local scf = rcf * CFrame.new(math.cos(a) * rc, math.sin(a) * rc, 0) * CFrame.Angles(0, 0, a + math.pi / 2)
						for _, p in solidHits(scf, Vector3.new(segLen, TUBE, TUBE * 1.25), floorY + 0.6) do
							if not seen[p] then
								seen[p] = true
								table.insert(hitsR, p)
							end
						end
					end
				end
				return hitsR
			end
			local hitsR = {}
			if pt.ring == "road" then
				local c = Vector3.new(pt.x, gy, pt.z)
				local rw = roadWalk(c, right)
				local onRoad, f0 = rw.road, rw.fam
				local ext = { rw.L, rw.R }
				local hw = (ext[1] + ext[2]) / 2
				if pt.hwCap then
					hw = math.min(hw, pt.hwCap)
				end
				if pt.hwMin then
					hw = math.max(hw, pt.hwMin)
				end
				-- centred on the road (on a lawn, a plaza, sand: on the given point)
				cx = if onRoad then (ext[2] - ext[1]) / 2 else 0
				if not onRoad and not pt.hwCap then
					hw = math.min(hw, 22)
				end
				-- where it meets the ground: Margin past the road's edge first, then further out, then just inside the
				-- edge (a barrier, a kerb lamp or a sign by the road): the first size that touches nothing
				local best, bestHits, bestM = nil, nil, nil
				for _, m in { 2, 4, 6, 8, 0, -2, -4, -6 } do
					local Rr, c0 = roadRing(hw + m - RING.Margin)
					local hh = ringHits(cx, c0, Rr)
					if not best or #hh < #(bestHits :: any) then
						best, bestHits, bestM = { Rr, c0 }, hh, m
					end
					if #hh == 0 then
						break
					end
				end
				r, cy = best[1], best[2]
				hitsR = bestHits :: any
				entry.roadRing = { L = ext[1], R = ext[2], road = onRoad, fam = f0, hw = hw, margin = bestM }
			elseif pt.ring == "air" then
				cx, cy = 0, (if pt.yabs then pt.yabs - floorY else (pt.cy or 14))
				r = pt.r or 14
				hitsR = ringHits(cx, cy, r)
			elseif pt.ring == "wall" then
				-- the quarter pipe on side pt.side: surface heights every stud from 30 back (the road side) to 30 out
				-- (downward rays), the floor = the lowest of the road-side samples, the rising run from the pipe's foot
				-- (stopping where the profile drops: past the wall top) fitted to a circle (Kasa least squares); the ring
				-- is concentric with the pipe, just inside it (a car anywhere in the pipe or low on the wall crosses it)
				local side = pt.side or 1
				local sv = right * side
				local base = Vector3.new(pt.x, gy, pt.z)
				local prof = {}
				for s = -30, 30 do
					breathe()
					local rr = workspace:Raycast(base + sv * s + Vector3.new(0, 80, 0), Vector3.new(0, -120, 0), gp)
					if rr then
						table.insert(prof, { s = s, h = rr.Position.Y })
					end
				end
				local floorH = math.huge
				for _, q in prof do
					if q.s <= -4 then
						floorH = math.min(floorH, q.h)
					end
				end
				if floorH == math.huge then
					for _, q in prof do
						floorH = math.min(floorH, q.h)
					end
				end
				local maxH = -math.huge
				for _, q in prof do
					maxH = math.max(maxH, q.h)
				end
				local rise = maxH - floorH
				local P = {}
				local started, lastH = false, -math.huge
				for _, q in prof do
					local dh = q.h - floorH
					if not started then
						if dh > 0.3 and q.s > -20 then
							started = true
						end
					end
					if started then
						if q.h < lastH - 0.5 or dh >= 0.85 * rise then
							break
						end
						if dh > 0.3 then
							table.insert(P, { q.s, dh })
						end
						lastH = math.max(lastH, q.h)
					end
				end
				if #P >= 5 then
					-- Kasa: minimise sum (x^2 + y^2 + D x + E y + F)^2
					local Sx, Sy, Sxx, Syy, Sxy, Sz, Sxz, Syz, n = 0, 0, 0, 0, 0, 0, 0, 0, #P
					for _, q in P do
						local x, y = q[1], q[2]
						local z = x * x + y * y
						Sx += x
						Sy += y
						Sxx += x * x
						Syy += y * y
						Sxy += x * y
						Sz += z
						Sxz += x * z
						Syz += y * z
					end
					-- normal equations [Sxx Sxy Sx; Sxy Syy Sy; Sx Sy n] [D E F] = -[Sxz Syz Sz]
					local a11, a12, a13, a22, a23, a33 = Sxx, Sxy, Sx, Syy, Sy, n
					local b1, b2, b3 = -Sxz, -Syz, -Sz
					local det = a11 * (a22 * a33 - a23 * a23) - a12 * (a12 * a33 - a23 * a13) + a13 * (a12 * a23 - a22 * a13)
					if math.abs(det) > 1e-9 then
						local D = (b1 * (a22 * a33 - a23 * a23) - a12 * (b2 * a33 - a23 * b3) + a13 * (b2 * a23 - a22 * b3)) / det
						local E = (a11 * (b2 * a33 - a23 * b3) - b1 * (a12 * a33 - a23 * a13) + a13 * (a12 * b3 - b2 * a13)) / det
						local Fv = (a11 * (a22 * b3 - b2 * a23) - a12 * (a12 * b3 - b2 * a13) + b1 * (a12 * a23 - a22 * a13)) / det
						local acx, acy = -D / 2, -E / 2
						local AR = math.sqrt(math.max(acx * acx + acy * acy - Fv, 0))
						-- fit error (max distance of a point from the circle)
						local err = 0
						for _, q in P do
							err = math.max(err, math.abs(math.sqrt((q[1] - acx) ^ 2 + (q[2] - acy) ^ 2) - AR))
						end
						entry.wall = { acx = r2(acx), acy = r2(acy), R = r2(AR), n = #P, floor = r2(floorH), rise = r2(rise), err = r2(err) }
						floorY = floorH
						-- concentric, just inside the pipe (shrunk until it touches nothing)
						local rr = math.min(pt.rmax or 26, AR - TUBE - 0.4 - err)
						cx, cy = acx * side, acy
						r = rr
						hitsR = ringHits(cx, cy, r)
						local tries = 0
						while #hitsR > 0 and tries < 8 and r > 8 do
							r -= 1
							tries += 1
							hitsR = ringHits(cx, cy, r)
						end
					else
						ok = false
					end
				else
					ok = false
					entry.wall = { n = #P, floor = r2(floorH), rise = r2(rise) }
				end
			end
			entry.ring = { ok = ok, cx = r2(cx), cy = r2(cy), r = r2(r), floor = r2(floorY), hits = names(hitsR) }
		end
		-- boost pad: the surface under it
		if pt.pad and ground then
			local w, len = pt.pad[1], pt.pad[2]
			local ys, allRoad = {}, true
			for _, sz in { -0.45, 0, 0.45 } do
				for _, sx in { -0.45, 0, 0.45 } do
					local q = Vector3.new(pt.x, gy, pt.z) + right * (sx * w) - look * (sz * len)
					local rr = down(q, 4, 12)
					table.insert(ys, if rr then r2(rr.Position.Y) else -999)
					allRoad = allRoad and isRoad(rr)
				end
			end
			local rc = down(Vector3.new(pt.x, gy, pt.z), 3, 6)
			entry.pad = { ys = ys, road = allRoad, n = if rc then { r2(rc.Normal.X), r2(rc.Normal.Y), r2(rc.Normal.Z) } else { 0, 1, 0 } }
		end
		-- float zone: its corner posts from the ground to its top
		if pt.float and ground and idx then
			local F = pt.float
			local top = F.y + F.sy
			local hitsF = {}
			for _, sx in { -1, 1 } do
				for _, sz in { -1, 1 } do
					local q = Vector3.new(pt.x, 0, pt.z) + right * (sx * F.sx / 2) - look * (sz * F.sz / 2)
					local rr = down(Vector3.new(q.X, top, q.Z), 1, 200)
					local fy = if rr then rr.Position.Y else gy
					local cf = CFrame.new(q.X, (fy + 0.8 + top) / 2, q.Z)
					for _, p in solidHits(cf, Vector3.new(0.9, math.max(top - fy - 0.8, 0.2), 0.9), fy + 0.6) do
						table.insert(hitsF, p)
					end
				end
			end
			entry.float = { hits = names(hitsF) }
		end
		-- grid slot: collidable parts in the car's box (VehicleService spawn guard, roughly)
		if pt.grid and ground and idx then
			local c = Vector3.new(pt.x, gy, pt.z)
			local r0 = down(c, 3, 6)
			local cf = CFrame.lookAt(c + Vector3.new(0, 0.8 + 2.5, 0), c + Vector3.new(0, 0.8 + 2.5, 0) + look)
			local hh = {}
			for _, p in solidHits(cf, Vector3.new(8, 5, 17), gy + 0.5) do
				if p.CanCollide then
					table.insert(hh, p)
				end
			end
			entry.gridSlot = { road = isRoad(r0), fam = fam(r0), n = if r0 then r2(r0.Normal.Y) else 0, hits = names(hh) }
		end
		out[pt.id] = entry
	end
	local body = HS:JSONEncode(out)
	if opts.post then
		local ok, res = pcall(function()
			return HS:PostAsync(opts.post, body, Enum.HttpContentType.ApplicationJson)
		end)
		return "probe: " .. #input.points .. " points, posted " .. tostring(ok) .. " " .. tostring(res)
	end
	return body
end
