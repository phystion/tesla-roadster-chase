--!strict
-- Road (content bot, CONTENT PLACE ONLY): the highway the bots drive, as a reference line to plan
-- along: the Ring's centre line (RoadNetwork chain "Ring", closed, 6 lanes, no median), resampled
-- smooth (centripetal Catmull-Rom) every STEP studs in the direction of travel.
-- Frenet frame: s = studs along the line (0 .. L, it wraps), d = studs right of it, looking the way
-- of travel. Our three lanes are at Road.LANES (RoadNetwork.laneOffset 4..6 = 5.5 / 16.5 / 27.5, the
-- outer one taken 1.5 studs in: the sound walls stand at d 32-33); the oncoming three mirror traffic's at
-- -d, with nothing between (the bots never cross D_MIN).
-- API: Road.get(forward: boolean) -> road (cached per direction)
--      road:project(pos, hint?) -> (s, d, index)      road:at(s) -> (pos, tx, tz)
--      road:world(s, d) -> Vector3                    road:ds(a, b) -> signed b - a, wrapped
--      road:curvature(s, ahead) -> the sharpest |curvature| (1/studs) from s to s + ahead
--      road:directionAt(pos, look) -> forward?        (which way along the chain `look` points)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RN = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RoadNetwork"))

local Road = {}
Road.__index = Road

Road.LANES = { 5.5, 16.5, 26 }
Road.LANE_W = 11
Road.D_MIN = 4.4 -- the car's centre never nearer the centre line (the oncoming lanes)
Road.D_MAX = 26.5 -- nor nearer the sound walls (d 32-33)
Road.HALF = 33

local STEP = 4

export type Road = {
	X: { number },
	Y: { number },
	Z: { number },
	TX: { number },
	TZ: { number },
	K: { number }, -- signed curvature (+ = bending right)
	N: number,
	L: number,
	step: number,
	forward: boolean,
}

local cache: { [boolean]: any } = {}

