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

return function(opts: any?)
	opts = opts or {}
	local src = HS:GetAsync(BASE .. "tools/city_probe_in.json", true)
	local input = HS:JSONDecode(src)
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
		local I = loadstring(HS:GetAsync(BASE .. "tools/tracks2_index.lua", true))()
		idx = I.build()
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
	local out = {}
	for _, pt in input.points do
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
			local r0 = down(c, 3, 6)
			local onRoad = isRoad(r0)
			local f0 = fam(r0)
			local ext = {}
			for _, sx in { -1, 1 } do
				local reach = 0
				for d = 0.5, 90, 0.5 do
					local r = down(c + right * (sx * d), 3, 6)
					local same = if onRoad then isRoad(r) else (r ~= nil and fam(r) == f0)
					if not same or math.abs((r :: RaycastResult).Position.Y - gy) > 1.2 then
						break
					end
					reach = d
				end
				table.insert(ext, reach)
			end
			roadInfo = { L = ext[1], R = ext[2], road = onRoad, fam = f0, y = gy }
			entry.road = roadInfo
			local upHit = workspace:Raycast(c + Vector3.new(0, 1, 0), Vector3.new(0, 90, 0), gp)
			entry.over = if upHit then r2(upHit.Position.Y - gy) else 999
		end
		-- the drawn arch, fitted round the surface's centre
		if pt.arch and roadInfo and idx then
			local A = pt.arch
			local sf = A.kind == "sf"
			local pw = if sf then 3.4 else 1.8 -- pylon width + a little
			local hBeam = A.h or (if sf then 34 else 24)
			local top = hBeam + (if sf then 5 else 2)
			local o = (roadInfo.R - roadInfo.L) / 2
			local hw = (roadInfo.L + roadInfo.R) / 2
			if A.cap then
				hw = math.min(hw, A.cap)
			end
			local c = Vector3.new(pt.x, gy, pt.z)
			local function pylonClear(lat: number): (boolean, { BasePart })
				local base = c + right * lat
				local cf = CFrame.lookAt(base + Vector3.new(0, 1 + (top - 1) / 2, 0), base + Vector3.new(0, 1 + (top - 1) / 2, 0) + look)
				local hh = solidHits(cf, Vector3.new(pw, top - 1, pw), gy + 0.9)
				return #hh == 0, hh
			end
			local res: any = {}
			for _, sx in { -1, 1 } do
				local found, why = nil, nil
				local start = hw + (A.out or 2)
				local lat = start
				while lat <= hw + 9 do
					local ok, hh = pylonClear(o + sx * lat)
					if ok then
						found = lat
						break
					end
					why = why or hh
					lat += 0.5
				end
				if not found then
					lat = start - 0.5
					while lat >= hw - 3 do
						local ok, hh = pylonClear(o + sx * lat)
						if ok then
							found = lat
							break
						end
						why = why or hh
						lat -= 0.5
					end
				end
				if sx < 0 then
					res.pl = o - (found or start)
					res.okL = found ~= nil
					res.whyL = if found then nil else names(why or {})
				else
					res.pr = o + (found or start)
					res.okR = found ~= nil
					res.whyR = if found then nil else names(why or {})
				end
			end
			-- the beam: lowered until clear (never under 12)
			local w = res.pr - res.pl
			local mid = c + right * ((res.pl + res.pr) / 2)
			local h = hBeam
			local beamHit = nil
			while h >= 12 do
				local cf = CFrame.lookAt(mid + Vector3.new(0, h, 0), mid + Vector3.new(0, h, 0) + look)
				local bh = solidHits(cf, Vector3.new(w + pw, if sf then 4.6 else 2.4, if sf then 3.4 else 1.8), nil)
				if #bh == 0 then
					beamHit = nil
					break
				end
				beamHit = beamHit or names(bh)
				h -= 1
			end
			res.h = math.max(h, 12)
			res.beam = beamHit
			res.over = entry.over
			entry.arch = res
		end
		-- rings
		if pt.ring and ground and idx then
			local floorY = gy
			local cx, cy, r = 0, 0, pt.r or 14
			local ok = true
			if pt.ring == "road" then
				local c = Vector3.new(pt.x, gy, pt.z)
				local r0 = down(c, 3, 6)
				local onRoad = isRoad(r0)
				local f0 = fam(r0)
				local ext = {}
				for _, sx in { -1, 1 } do
					local reach = 0
					for d = 0.5, 90, 0.5 do
						local rr = down(c + right * (sx * d), 3, 6)
						local same = if onRoad then isRoad(rr) else (rr ~= nil and fam(rr) == f0)
						if not same or math.abs((rr :: RaycastResult).Position.Y - gy) > 1.2 then
							break
						end
						reach = d
					end
					table.insert(ext, reach)
				end
				local hw = (ext[1] + ext[2]) / 2
				if pt.hwCap then
					hw = math.min(hw, pt.hwCap)
				end
				if pt.hwMin then
					hw = math.max(hw, pt.hwMin)
				end
				local R, c0 = roadRing(hw)
				cx, cy, r = (ext[2] - ext[1]) / 2, c0, R
				entry.roadRing = { L = ext[1], R = ext[2], road = onRoad, fam = f0, hw = hw }
			elseif pt.ring == "air" then
				cx, cy = 0, (pt.cy or 14)
				r = pt.r or 14
			elseif pt.ring == "wall" then
				-- the quarter pipe on side pt.side: surface heights every stud from 30 back to 30 out (downward rays),
				-- the curved points (rising 0.4 .. 0.9 x the rise) fitted to a circle (Kasa least squares)
				local side = pt.side or 1
				local sv = right * side
				local base = Vector3.new(pt.x, gy, pt.z)
				local floorH = math.huge
				local prof = {}
				for s = -30, 30 do
					local rr = workspace:Raycast(base + sv * s + Vector3.new(0, 80, 0), Vector3.new(0, -120, 0), gp)
					if rr then
						table.insert(prof, { s = s, h = rr.Position.Y })
						floorH = math.min(floorH, rr.Position.Y)
					end
				end
				local maxH = -math.huge
				for _, q in prof do
					maxH = math.max(maxH, q.h)
				end
				local rise = maxH - floorH
				local P = {}
				for _, q in prof do
					local dh = q.h - floorH
					if dh > 0.3 and dh < 0.85 * rise then
						table.insert(P, { q.s, dh })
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
						-- the ring: 0.42 R from the arc centre along the bisector into the pipe, as big as fits
						local d = 0.42 * AR
						local px, py = acx + side * 0 + d * 0.7071, acy - d * 0.7071
						local rr = math.min(14, AR - d - TUBE - 0.4)
						entry.wall = { acx = r2(acx), acy = r2(acy), R = r2(AR), n = #P, floor = r2(floorH), rise = r2(rise) }
						-- the arc centre's lateral is along +sv; the ring centre too (px is along sv)
						cx, cy, r = px * side, py, rr
						floorY = floorH
					else
						ok = false
					end
				else
					ok = false
					entry.wall = { n = #P }
				end
			end
			-- the ring's segments above the floor, against the map
			local hitsR = {}
			if ok and r > 0 then
				local centre = Vector3.new(pt.x, floorY + cy, pt.z) + right * cx
				local rcf = CFrame.lookAt(centre, centre + look)
				local rc = r + TUBE / 2
				local n = math.max(12, math.ceil(2 * math.pi * rc / SEG))
				n += n % 2
				local segLen = 2 * rc * math.tan(math.pi / n) + 0.04
				local cutY = floorY - centre.Y
				local seen = {}
				for k = 0, n - 1 do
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
