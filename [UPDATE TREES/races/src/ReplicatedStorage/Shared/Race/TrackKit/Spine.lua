--!strict
-- TrackKit/Spine (sky agent, races local copy 2026-11-06): a sky track's road chain -> stations along the
-- route. Pure maths, no instances: the same numbers on the server and every client.
--
-- road = {
--   start = CFrame,      -- the start / finish line, on the road surface centre, LookVector = race direction
--   width = 40,          -- road width (studs)
--   gridLen = 130,       -- circuits: the straight before the line that holds the grid (Close ends with it)
--   pre = 130,           -- sprints: the straight laid behind the line for the grid
--   runout = 110,        -- sprints: the finish line sits this far before the road's end
--   chain = { item, ... },
-- }
-- items (a = degrees, + = right; every item starts and ends level and unbanked, so items join smoothly):
--   { "S", len, rise = 0, w = endWidth, rail = "L"|"R"|"both", hoops = {...}, boosts = {...}, floats = {...} }
--   { "T", a, radius, rise = 0, bank = 0 (degrees into the turn, eased in / out; less on a turn too short to ease it
--       in and out without folding the road past Spine.FOLD), w = endWidth,
--     rail = "out"|"in"|"L"|"R"|"both", hoops = {...}, boosts = {...} }
--   { "Gap", len, drop = 0, kick = { len, h } | false, land = { len, h } | false, hoops, floats }
--       a jump: a kicker (tag Ramp) on the end of the road before (that item must be a level "S" at least
--       kick.len long), `len` of air, then the road `drop` lower with a landing ramp on its start (that item
--       must be a level "S" at least land.len long)
--   { "Loop", side = 1 }  -- the city's loop (R 36, W 28, exit lane shifted 34 to the side); taper to 28 first
--   { "Wall", len, side = 1, gap = { u0, u1 } }  -- a straight with the city's highway wall ride on one side;
--       gap = no road floor between those fractions (ride the wall across)
--   { "CP" }              -- a checkpoint here
--   { "Close", radius = 120, bank = 6 }  -- circuits: turn - straight - turn (Dubins) back onto the grid straight
-- placed on an item (u = 0..1 along it): hoops = { { u, y = r + 2, x = 0, r = 14 } },
--   boosts = { { u, x = 0, len = 26, w = 12 } }, floats = { { u0, u1, h = 50, lift = 0, w = road + 16 } }

local Spine = {}

local Y = Vector3.yAxis
local DEG = math.pi / 180
local TAU = 2 * math.pi

-- the city's proven stunt dimensions (build/map/citystunts.lua)
Spine.LOOP = { R = 36, W = 28, shift = 34, seg = 60 }
Spine.WALL = { R = 22, H = 34, nq = 7, step = 8, thick = 3 }

local function smooth(u: number): number
	return u * u * (3 - 2 * u)
end
local function dsmooth(u: number): number
	return 6 * u * (1 - u)
end
local function rotY(v: Vector3, a: number): Vector3
	local c, s = math.cos(a), math.sin(a)
	return Vector3.new(v.X * c + v.Z * s, v.Y, -v.X * s + v.Z * c)
end
local function flatUnit(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-6 then f.Unit else Vector3.new(0, 0, -1)
end
Spine.flatUnit = flatUnit

-- tangent, surface right, surface normal for a horizontal heading f, grade (dy / dx) and bank beta (radians,
-- + raises the right side)
local function frame(f: Vector3, grade: number, beta: number): (Vector3, Vector3, Vector3)
	local t = (f + Y * grade).Unit
	local rh = f:Cross(Y).Unit
	local n0 = rh:Cross(t)
	local cb, sb = math.cos(beta), math.sin(beta)
	return t, rh * cb + n0 * sb, n0 * cb - rh * sb
end

-- No sharp folds (2026-11-07, user: "On the stratos map, you very often just get stopped for no reason from invisible
-- stuff", "might just be curved roads in general like this so if it is fix for all"). Where the road twists (a bank
-- easing in or out, a climbing turn) a quad is two triangles folded along a diagonal, by about the twist rate x the road's
-- width: the old 55-stud bank eases folded the road 9-15 degrees on every sky track, and a car's body (15.4 long, 0.9 over
-- the road) touched the fold. Now a bank eases in / out slowly enough that no fold passes FOLD (a climbing turn's own
-- twist counted first), a turn too short for its whole bank gets less of it, and a climb gets a quad per FOLD of grade
-- change. (Pieces.ribbon lays what still folds more as strips.)
Spine.FOLD = math.rad(3)

-- the bank's share of the turn spent easing in (and again out): smoothstep over the first / last q
local function bankEase(u: number, q: number): number
	return smooth(math.min(u / q, 1)) * smooth(math.min((1 - u) / q, 1))
end

-- a turn's bank (radians) and ease share q: as asked (degrees; none under 30 studs, full from 120), unless easing it in
-- and out within the turn would fold the road more than FOLD (twist rate x the quad's span sqrt(w^2 + 20^2), smoothstep's
-- steepest rate 1.5 x bank / ease, plus a climbing turn's own twist 1.5 x rise / (L x R))
function Spine.bankPlan(bankDeg: number, L: number, w: number, rise: number, R: number): (number, number)
	local want = bankDeg * DEG * math.clamp((L - 30) / 90, 0, 1)
	if want == 0 then
		return 0, 0.5
	end
	local budget = Spine.FOLD / math.sqrt(w * w + 400) - 1.5 * math.abs(rise) / (math.max(L, 1) * R)
	if budget <= 1e-6 then
		return 0, 0.5
	end
	local need = 1.5 * want / budget -- studs of ease (each end) the whole bank needs
	local ease = math.min(need, L / 2)
	return want * ease / need, math.clamp(ease / math.max(L, 1), 0.15, 0.5)
end

-- A segment's pose at u (0..1): position on the surface centre, tangent, right, normal, width, heading.
function Spine.pose(seg: any, u: number): (Vector3, Vector3, Vector3, Vector3, number, Vector3)
	local k = seg.kind
	if k == "S" or k == "Wall" then
		local p = seg.p0 + seg.f0 * (seg.L * u) + Y * (seg.rise * smooth(u))
		local t, r, n = frame(seg.f0, seg.rise * dsmooth(u) / seg.L, 0)
		return p, t, r, n, seg.w0 + (seg.w1 - seg.w0) * u, seg.f0
	elseif k == "T" then
		local f = rotY(seg.f0, -seg.sgn * seg.arad * u)
		local rh = f:Cross(Y).Unit
		local p = seg.c - rh * (seg.R * seg.sgn) + Y * (seg.rise * smooth(u))
		local t, r, n = frame(f, seg.rise * dsmooth(u) / seg.L, -seg.sgn * seg.bank * bankEase(u, seg.q))
		return p, t, r, n, seg.w0 + (seg.w1 - seg.w0) * u, f
	elseif k == "Gap" then
		local p = seg.p0 + seg.f0 * (seg.L * u) - Y * (seg.drop * u)
		local t, r, n = frame(seg.f0, -seg.drop / seg.L, 0)
		return p, t, r, n, seg.w0, seg.f0
	end
	-- Loop (citystunts loop(): the sideways shift eases in and out)
	local phi = TAU * u
	local R, sh, right, look = seg.R, seg.shift, seg.right, seg.f0
	local p = seg.p0 + right * (sh * (phi - math.sin(phi)) / TAU) + Y * (R * (1 - math.cos(phi))) + look * (R * math.sin(phi))
	local d = right * (sh * (1 - math.cos(phi)) / TAU) + Y * (R * math.sin(phi)) + look * (R * math.cos(phi))
	local t = d.Unit
	local n = (Y * math.cos(phi) - look * math.sin(phi)).Unit
	return p, t, t:Cross(n).Unit, n, seg.w0, seg.f0
end

-- The Dubins path (turn - straight - turn, radius R) from pose (p1, f1) to pose (p2, f2), flat: returns
-- { a1 (degrees, + right), straight, a2 } of the shortest of LSL / RSR / LSR / RSL.
local function dubins(p1: Vector3, f1: Vector3, p2: Vector3, f2: Vector3, R: number): (number, number, number)
	-- maths coordinates (x, -z): a positive Roblox yaw is counter-clockwise there
	local P1, P2 = Vector2.new(p1.X, -p1.Z), Vector2.new(p2.X, -p2.Z)
	local t1, t2 = math.atan2(-f1.Z, f1.X), math.atan2(-f2.Z, f2.X)
	local function dir(t: number): Vector2
		return Vector2.new(math.cos(t), math.sin(t))
	end
	local function left(h: Vector2): Vector2
		return Vector2.new(-h.Y, h.X)
	end
	local function m(a: number): number
		return a % TAU
	end
	local cL1, cR1 = P1 + left(dir(t1)) * R, P1 - left(dir(t1)) * R
	local cL2, cR2 = P2 + left(dir(t2)) * R, P2 - left(dir(t2)) * R
	local best, bA1, bS, bA2 = math.huge, 0, 0, 0
	local function try(a1: number, sLen: number, a2: number)
		local total = R * (math.abs(a1) + math.abs(a2)) + sLen
		if total < best then
			best, bA1, bS, bA2 = total, a1, sLen, a2
		end
	end
	local V, D = cL2 - cL1, (cL2 - cL1).Magnitude -- LSL
	if D > 1e-6 then
		local phi = math.atan2(V.Y, V.X)
		try(-m(phi - t1), D, -m(t2 - phi))
	end
	V, D = cR2 - cR1, (cR2 - cR1).Magnitude -- RSR
	if D > 1e-6 then
		local phi = math.atan2(V.Y, V.X)
		try(m(t1 - phi), D, m(phi - t2))
	end
	V, D = cR2 - cL1, (cR2 - cL1).Magnitude -- LSR
	if D >= 2 * R then
		local phi = math.atan2(V.Y, V.X) + math.asin(2 * R / D)
		try(-m(phi - t1), math.sqrt(D * D - 4 * R * R), m(phi - t2))
	end
	V, D = cL2 - cR1, (cL2 - cR1).Magnitude -- RSL
	if D >= 2 * R then
		local phi = math.atan2(V.Y, V.X) - math.asin(2 * R / D)
		try(m(t1 - phi), math.sqrt(D * D - 4 * R * R), -m(t2 - phi))
	end
	return bA1 / DEG, bS, bA2 / DEG
end

local function railFlags(rail: any, sgn: number): (boolean, boolean)
	if rail == "both" then
		return true, true
	elseif rail == "L" then
		return true, false
	elseif rail == "R" then
		return false, true
	elseif rail == "out" then
		return sgn > 0, sgn < 0 -- a right turn's outside is its left
	elseif rail == "in" then
		return sgn < 0, sgn > 0
	end
	return false, false
end

local function asItems(list: any): { any }
	local out = {}
	for _, v in list or {} do
		table.insert(out, v)
	end
	return out
end

-- Build the spine. closed = a circuit (the chain must come back to the start line; "Close" does it).
function Spine.build(road: any, closed: boolean): any
	local W = road.width or 40
	local start: CFrame = road.start
	local startF = flatUnit(start.LookVector)
	local out = {
		stations = {} :: { any },
		segs = {} :: { any },
		marks = {} :: { any },
		features = {} :: { any },
		gaps = {} :: { any },
		walls = {} :: { any },
		loops = {} :: { any },
		width = W,
		closed = closed,
		runout = road.runout or 110,
		startCF = CFrame.lookAt(start.Position, start.Position + startF),
	}
	local st = out.stations
	local p, f, w, s = start.Position, startF, W, 0
	local items = asItems(road.chain)
	if not closed then
		local pre = road.pre or 130
		p, s = p - f * pre, -pre
		table.insert(items, 1, { "S", pre, pre = true })
	end

	local function station(seg: any, idx: number, u: number, q: string, bl: boolean, br: boolean)
		local pp, t, r, n, ww, ff = Spine.pose(seg, u)
		local last = st[#st]
		local ss = if last then last.s + (pp - last.p).Magnitude else s
		table.insert(st, { p = pp, t = t, r = r, u = n, f = ff, s = ss, w = ww, q = q, seg = idx, bl = bl, br = br })
	end

	local function sample(seg: any, idx: number, n: number, q: string, bl: boolean, br: boolean)
		seg.i0 = math.max(#st, 1)
		if #st == 0 then
			station(seg, idx, 0, q, bl, br)
		end
		for j = 1, n do
			station(seg, idx, j / n, q, bl, br)
		end
		seg.i1 = #st
		seg.s1 = st[#st].s
		local pp, _, _, _, ww, ff = Spine.pose(seg, 1)
		p, f, w, s = pp, ff, ww, seg.s1
	end

	local function placeFeatures(seg: any, item: any)
		for _, h in item.hoops or {} do
			local pp, t, r, n = Spine.pose(seg, h.u or h[1] or 0.5)
			local rad = h.r or 14
			local c = pp + n * (h.y or (rad + 2)) + r * (h.x or 0)
			table.insert(out.features, { kind = "Hoop", cf = CFrame.fromMatrix(c, r, n, -t), r = rad })
		end
		for _, b in item.boosts or {} do
			local pp, t, r, n = Spine.pose(seg, b.u or b[1] or 0.5)
			table.insert(out.features, {
				kind = "Boost",
				cf = CFrame.fromMatrix(pp + r * (b.x or 0), r, n, -t),
				size = Vector3.new(b.w or 12, 0.12, b.len or 26),
			})
		end
		for _, fl in item.floats or {} do
			local u0, u1 = fl.u0 or fl[1] or 0, fl.u1 or fl[2] or 1
			local pa = Spine.pose(seg, u0)
			local pb = Spine.pose(seg, u1)
			local _, _, r, n, ww = Spine.pose(seg, (u0 + u1) / 2)
			local h = fl.h or 50
			local below = if seg.kind == "Gap" then 24 else 2 -- over a gap the jump arc dips under the straight line
			local along = pb - pa
			local c = (pa + pb) / 2 + n * ((h - below) / 2)
			local look = along.Unit
			local up = r:Cross(look).Unit
			table.insert(out.features, {
				kind = "Float",
				cf = CFrame.fromMatrix(c, look:Cross(up).Unit, up, -look),
				size = Vector3.new(fl.w or (ww + 16), h + below, along.Magnitude),
				lift = fl.lift or 0,
			})
		end
	end

	local i = 1
	while i <= #items do
		local item = items[i]
		local kind = item[1]
		local idx = #out.segs + 1
		if kind == "S" or kind == "Wall" then
			local L = item[2]
			local seg = { kind = kind, p0 = p, f0 = f, s0 = s, L = L, rise = item.rise or 0, w0 = w, w1 = item.w or w, pre = item.pre }
			table.insert(out.segs, seg)
			local bl, br = railFlags(item.rail, 0)
			if kind == "Wall" then
				seg.rise, seg.w1 = 0, w
				local side = item.side or 1
				local g = item.gap
				local wall = {
					kind = "Wall",
					cf = CFrame.lookAt(p, p + f),
					len = L,
					side = side,
					o0 = w / 2,
					gap = if g then { g[1] * L, g[2] * L } else nil,
				}
				table.insert(out.features, wall)
				table.insert(out.walls, { seg = idx, side = side, len = L, o0 = w / 2, gap = wall.gap, p0 = p, f = f })
				if side > 0 then
					br = false -- the wall is that side's edge
				else
					bl = false
				end
				if g then
					seg.i0 = math.max(#st, 1)
					if #st == 0 then
						station(seg, idx, 0, "road", bl, br)
					end
					station(seg, idx, g[1], "road", bl, br)
					station(seg, idx, g[2], "air", false, false)
					station(seg, idx, 1, "road", bl, br)
					seg.i1 = #st
					seg.s1 = st[#st].s
					local pp, _, _, _, ww, ff = Spine.pose(seg, 1)
					p, f, w, s = pp, ff, ww, seg.s1
				else
					sample(seg, idx, 1, "road", bl, br)
				end
			else
				-- a climb: a quad every 20 studs (each a flat tilted box; the smoothstep grade changes by under 1.5
				-- degrees from one to the next)
				local n = if seg.rise ~= 0 then math.max(2, math.ceil(L / 20)) else 1
				if seg.rise ~= 0 then
					-- the grade turns fastest at the ends (smoothstep: 6 x rise / L per unit of u): at most FOLD a joint
					n = math.max(n, math.ceil(6 * math.abs(seg.rise) / (L * math.tan(Spine.FOLD))))
				end
				sample(seg, idx, n, "road", bl, br)
			end
			placeFeatures(seg, item)
		elseif kind == "T" then
			local a, R = item[2], item[3]
			local sgn = if a >= 0 then 1 else -1
			local arad = math.abs(a) * DEG
			-- a bank eases in and out over the turn: a short turn gets less of it, none under 30 studs (a 3.6-stud
			-- closing arc banked 8 degrees twisted the road 8 degrees and back in 3.6 studs)
			local L = R * arad
			local bank, q = Spine.bankPlan(item.bank or 0, L, math.max(w, item.w or w), item.rise or 0, R)
			local seg = {
				kind = "T", p0 = p, f0 = f, s0 = s, A = a, R = R, sgn = sgn, arad = arad, L = L,
				rise = item.rise or 0, bank = bank, q = q, w0 = w, w1 = item.w or w,
				c = p + f:Cross(Y).Unit * (R * sgn),
			}
			table.insert(out.segs, seg)
			-- quads: by arc angle (the outer edge's chord sags at most 0.35, 4-9 degrees a quad), every 24 studs on a
			-- climb, and where a bank eases in / out (Spine bankEase: the first and last seg.q of the turn) every 20 studs,
			-- at least 4 quads each end: the steady middle needs no more than its arc
			local dth = math.clamp(2 * math.acos(1 - 0.35 / (R + w / 2)), 4 * DEG, 9 * DEG)
			local function count(frac: number): number
				local n = math.ceil(arad * frac / dth)
				if seg.rise ~= 0 then
					-- (a short climbing turn, e.g. a Close's: at most FOLD of grade change a quad, as on a straight)
					n = math.max(n, math.ceil(L * frac / 24), math.ceil(6 * math.abs(seg.rise) * frac / (L * math.tan(Spine.FOLD))))
				end
				return math.max(n, 1)
			end
			local us = {}
			if seg.bank ~= 0 then
				local q = seg.q
				local nE = math.max(4, math.ceil(q * L / 20))
				for j = 1, nE do
					table.insert(us, q * j / nE)
				end
				if q < 0.5 then
					local nM = count(1 - 2 * q)
					for j = 1, nM do
						table.insert(us, q + (1 - 2 * q) * j / nM)
					end
				end
				for j = 1, nE do
					table.insert(us, 1 - q + q * j / nE)
				end
			else
				local n = math.max(2, count(1))
				for j = 1, n do
					table.insert(us, j / n)
				end
			end
			local bl, br = railFlags(item.rail, sgn)
			seg.i0 = math.max(#st, 1)
			if #st == 0 then
				station(seg, idx, 0, "road", bl, br)
			end
			for _, u in us do
				station(seg, idx, u, "road", bl, br)
			end
			seg.i1 = #st
			seg.s1 = st[#st].s
			local pp, _, _, _, ww, ff = Spine.pose(seg, 1)
			p, f, w, s = pp, ff, ww, seg.s1
			placeFeatures(seg, item)
		elseif kind == "Gap" then
			local G = item[2]
			local seg = { kind = "Gap", p0 = p, f0 = f, s0 = s, L = G, drop = item.drop or 0, w0 = w, w1 = w }
			table.insert(out.segs, seg)
			local kick = if item.kick == false then nil else (item.kick or { 32, 5 })
			local land = if item.land == false then nil else (item.land or { 48, 5 })
			local gap = { seg = idx, p0 = p, f = f, G = G, drop = seg.drop, w = w, s0 = s, kick = kick, land = land }
			table.insert(out.gaps, gap)
			if kick then
				local low = p - f * kick[1]
				table.insert(out.features, { kind = "Ramp", cf = CFrame.lookAt(low, low + f), len = kick[1], w = w, h = kick[2], lip = true })
			end
			sample(seg, idx, math.max(1, math.ceil(G / 25)), "air", false, false)
			gap.s1 = s
			if land then
				local low = p + f * land[1]
				table.insert(out.features, { kind = "Ramp", cf = CFrame.lookAt(low, low - f), len = land[1], w = w, h = land[2], lip = false })
			end
			placeFeatures(seg, item)
		elseif kind == "Loop" then
			local L = Spine.LOOP
			assert(math.abs(w - L.W) < 0.05, "TrackKit: taper the road to " .. L.W .. " before a Loop (it is " .. w .. ")")
			local side = item.side or 1
			-- (right = the side the exit lane shifts to; Spine.pose eases the shift in and out)
			local seg = {
				kind = "Loop", p0 = p, f0 = f, s0 = s, R = L.R, shift = L.shift, right = f:Cross(Y).Unit * side,
				w0 = w, w1 = w, side = side,
			}
			table.insert(out.segs, seg)
			table.insert(out.features, { kind = "Loop", cf = CFrame.lookAt(p, p + f), r = L.R, w = L.W, shift = L.shift, side = side, seg = L.seg })
			table.insert(out.loops, { seg = idx, p0 = p, f = f, side = side })
			sample(seg, idx, 36, "loop", false, false) -- leaves along its entry heading, shifted sideways
		elseif kind == "CP" then
			table.insert(out.marks, { s = s, style = item.style })
		elseif kind == "Close" then
			local gl = road.gridLen or 130
			local goal = start.Position - startF * gl
			local R = item.radius or item[2] or 120
			local a1, sl, a2 = dubins(p, f, goal, startF, R)
			local l1, l2 = math.abs(a1) * DEG * R, math.abs(a2) * DEG * R
			local total = math.max(l1 + sl + l2, 1)
			local dy = goal.Y - p.Y
			local bank = item.bank or 6
			local new = {
				{ "T", a1, R, rise = dy * l1 / total, bank = bank, rail = item.rail },
				{ "S", sl, rise = dy * sl / total, w = W },
				{ "T", a2, R, rise = dy * l2 / total, bank = bank, rail = item.rail },
				{ "S", gl, w = W },
			}
			out.close = { a1 = a1, straight = sl, a2 = a2, R = R }
			for k = #new, 1, -1 do
				local it = new[k]
				local keep = (it[1] == "T" and math.abs(it[2]) > 1e-3) or (it[1] == "S" and it[2] > 0.01)
				if keep then
					table.insert(items, i + 1, it)
				end
			end
		else
			error("TrackKit: unknown road item " .. tostring(kind))
		end
		i += 1
	end

	-- a kicker / landing wedge must sit on level road (a wedge on a slope floats or sinks: a step)
	out.warnings = {}
	for _, g in out.gaps do
		local before, after = out.segs[g.seg - 1], out.segs[g.seg + 1]
		if g.kick and not (before and (before.kind == "S" or before.kind == "Wall") and before.rise == 0 and before.L >= g.kick[1]) then
			table.insert(out.warnings, ("gap at %.0f: the kicker needs a level straight of %d before it"):format(g.s0, g.kick[1]))
		end
		if g.land and not (after and after.kind == "S" and after.rise == 0 and after.L >= g.land[1]) then
			table.insert(out.warnings, ("gap at %.0f: the landing wedge needs a level straight of %d after it"):format(g.s0, g.land[1]))
		end
	end
	out.length = s
	if closed then
		out.closeError = (p - start.Position).Magnitude
		out.headingError = math.acos(math.clamp(f:Dot(startF), -1, 1)) / DEG
	end
	return out
end

-- Pose (CFrame on the road surface, LookVector = travel) at distance s along the spine.
function Spine.cframeAt(sp: any, s: number): CFrame
	local st = sp.stations
	local lo, hi = 1, #st
	if s <= st[1].s then
		hi = 2
	elseif s >= st[#st].s then
		lo = #st - 1
	else
		while hi - lo > 1 do
			local mid = (lo + hi) // 2
			if st[mid].s <= s then
				lo = mid
			else
				hi = mid
			end
		end
	end
	local a, b = st[lo], st[lo + 1] or st[lo]
	local span = b.s - a.s
	local k = if span > 1e-6 then math.clamp((s - a.s) / span, 0, 1) else 0
	local p = a.p:Lerp(b.p, k)
	local near = if k < 0.5 then a else b
	return CFrame.fromMatrix(p, near.r, near.u, -near.t)
end

-- the station index whose span holds s
function Spine.indexAt(sp: any, s: number): number
	local st = sp.stations
	local lo, hi = 1, #st
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if st[mid].s <= s then
			lo = mid
		else
			hi = mid
		end
	end
	return lo
end

-- true when the road runs from s to s + len without air or loop pieces
function Spine.roadAt(sp: any, s: number, len: number): boolean
	local st = sp.stations
	local i = Spine.indexAt(sp, s)
	while i < #st and st[i].s < s + len do
		if st[i + 1].q ~= "road" then
			return false
		end
		i += 1
	end
	return true
end

-- Checkpoints: the middle of every turn of 50+ degrees, after every loop, landing and wall ride, the
-- chain's own { "CP" } marks, and one in any stretch longer than 520 studs (never beside a wall ride: then
-- just before it, see below); the last one is the start / finish line (circuit) or the finish (sprint).
-- Returns { { s, style } } in order.
function Spine.checkpoints(sp: any): { any }
	local want = {}
	local function add(s: number, prio: number, style: string?)
		table.insert(want, { s = s, prio = prio, style = style })
	end
	for _, seg in sp.segs do
		if seg.pre then
			continue
		end
		if seg.kind == "T" and math.abs(seg.A) >= 50 then
			add((seg.s0 + seg.s1) / 2, 2)
		elseif seg.kind == "Loop" then
			add(seg.s1 + 40, 3)
		elseif seg.kind == "Wall" then
			add(seg.s1 + 15, 3)
		end
	end
	for _, g in sp.gaps do
		add(g.s1 + (if g.land then g.land[1] else 0) + 25, 3)
	end
	for _, m in sp.marks do
		add(m.s, 4, m.style)
	end
	local L = sp.length
	local finish = if sp.closed then L else L - (sp.runout or 110)
	local first, last = if sp.closed then 160 else 60, finish - (if sp.closed then 170 else 60)
	-- snap onto the road (a respawn needs 20 studs of road after the gate), keep inside the race
	local list = {}
	for _, c in want do
		local s = c.s
		local tries = 0
		while not Spine.roadAt(sp, s, 22) and tries < 200 do
			s += 5
			tries += 1
		end
		if s >= first and s <= last then
			table.insert(list, { s = s, prio = c.prio, style = c.style })
		end
	end
	table.sort(list, function(a, b)
		return a.s < b.s
	end)
	-- fill long stretches. A filler never stands beside a wall ride (2026-11-06, FORGE): its box spans the road,
	-- so a car riding the wall past it went round it (the next gate said MISSED CHECKPOINT and sent it back);
	-- one that would goes 20 studs before the wall's start instead, or there is none
	local function wallAt(s: number): any?
		for _, seg in sp.segs do
			if seg.kind == "Wall" and s >= seg.s0 - 10 and s <= seg.s1 + 10 then
				return seg
			end
		end
		return nil
	end
	local filled = {}
	local prev = 0
	for k = 1, #list + 1 do
		local nxt = if k <= #list then list[k].s else finish
		while nxt - prev > 520 do
			local s = prev + math.min((nxt - prev) / 2, 400)
			local tries = 0
			while not Spine.roadAt(sp, s, 22) and tries < 100 do
				s += 5
				tries += 1
			end
			local wall = wallAt(s)
			if wall then
				s = wall.s0 - 20
				if s <= prev + 110 or not Spine.roadAt(sp, s, 22) or wallAt(s) then
					break
				end
			end
			if s >= nxt - 60 then
				break
			end
			table.insert(filled, { s = s, prio = 1 })
			prev = s
		end
		if k <= #list then
			table.insert(filled, list[k])
			prev = list[k].s
		end
	end
	-- merge neighbours closer than 110 studs (the higher priority stays)
	local merged = {}
	for _, c in filled do
		local top = merged[#merged]
		if top and c.s - top.s < 110 then
			if c.prio > top.prio then
				merged[#merged] = c
			end
		else
			table.insert(merged, c)
		end
	end
	table.insert(merged, { s = finish, prio = 9, style = "Line" })
	return merged
end

-- 8 grid slots (2 wide, staggered) behind the start line, on the surface, LookVector = race direction.
function Spine.grid(sp: any): { CFrame }
	local line = if sp.closed then sp.length else 0
	local out = {}
	local lat = math.max(sp.width / 4, 6.5)
	for k = 1, 8 do
		local row = (k + 1) // 2
		local col = if k % 2 == 1 then -1 else 1
		local back = 14 + (row - 1) * 25 + (if col > 0 then 12 else 0)
		local cf = Spine.cframeAt(sp, line - back)
		table.insert(out, cf * CFrame.new(col * lat, 0, 0))
	end
	return out
end

return Spine
