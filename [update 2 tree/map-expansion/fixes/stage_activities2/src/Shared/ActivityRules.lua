--!strict
-- Shared/ActivityRules (contract G2, 2026-11-23): the activities' rules as maths, no instances, no side effects (the server's
-- judges, the client's HUD and tools/g2_check.luau run the same functions). The rows and the numbers: Shared/Activities.
--   cf(box) -> CFrame                      a row's { p, l, u } as a CFrame (look along l, up u)
--   inBox(box, size, pos) -> boolean       pos inside the oriented box (size = { x, y, z } or Vector3)
--   crossed(box, size, a, b) -> boolean    the segment a -> b goes through the box's middle plane forward (along its look)
--                                          inside its width and height (the race referee's gate maths, for boxes of ours)
--   ringCross(ring, a, b, margin) -> boolean   a -> b through a ring's plane within its radius + margin (either way)
--   nearSegment(a, b, c, r) -> boolean     the segment a -> b passes within r of c
--   route(route, pos) -> (flat distance, the route's height there)   to a polyline { { x, y, z } }
--   inPoly(poly, x, z, grow?) -> boolean   (x, z) inside a polygon of { x, z } corners grown by `grow`
--   golfInCup(row, hole, pos, grow?) -> boolean   the ball's centre at pos lies in that hole's cup
--   darts(target, pos) -> points           the ring a stop at pos is in (0 off the target)
--   payBase(row, result) -> (kind key, share 0..1)
--   decayMult(n, t, now) / decayAdd(...)  the per-place repeat decay (Pay.Decay, HalfLife, Floor)
--   pay(row, result, rec, now) -> (run cash before the multipliers, the record updated, the first-clear bonus)
--                                          rec = profile.activities
--   clock(s) -> "m:ss.d"
local Activities = require(script.Parent:WaitForChild("Activities"))

local Rules = {}

local function v3(t: any): Vector3
	if typeof(t) == "Vector3" then
		return t
	end
	return Vector3.new(t[1], t[2], t[3])
end
Rules.v3 = v3

function Rules.cf(box: any): CFrame
	local p, l, u = v3(box.p), v3(box.l), v3(box.u or { 0, 1, 0 })
	return CFrame.lookAt(p, p + l, u)
end

function Rules.inBox(box: any, size: any, pos: Vector3): boolean
	local s = v3(size)
	local lp = Rules.cf(box):PointToObjectSpace(pos)
	return math.abs(lp.X) <= s.X / 2 and math.abs(lp.Y) <= s.Y / 2 and math.abs(lp.Z) <= s.Z / 2
end

-- a gate (a checkpoint's box: cf at the road's surface, size = width, height, depth): through its middle plane going
-- forward, inside its width and from 4 under its cf up to its height (RaceConfig.Referee.BoxBelow 4), with `margin` more
function Rules.crossed(box: any, size: any, a: Vector3, b: Vector3, margin: number?): boolean
	local cf = Rules.cf(box)
	local s = v3(size)
	local la, lb = cf:PointToObjectSpace(a), cf:PointToObjectSpace(b)
	if not (la.Z > 0 and lb.Z <= 0) then
		return false
	end
	local k = la.Z / (la.Z - lb.Z)
	local p = la:Lerp(lb, k)
	local m = margin or 0
	return math.abs(p.X) <= s.X / 2 + m and p.Y >= -4 - m and p.Y <= s.Y + m
end

-- where along a -> b (0..1) the segment crosses the box's middle plane forward (1 when it doesn't)
function Rules.crossFrac(box: any, a: Vector3, b: Vector3): number
	local cf = Rules.cf(box)
	local la, lb = cf:PointToObjectSpace(a), cf:PointToObjectSpace(b)
	if la.Z > 0 and lb.Z <= 0 then
		return math.clamp(la.Z / (la.Z - lb.Z), 0, 1)
	end
	return 1
end

function Rules.ringCross(ring: any, a: Vector3, b: Vector3, margin: number?): boolean
	local c, l = v3(ring.c), v3(ring.l)
	local da, db = (a - c):Dot(l), (b - c):Dot(l)
	if (da > 0) == (db > 0) or math.abs(da - db) < 1e-6 then
		return false
	end
	local k = da / (da - db)
	local p = a:Lerp(b, k)
	return (p - c).Magnitude <= (ring.r or 14) + (margin or 2)
end

function Rules.nearSegment(a: Vector3, b: Vector3, c: Vector3, r: number): boolean
	local ab = b - a
	local l2 = ab:Dot(ab)
	local k = if l2 > 1e-9 then math.clamp((c - a):Dot(ab) / l2, 0, 1) else 0
	return (a + ab * k - c).Magnitude <= r
end

-- the flat distance from pos to the route's polyline and the route's height at the nearest point
function Rules.route(route: { any }, pos: Vector3): (number, number)
	local best, bestY = math.huge, pos.Y
	for i = 1, #route - 1 do
		local a, b = route[i], route[i + 1]
		local ax, az, bx, bz = a[1], a[3], b[1], b[3]
		local dx, dz = bx - ax, bz - az
		local l2 = dx * dx + dz * dz
		local k = if l2 > 1e-9 then math.clamp(((pos.X - ax) * dx + (pos.Z - az) * dz) / l2, 0, 1) else 0
		local qx, qz = ax + dx * k, az + dz * k
		local d = math.sqrt((pos.X - qx) ^ 2 + (pos.Z - qz) ^ 2)
		if d < best then
			best = d
			bestY = a[2] + (b[2] - a[2]) * k
		end
	end
	return best, bestY
end

-- a point (x, z) inside a polygon { { x, z } } (a hole's area: four corners) grown by `grow` (each corner pushed out from
-- the middle by grow)
function Rules.inPoly(poly: { any }, x: number, z: number, grow: number?): boolean
	local g = grow or 0
	local n = #poly
	local cx, cz = 0, 0
	for _, q in poly do
		cx += q[1]
		cz += q[2]
	end
	cx /= n
	cz /= n
	local function corner(q: any): (number, number)
		local dx, dz = q[1] - cx, q[2] - cz
		local d = math.max(1, math.sqrt(dx * dx + dz * dz))
		return q[1] + dx / d * g, q[2] + dz / d * g
	end
	local inside = false
	for i = 1, n do
		local ax, az = corner(poly[i])
		local bx, bz = corner(poly[(i % n) + 1])
		if (az > z) ~= (bz > z) then
			local xi = ax + (z - az) * (bx - ax) / (bz - az)
			if x < xi then
				inside = not inside
			end
		end
	end
	return inside
end

-- golf: the ball (its centre at pos) is in a hole's cup: within the cup's half (+ grow) of its middle, flat, and its foot
-- (centre less the radius) under the green's top by Kinds.golf.Holed.Below (the cup is 1.5 deep: a ball resting in it is
-- 1.5 under, one on the green 0)
function Rules.golfInCup(row: any, hole: any, pos: Vector3, grow: number?): boolean
	local cup = hole.cup
	local c = v3(cup.c)
	local R = (row.ball or 8) / 2
	local flat = math.sqrt((pos.X - c.X) ^ 2 + (pos.Z - c.Z) ^ 2)
	return flat <= cup.half + (grow or 0) and pos.Y - R <= cup.top - Activities.Kinds.golf.Holed.Below
end

function Rules.darts(target: any, pos: Vector3): number
	local c = v3(target.c)
	local d = math.sqrt((pos.X - c.X) ^ 2 + (pos.Z - c.Z) ^ 2)
	local pts = 0
	for i, r in target.r do
		if d <= r then
			pts = target.pts[i]
		end
	end
	return pts
end

-- the kind of pay and the share of it a result earns (quality 0..1, never under Pay.MinShare for a finished run)
function Rules.payBase(row: any, result: any): (string, number)
	local P = Activities.Pay
	local share = 1
	local key = row.kind
	if row.kind == "trial" then
		key = if row.closed == false then "sprint" else "trial"
		local par = (row.length or 1000) / 95
		share = math.clamp(par / math.max(result.time or par, 0.1), 0, 1)
	elseif row.kind == "golf" then
		local par = 0
		for _, h in row.holes do
			par += h.par
		end
		share = math.clamp(1 - ((result.strokes or par) - par) / 8, 0, 1)
	elseif row.kind == "bowl" then
		share = math.clamp((result.pins or 0) / (10 * (row.rolls or 3)), 0, 1)
	elseif row.kind == "pad" then
		if row.target then
			key = "darts"
			share = math.clamp((result.points or 0) / 100, 0, 1)
		else
			share = 1 -- (ACTIVITIES 2 2026-11-23, contract G2b: RING TOSS's ring is a boost, no share of the pay)
		end
	elseif row.kind == "updraft" then
		-- (ACTIVITIES 2 2026-11-23, contract G2b: the rings are boosts, no share of the pay: the landing alone)
		share = if result.landed then 1 else 0
	elseif row.kind == "orbs" then
		share = math.clamp((result.got or 0) / #row.orbs, 0, 1)
	end
	return key, math.max(share, P.MinShare)
end

-- the repeat count of one place now (it halves every HalfLife s)
function Rules.decayCount(rec: any, now: number): number
	if type(rec) ~= "table" or type(rec.n) ~= "number" or type(rec.t) ~= "number" then
		return 0
	end
	return rec.n * 0.5 ^ (math.max(0, now - rec.t) / Activities.Pay.HalfLife)
end

function Rules.decayMult(count: number): number
	local P = Activities.Pay
	return math.max(P.Floor, P.Decay ^ math.max(0, count))
end

-- the cash one finished run earns before the multipliers, the record (profile.activities) moved on (the place's repeat
-- count, the rolling hour's sum, the first-clear mark; `rec` is changed in place) and the place's first-clear bonus (0
-- after the first: it is never multiplied, never counted in the hour). A failed run earns nothing.
function Rules.pay(row: any, result: any, rec: any, now: number): (number, any, number)
	local P = Activities.Pay
	if not result or not result.ok then
		return 0, rec, 0
	end
	rec.farm = rec.farm or {}
	rec.first = rec.first or {}
	rec.hour = rec.hour or { t = now, paid = 0 }
	local key, share = Rules.payBase(row, result)
	local count = Rules.decayCount(rec.farm[row.id], now)
	local cash = (P.Run[key] or 0) * share * Rules.decayMult(count)
	rec.farm[row.id] = { n = count + 1, t = now }
	-- the rolling hour (a window that starts at its first pay and resets an hour later): the runs' pay is capped by it
	if now - (rec.hour.t or now) >= 3600 then
		rec.hour = { t = now, paid = 0 }
	end
	local room = math.max(0, P.HourCap - (rec.hour.paid or 0))
	cash = math.floor(math.min(cash, room) / P.Round) * P.Round
	rec.hour.paid = (rec.hour.paid or 0) + cash
	-- a place's first finished run ever: its bonus on top (once per player per place, outside the hour's cap)
	local first = 0
	if not rec.first[row.id] then
		rec.first[row.id] = true
		first = P.First
	end
	return math.max(0, cash), rec, first
end

function Rules.clock(s: number): string
	s = math.max(0, s)
	local m = math.floor(s / 60)
	local r = s - m * 60
	local whole = math.floor(r)
	local tenth = math.floor((r - whole) * 10)
	return string.format("%d:%02d.%d", m, whole, tenth)
end

return Rules