local function ringPoints(): { Vector3 }
	for _, c in RN.Chains do
		if c.name == "Ring" then
			local pts = {}
			for _, name in c.nodes do
				local p = RN.Nodes[name]
				if p then
					local q = p + Vector3.new(0, RN.ROAD_TOP or 0.4, 0)
					local last = pts[#pts]
					if not last or (q - last).Magnitude > 0.5 then
						table.insert(pts, q)
					end
				end
			end
			if (pts[1] - pts[#pts]).Magnitude < 0.5 then
				table.remove(pts)
			end
			return pts
		end
	end
	error("[ContentBot] no Ring chain in RoadNetwork")
end

-- Centripetal Catmull-Rom point between p1 and p2 (u 0..1).
local function catmull(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, u: number): Vector3
	local function knot(t: number, a: Vector3, b: Vector3): number
		return t + math.max((b - a).Magnitude, 1e-3) ^ 0.5
	end
	local t0 = 0
	local t1 = knot(t0, p0, p1)
	local t2 = knot(t1, p1, p2)
	local t3 = knot(t2, p2, p3)
	local t = t1 + (t2 - t1) * u
	local a1 = p0 * ((t1 - t) / (t1 - t0)) + p1 * ((t - t0) / (t1 - t0))
	local a2 = p1 * ((t2 - t) / (t2 - t1)) + p2 * ((t - t1) / (t2 - t1))
	local a3 = p2 * ((t3 - t) / (t3 - t2)) + p3 * ((t - t2) / (t3 - t2))
	local b1 = a1 * ((t2 - t) / (t2 - t0)) + a2 * ((t - t0) / (t2 - t0))
	local b2 = a2 * ((t3 - t) / (t3 - t1)) + a3 * ((t - t1) / (t3 - t1))
	return b1 * ((t2 - t) / (t2 - t1)) + b2 * ((t - t1) / (t2 - t1))
end

local function build(forward: boolean): Road
	local pts = ringPoints()
	if not forward then
		local r = {}
		for i = #pts, 1, -1 do
			table.insert(r, pts[i])
		end
		pts = r
	end
	local n = #pts
	-- dense spline (~1 stud), then even STEP spacing along it
	local dense: { Vector3 } = {}
	for i = 1, n do
		local p0, p1 = pts[(i - 2) % n + 1], pts[i]
		local p2, p3 = pts[i % n + 1], pts[(i + 1) % n + 1]
		local m = math.max(1, math.ceil((p2 - p1).Magnitude))
		for k = 0, m - 1 do
			table.insert(dense, catmull(p0, p1, p2, p3, k / m))
		end
	end
	local total = 0
	local nd = #dense
	for i = 1, nd do
		total += (dense[i % nd + 1] - dense[i]).Magnitude
	end
	local N = math.floor(total / STEP + 0.5)
	local step = total / N
	local X, Y, Z = table.create(N), table.create(N), table.create(N)
	local j, acc = 1, 0 -- dense segment j, distance along the dense line at its start
	for i = 0, N - 1 do
		local want = i * step
		local a, b = dense[j], dense[j % nd + 1]
		local len = (b - a).Magnitude
		while acc + len < want and j < nd do
			acc += len
			j += 1
			a, b = dense[j], dense[j % nd + 1]
			len = (b - a).Magnitude
		end
		local u = if len > 1e-6 then math.clamp((want - acc) / len, 0, 1) else 0
		local p = a:Lerp(b, u)
		X[i + 1], Y[i + 1], Z[i + 1] = p.X, p.Y, p.Z
	end
	local TX, TZ, K = table.create(N), table.create(N), table.create(N)
	for i = 1, N do
		local a, b = (i - 2) % N + 1, i % N + 1
		local dx, dz = X[b] - X[a], Z[b] - Z[a]
		local l = math.sqrt(dx * dx + dz * dz)
		TX[i], TZ[i] = dx / l, dz / l
	end
	local raw = table.create(N)
	for i = 1, N do
		local a, b = (i - 2) % N + 1, i % N + 1
		-- (a x b).y of the neighbours' tangents / the distance between them: + = turning right
		local cross = TZ[a] * TX[b] - TX[a] * TZ[b]
		raw[i] = -cross / (2 * step)
	end
	-- averaged over ~50 studs: the spline wobbles between the corners' nodes and kinks a little where
	-- their spacing jumps (60 -> 14 studs at the north overpass ramp), which no car feels
	local W = 6
	for i = 1, N do
		local sum = 0
		for k = -W, W do
			sum += raw[(i + k - 1) % N + 1]
		end
		K[i] = sum / (2 * W + 1)
	end
	return setmetatable({ X = X, Y = Y, Z = Z, TX = TX, TZ = TZ, K = K, N = N, L = N * step, step = step, forward = forward }, Road) :: any
end

function Road.get(forward: boolean): Road
	local r = cache[forward]
	if not r then
		r = build(forward)
		cache[forward] = r
	end
	return r
end

-- signed shortest b - a along the loop
function Road.ds(self: Road, a: number, b: number): number
	local L = self.L
	return (b - a + L / 2) % L - L / 2
end

function Road.at(self: Road, s: number): (Vector3, number, number)
	local f = (s % self.L) / self.step
	local i0 = math.floor(f)
	local u = f - i0
	local i = i0 % self.N + 1
	local j = i % self.N + 1
	local X, Y, Z = self.X, self.Y, self.Z
	local p = Vector3.new(X[i] + (X[j] - X[i]) * u, Y[i] + (Y[j] - Y[i]) * u, Z[i] + (Z[j] - Z[i]) * u)
	local tx = self.TX[i] + (self.TX[j] - self.TX[i]) * u
	local tz = self.TZ[i] + (self.TZ[j] - self.TZ[i]) * u
	local l = math.sqrt(tx * tx + tz * tz)
	return p, tx / l, tz / l
end

-- right of the travel direction (tx, tz) is (-tz, 0, tx)
function Road.world(self: Road, s: number, d: number): Vector3
	local p, tx, tz = self:at(s)
	return p + Vector3.new(-tz * d, 0, tx * d)
end

function Road.project(self: Road, pos: Vector3, hint: number?): (number, number, number)
	local X, Z, N = self.X, self.Z, self.N
	local px, pz = pos.X, pos.Z
	local best, bd = 1, math.huge
	if hint then
		for k = -20, 20 do
			local i = (hint + k - 1) % N + 1
			local dx, dz = px - X[i], pz - Z[i]
			local dd = dx * dx + dz * dz
			if dd < bd then
				best, bd = i, dd
			end
		end
	end
	if not hint or bd > 70 * 70 then
		bd = math.huge
		for i = 1, N, 2 do
			local dx, dz = px - X[i], pz - Z[i]
			local dd = dx * dx + dz * dz
			if dd < bd then
				best, bd = i, dd
			end
		end
		for k = -2, 2 do
			local i = (best + k - 1) % N + 1
			local dx, dz = px - X[i], pz - Z[i]
			local dd = dx * dx + dz * dz
			if dd < bd then
				best, bd = i, dd
			end
		end
	end
	local i = best
	local tx, tz = self.TX[i], self.TZ[i]
	local dx, dz = px - X[i], pz - Z[i]
	local s = ((i - 1) * self.step + dx * tx + dz * tz) % self.L
	local d = -dx * tz + dz * tx
	return s, d, i
end

function Road.curvature(self: Road, s: number, ahead: number): number
	local K, N = self.K, self.N
	local i0 = math.floor((s % self.L) / self.step)
	local n = math.max(1, math.ceil(ahead / self.step))
	local m = 0
	for k = 0, n, 2 do
		local v = math.abs(K[(i0 + k) % N + 1])
		if v > m then
			m = v
		end
	end
	return m
end

-- Is `look` along the chain's own order at pos (true) or against it?
function Road.directionAt(pos: Vector3, look: Vector3): boolean
	local r = Road.get(true)
	local _, _, i = r:project(pos)
	return look.X * r.TX[i] + look.Z * r.TZ[i] >= 0
end

return Road
