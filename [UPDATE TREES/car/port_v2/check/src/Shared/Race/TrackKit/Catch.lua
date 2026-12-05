--!strict
-- TrackKit/Catch (sky agent, races local copy 2026-11-06): the catch pads under a sky track, worked out
-- from the falls they must catch (pure maths, no instances).
--
-- Every way a car can leave the track is sampled: off either road edge at FeatureConfig.Catch.Speeds along
-- the road and up to Angles degrees outward (plus a FLY press on the edge at the slower speeds; an edge
-- with a barrier only by a hop over it), off the sides of a loop, off a wall ride's face and over its top,
-- short of a jump (from the kicker's lip at every speed), and through a wall ride's missing floor. Each
-- fall is flown with the car's own gravity (FeatureConfig.Gravity, 90) down to the pad level of the cell
-- under it: Drop below the lowest road within Reach, in Cell-stud squares, so a pad is always well below
-- any road near it. The cells where falls land become pads, merged into as few rectangles as possible
-- (one level per rectangle, so neighbouring pads never overlap in one plane).

local FeatureConfig = require(script.Parent.Parent:WaitForChild("FeatureConfig"))

local Catch = {}

local Y = Vector3.yAxis
local DEG = math.pi / 180

local function key(ix: number, iz: number): number
	return (ix + 4096) * 8192 + (iz + 4096)
end

-- the level field: pad top per cell (lazily, cached), or -inf where no road is within reach
local function levelField(sp: any)
	local C = FeatureConfig.Catch
	local cell, reach = C.Cell, C.Reach
	local B = reach
	local buckets: { [number]: { Vector3 } } = {}
	local lastS = -math.huge
	for _, a in sp.stations do
		if a.q ~= "air" and (a.s - lastS >= 15) then
			lastS = a.s
			local k = key(math.floor(a.p.X / B), math.floor(a.p.Z / B))
			local b = buckets[k]
			if not b then
				b = {}
				buckets[k] = b
			end
			table.insert(b, a.p)
		end
	end
	local cache: { [number]: number } = {}
	local r2 = reach * reach
	local function levelAt(ix: number, iz: number): number
		local kk = key(ix, iz)
		local v = cache[kk]
		if v then
			return v
		end
		local cx, cz = (ix + 0.5) * cell, (iz + 0.5) * cell
		local bx, bz = math.floor(cx / B), math.floor(cz / B)
		local m = math.huge
		for dx = -1, 1 do
			for dz = -1, 1 do
				local b = buckets[key(bx + dx, bz + dz)]
				if b then
					for _, p in b do
						local ddx, ddz = p.X - cx, p.Z - cz
						if ddx * ddx + ddz * ddz <= r2 and p.Y < m then
							m = p.Y
						end
					end
				end
			end
		end
		v = if m == math.huge then -math.huge else math.floor((m - C.Drop) / C.Level) * C.Level
		cache[kk] = v
		return v
	end
	return levelAt
end

-- Every sampled way off the track: { { pos, vel } }. opts (verify): speeds, angles, step (studs)
function Catch.departures(sp: any, opts: any?): { any }
	local C = FeatureConfig.Catch
	local o = opts or {}
	local speeds = o.speeds or C.Speeds
	local angles = o.angles or C.Angles
	local step = o.step or 14
	local out = {}
	local function add(p: Vector3, v: Vector3)
		table.insert(out, { p, v })
	end
	local st = sp.stations
	local carry = 0 -- studs since the last sampled point
	for i = 1, #st - 1 do
		local a0, b0 = st[i], st[i + 1]
		local q = b0.q
		if q ~= "road" and q ~= "loop" then
			carry = step
			continue
		end
		local span = (b0.p - a0.p).Magnitude
		local x = math.max(step - carry, 0)
		while x <= span do
			local k = if span > 1e-6 then x / span else 0
			local a = if k < 0.5 then a0 else b0 -- the frame of the nearer station
			local p = a0.p:Lerp(b0.p, k)
			local w = a0.w + (b0.w - a0.w) * k
			for _, side in { -1, 1 } do
				local P = p + a.r * (side * (w / 2 + 0.8)) + a.u * 1.2
				if q == "loop" then
					for _, v in { 15, 45, 80, 120 } do
						add(P, a.t * v + a.r * (side * 12))
					end
				else
					local barrier = if side < 0 then b0.bl else b0.br
					local out2 = a.f:Cross(Y).Unit * side
					for _, v in speeds do
						for _, ang in angles do
							local dir = a.f * math.cos(ang * DEG) + out2 * math.sin(ang * DEG)
							local vel = dir * v + Y * (v * a.t.Y)
							if not barrier then
								add(P, vel)
							end
							if v <= C.PopMaxSpeed then
								add(P + Y * (if barrier then 3.5 else 0), vel + Y * C.PopSpeed)
							end
						end
					end
				end
			end
			x += step
		end
		carry = span - (x - step)
	end
	-- short of a jump: off the kicker's lip at every speed that does not clear the landing (or off the edge
	-- with no kicker); a jump that clears lands on the road
	local g0 = FeatureConfig.Gravity
	for _, g in sp.gaps do
		local hk = if g.kick then g.kick[2] else 0
		local th = if g.kick then math.atan2(g.kick[2], g.kick[1]) else 0
		local lip = g.p0 + Y * (hk + 1.2)
		local rh = g.f:Cross(Y).Unit
		local landTop = -g.drop + (if g.land then g.land[2] else 0) -- the landing's edge, from the road before
		for _, v in { 20, 45, 70, 95, 120, 150, 180, 210, 245 } do
			local vx = v * math.cos(th)
			local yAtEdge = hk + g.G * math.tan(th) - 0.5 * g0 * (g.G / vx) ^ 2
			if yAtEdge > landTop + 1 then
				continue
			end
			for _, lat in { -0.2, 0, 0.2 } do
				local vel = (g.f * math.cos(th) + Y * math.sin(th)) * v + rh * (lat * v)
				for _, x in { -0.4, 0, 0.4 } do
					add(lip + rh * (x * g.w), vel)
				end
			end
		end
	end
	-- wall rides: off the face back toward the road, over the top, and through a missing floor
	for _, wl in sp.walls do
		local rh = wl.f:Cross(Y).Unit * wl.side
		local W = { R = wl.R or 22, H = wl.H or 34 }
		for x = 0, wl.len, 20 do
			local base = wl.p0 + wl.f * x
			for _, h in { 8, 20, 32 } do
				local P = base + rh * (wl.o0 + W.R - 2) + Y * h
				for _, v in { 60, 120, 180 } do
					add(P, wl.f * v - rh * 10)
				end
			end
			local top = base + rh * (wl.o0 + W.R + 3) + Y * (W.H + 3)
			for _, v in { 60, 120, 180 } do
				add(top, wl.f * v + rh * 15 + Y * 8)
			end
			if wl.gap and x >= wl.gap[1] - 10 and x <= wl.gap[2] then
				for _, v in { 30, 70, 120, 180 } do
					for _, lat in { -0.4, 0, 0.4 } do
						add(base + rh * (lat * wl.o0 * 2) + Y * 1.2, wl.f * v)
					end
				end
			end
		end
	end
	return out
end

-- Fly one fall down to the field; returns the cell and level it lands in (or nil: below every pad).
local function fly(p: Vector3, v: Vector3, levelAt: (number, number) -> number, floor: number, cell: number, g: number): (number?, number?, number?, Vector3?)
	local pos, vel = p, v
	local dt = 0.05
	for _ = 1, 160 do
		local prev = pos
		vel -= Y * (g * dt)
		pos += vel * dt
		local ix, iz = math.floor(pos.X / cell), math.floor(pos.Z / cell)
		local lev = levelAt(ix, iz)
		if pos.Y <= lev then
			-- back to where it crossed that height (the step can overshoot ~12 studs at speed)
			local k = math.clamp((prev.Y - lev) / math.max(prev.Y - pos.Y, 1e-6), 0, 1)
			local hit = prev:Lerp(pos, k)
			local hx, hz = math.floor(hit.X / cell), math.floor(hit.Z / cell)
			local hl = levelAt(hx, hz)
			if hit.Y <= hl + 0.5 then
				return hx, hz, hl, hit
			end
			return ix, iz, lev, pos
		end
		if pos.Y < floor then
			return nil
		end
	end
	return nil
end

-- The pads: { { x0, z0, x1, z1, top } } (world studs; the pad's top face at `top`).
function Catch.compute(sp: any): { any }
	local C = FeatureConfig.Catch
	local g = FeatureConfig.Gravity
	local cell = C.Cell
	local levelAt = levelField(sp)
	local minY = math.huge
	for _, a in sp.stations do
		minY = math.min(minY, a.p.Y)
	end
	local floor = minY - C.Drop - 400
	local marked: { [number]: number } = {}
	local function mark(ix: number, iz: number)
		local lev = levelAt(ix, iz)
		if lev > -math.huge then
			marked[key(ix, iz)] = lev
		end
	end
	for _, d in Catch.departures(sp) do
		local ix, iz, _, hit = fly(d[1], d[2], levelAt, floor, cell, g)
		if ix and iz and hit then
			mark(ix, iz)
			-- the car's own size: a landing near a cell's edge also needs the neighbour
			local fx, fz = hit.X / cell - ix, hit.Z / cell - iz
			local e = 9 / cell
			local dxs = { 0 }
			local dzs = { 0 }
			if fx < e then
				table.insert(dxs, -1)
			elseif fx > 1 - e then
				table.insert(dxs, 1)
			end
			if fz < e then
				table.insert(dzs, -1)
			elseif fz > 1 - e then
				table.insert(dzs, 1)
			end
			for _, dx in dxs do
				for _, dz in dzs do
					if dx ~= 0 or dz ~= 0 then
						mark(ix + dx, iz + dz)
					end
				end
			end
		end
	end
	-- merge into rectangles, one level each: greedy runs, tried row-first and column-first; the smaller set wins
	local cells = {}
	for k, lev in marked do
		table.insert(cells, { k // 8192 - 4096, k % 8192 - 4096, lev })
	end
	local function merge(colFirst: boolean): { any }
		-- (a, b) = the run axis and the grow axis
		local function at(a: number, b: number): (number, number)
			if colFirst then
				return b, a
			end
			return a, b
		end
		local list = table.clone(cells)
		table.sort(list, function(p, q)
			local pa, pb = at(p[1], p[2])
			local qa, qb = at(q[1], q[2])
			if pb ~= qb then
				return pb < qb
			end
			return pa < qa
		end)
		local used: { [number]: boolean } = {}
		local function free(a: number, b: number, lev: number): boolean
			local x, z = at(a, b)
			local k = key(x, z)
			return marked[k] == lev and not used[k]
		end
		local rects = {}
		for _, c in list do
			local a0, b0 = at(c[1], c[2])
			local lev = c[3]
			if not free(a0, b0, lev) then
				continue
			end
			local a1 = a0
			while free(a1 + 1, b0, lev) do
				a1 += 1
			end
			local b1 = b0
			while true do
				local ok = true
				for a = a0, a1 do
					if not free(a, b1 + 1, lev) then
						ok = false
						break
					end
				end
				if not ok then
					break
				end
				b1 += 1
			end
			for a = a0, a1 do
				for b = b0, b1 do
					local x, z = at(a, b)
					used[key(x, z)] = true
				end
			end
			local x0, z0 = at(a0, b0)
			local x1, z1 = at(a1, b1)
			table.insert(rects, { x0 * cell, z0 * cell, (x1 + 1) * cell, (z1 + 1) * cell, lev })
		end
		return rects
	end
	local rows, cols = merge(false), merge(true)
	return if #cols < #rows then cols else rows
end

-- Check pads against (finer) falls: returns misses, total, { missed departures }.
function Catch.verify(sp: any, pads: { any }, opts: any?): (number, number, { any })
	local C = FeatureConfig.Catch
	local cell = C.Cell
	local tops: { [number]: number } = {}
	local minTop = math.huge
	for _, pd in pads do
		minTop = math.min(minTop, pd[5])
		for x = math.floor(pd[1] / cell + 0.5), math.floor(pd[3] / cell + 0.5) - 1 do
			for z = math.floor(pd[2] / cell + 0.5), math.floor(pd[4] / cell + 0.5) - 1 do
				tops[key(x, z)] = math.max(tops[key(x, z)] or -math.huge, pd[5])
			end
		end
	end
	local function levelAt(ix: number, iz: number): number
		return tops[key(ix, iz)] or -math.huge
	end
	local misses, total, list = 0, 0, {}
	for _, d in Catch.departures(sp, opts) do
		total += 1
		local ix = fly(d[1], d[2], levelAt, minTop - 300, cell, FeatureConfig.Gravity)
		if not ix then
			misses += 1
			if #list < 40 then
				table.insert(list, d)
			end
		end
	end
	return misses, total, list
end

return Catch
