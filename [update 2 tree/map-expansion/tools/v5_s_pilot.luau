-- tools/v5_s_pilot.luau (V5 2026-11-28, builder S): tools/v4_pilot.luau with ONE change: the glider may open at any height now
-- (SkydiveConfig.Canopy.OpenMaxY is gone); the autopilot keeps its own rule of opening for the gold rings under 1,400
-- (the old OpenMaxY's number) so its flights are the same as SKYDIVE 4's.
--!nocheck
-- tools/v4_pilot.luau (contract V4 section 6 S4, 2026-11-27; Lune 0.10.5): THE AUTOPILOTS of tools/v4_skydive_sim.luau, through
-- the real Skydive.step only (they press the controls a player has: the move stick, the camera's way, THE SWITCH). One
-- pilot for all three skills; a skill is its lag (it acts on its own dive as it was `lag` s ago) and its stick (the share
-- of the move control it ever pushes):
--   * FREE FALL: it goes for the next ring of the course it can still reach, on its own line in the fork (it gives a ring up
--     when even its best way misses it by more than its reach, and looks on to the next, as a player does). For a ring it
--     works out, for each way to hold the stick (a dive, neutral, a flare, and between), the time to the ring's height, where
--     the ring will be then (a mover by Skydive.ringCF at that moment's server time), the drift it carries, and the flat
--     velocity it would have to ask for; it holds the way with no miss (neutral when that is comfortable, else the one with
--     the most room; when none, the least miss), and turns the camera so that the stick's back / side mix points at the ring
--     (flare and track together glide furthest: the long gap needs it).
--   * IT LOOKS AHEAD: when a rollout of the real step says the ring is still passed if it already steers for the NEXT one, it
--     does (a slalom's swings are flown as one weave, not stop and go).
--   * THE OPENING: after the last free-fall ring it drifts along the first gold ring's way in (so it is moving that way: the
--     canopy flies the way the body was going) and opens when a rollout of its OWN canopy flight, from where it will be after
--     its own lag and flown with that lag, goes through that ring (never above Canopy.OpenMaxY; the canopy opens itself at
--     AutoOpenY if no moment comes).
--   * Under the canopy: each gold ring from its approach side, the glide matched by the speed-up or the brake (the plain
--     glide is the flattest it has), too high = off the line by the angle whose closing slope matches, either side in turn;
--     the landing: tools/v3_skydive_sim.luau's pilot (straight in, weaving, or away and back).
--   (opts.debug prints the opening's rollouts.)
local P = {}

function P.make(K, S, opts)
	local Fc, B, C = K.Fall, K.Rings.Boost, K.Canopy
	local rings = S.rings()
	local V3 = opts.V3
	local CFrame = opts.CF
	local function flat(v)
		return V3.new(v.X, 0, v.Z)
	end
	local SERVER0 = opts.server0 or 0
	local lag, stick = opts.lag or 0, opts.stick or 1
	local line = opts.line or "easy"
	local missFirst = opts.missFirst == true
	-- THE OPENING: LEAD studs before the canopy's first ring on its approach line, at OPEN_Y (a little high: under the canopy
	-- it weaves off what it has too much, below); a late pilot knows it is late and decides that much higher
	local LEAD = opts.lead or 450
	-- the canopy's glide (studs down per stud on) at a drive share: + = sped up, - = braked; the plain glide is the flattest
	local function slopeAt(dr)
		if dr >= 0 then
			return (C.Down + (C.SpeedDown - C.Down) * dr) / (C.Forward + (C.SpeedForward - C.Forward) * dr)
		end
		local b = -dr
		return (C.Down + (C.BrakeDown - C.Down) * b) / (C.Forward + (C.BrakeForward - C.Forward) * b)
	end
	-- the height it plans to open at, LEAD out: its own canopy's middle glide (plain .. its steepest) over the way in, + the
	-- opening's drop (about 60); the rollout below decides the real moment
	local OPEN_Y = opts.openY
	if not OPEN_Y then
		local firstY = 160
		for _, r in rings do
			if r.section == "I" then
				firstY = r.cf.Position.Y
				break
			end
		end
		local mid = (slopeAt(0) + math.max(slopeAt(stick), slopeAt(-stick))) / 2
		OPEN_Y = firstY + 60 + (LEAD - 90) * mid
	end
	local margin = opts.margin or (4 + 22 * lag)
	local force = opts.force -- (checks) { [ring index] = "dive" | "track" | "flare-track" }: that ring flown that way only
	local only = opts.only -- (checks) the only rings it goes for (a set), else the whole course on its line
	local hist = {}
	local skipped = {}
	local canopyFirst, canopyLast = nil, nil
	local fallRings = {}
	for i, r in rings do
		if r.section == "I" then
			canopyFirst = canopyFirst or i
			canopyLast = i
		else
			table.insert(fallRings, i)
		end
	end
	local function rot(v, a) -- (radians, in the X / Z plane)
		local c, s = math.cos(a), math.sin(a)
		return V3.new(v.X * c - v.Z * s, 0, v.X * s + v.Z * c)
	end
	local function past(d, r) -- is this ring behind the body for good? (one lying flat: under its height; a gate: under its rim)
		local c = r.cf.Position
		if r.cf.LookVector.Y < -0.999 then
			return d.p.Y < c.Y
		end
		return d.p.Y < c.Y - r.r - 2
	end
	-- the drop over t: the sink easing from s0 to Z over TauV, less a ring's lift dying away
	local function dropIn(t, s0, Z, lift)
		local tv = Fc.TauV
		local dr = Z * t - (Z - s0) * tv * (1 - math.exp(-t / tv))
		if lift ~= 0 then
			dr -= lift * B.LiftTau * (1 - math.exp(-t / B.LiftTau))
		end
		return dr
	end
	local function timeToDrop(h, s0, Z, lift)
		if h <= 0 then
			return 0
		end
		local lo, hi = 0, 0.5
		while dropIn(hi, s0, Z, lift) < h do
			hi *= 2
			if hi > 400 then
				return math.huge
			end
		end
		for _ = 1, 32 do
			local mid = (lo + hi) / 2
			if dropIn(mid, s0, Z, lift) < h then
				lo = mid
			else
				hi = mid
			end
		end
		return hi
	end
	-- the required steering velocity to be at displacement D (flat) after t, with what the body carries
	local function wantFor(d, D, t)
		local ts = Fc.TauSteer
		local e = ts * (1 - math.exp(-t / ts))
		local drift = d.coast * (Fc.TauCoast * (1 - math.exp(-t / Fc.TauCoast))) + d.boost * (B.FallTau * (1 - math.exp(-t / B.FallTau))) + d.steer * e
		return (D - drift) / math.max(t - e, 0.02), math.max(t - e, 0.02)
	end
	local SHARES = { 0, -0.25, -0.45, -0.6, -0.75, -1, 0.3, 0.6, 1 }
	-- the controls for going through ring r from dive state d: (input, miss, ratio, t)
	local function planFor(d, r, aimOff, way)
		local s0 = -d.vy
		local best = nil
		for _, k in SHARES do
			local a = k * stick
			if way == "dive" and k ~= 1 then
				continue
			elseif way == "track" and k ~= 0 then
				continue
			elseif way == "flare-track" and k >= 0 then
				continue
			end
			local Z = Fc.Down * (if a > 0 then 1 + (Fc.DiveMul - 1) * a else 1 - (1 - Fc.FlareMul) * (-a))
			local smax = math.sqrt(math.max(0, stick * stick - a * a))
			local FB = if a > 0 then a * Fc.Forward else -a * Fc.Back
			local wmax = math.sqrt(FB * FB + (smax * Fc.Track) ^ 2)
			local h = d.p.Y - r.cf.Position.Y
			local t = timeToDrop(h, s0, Z, d.lift)
			if t == math.huge then
				continue
			end
			local at = S.ringCF(r, SERVER0 + d.t + t).Position
			if aimOff then
				at += aimOff
			end
			local W, span = wantFor(d, flat(at - d.p), t)
			local w = W.Magnitude
			local err = if w < FB then FB - w elseif w > wmax then w - wmax else 0
			local miss = err * span
			local ratio = if wmax > 1e-6 then w / wmax else math.huge
			local cand = { a = a, Z = Z, W = W, w = w, FB = FB, smax = smax, wmax = wmax, miss = miss, ratio = ratio, t = t, k = k }
			if best == nil then
				best = cand
			else
				local better
				if cand.miss < 1 and best.miss < 1 then
					-- both make it: neutral while comfortable, else the most room
					local bn = best.k == 0 and best.ratio <= 0.75
					local cn = cand.k == 0 and cand.ratio <= 0.75
					if bn ~= cn then
						better = cn
					else
						better = cand.ratio < best.ratio
					end
				else
					better = cand.miss < best.miss
				end
				if better then
					best = cand
				end
			end
		end
		if not best then
			return nil, math.huge, math.huge, math.huge
		end
		-- the stick: along share a, side share s; the camera turned so the mix points along W
		local Wd = if best.w > 1e-6 then best.W / best.w else (S.flat(d.v) or d.heading)
		local w = math.clamp(best.w, best.FB, best.wmax)
		local s = math.sqrt(math.max(0, w * w - best.FB * best.FB)) / Fc.Track
		s = math.min(s, best.smax)
		local along = if best.a > 0 then best.FB else -best.FB
		local beta = math.atan2(s * Fc.Track, along)
		local look = rot(Wd, -beta)
		local perp = rot(look, math.pi / 2)
		local move = look * best.a + perp * s
		return { move = move, look = look }, best.miss, best.ratio, best.t
	end
	-- would the ring `cur` still be passed if it steered for `nxt` from now on? (a rollout of the real step)
	local function secured(d, cur, nxt, aimCur)
		local c = table.clone(d)
		local inp = planFor(c, nxt)
		local T = 0
		local prev = c.p
		while T < 5 do
			S.step(c, inp, 0.05)
			T += 0.05
			if math.floor(T / 0.05 + 0.5) % 4 == 0 then
				inp = planFor(c, nxt) or inp
			end
			local n = cur.cf.LookVector
			local da, db = (prev - cur.cf.Position):Dot(n), (c.p - cur.cf.Position):Dot(n)
			if da <= 0 and db > 0 then
				local s = if da == db then 0 else da / (da - db)
				local hit = prev + (c.p - prev) * s
				local at = S.ringCF(cur, SERVER0 + c.t - 0.05 * (1 - s)).Position
				if aimCur then
					at += aimCur
				end
				return (hit - at).Magnitude <= S.ringReach(cur) - margin
			end
			prev = c.p
			if c.phase ~= "fall" then
				return false
			end
		end
		return false
	end
	local function onLine(r)
		return r.branch == nil or r.branch == line
	end
	-- the free-fall targets after index i still ahead of d (not got, not given up, not passed, on the line)
	local function nextTargets(d, got, from)
		local out = {}
		for _, i in fallRings do
			if i >= (from or 1) and not got[i] and not skipped[i] and onLine(rings[i]) and (only == nil or only[i]) and not past(d, rings[i]) then
				table.insert(out, i)
			end
		end
		return out
	end
	-- THE CANOPY'S RINGS: the next gold ring it can still glide to (from its approach side)
	local function canopyTarget(s, got)
		if not canopyFirst then
			return nil
		end
		for i = canopyFirst, canopyLast do
			local r = rings[i]
			local before = -(s.p - r.cf.Position):Dot(r.cf.LookVector)
			local dR = flat(r.cf.Position - s.p).Magnitude
			if not got[i] and before > -5 and s.p.Y - r.cf.Position.Y > dR * (C.Down / C.Forward) * 0.8 - 12 then
				return i
			end
		end
		return nil
	end
	-- the canopy's controls for ring r from state s: aimed at a point before it on its way through, the glide matched by the
	-- speed-up (or the brake); too high to glide straight in: off the line by the angle whose closing slope matches, either
	-- side in turn (the landing's own way)
	local function canopyRing(s, r)
		local c = r.cf.Position
		local face = flat(r.cf.LookVector).Unit
		local before = -(s.p - c):Dot(face)
		local aim = if before > 20 then c - face * (before * 0.5) else c + face * 30
		local dist = math.max(flat(c - s.p).Magnitude, 1)
		local need = (s.p.Y - c.Y) / dist
		local up, down = slopeAt(stick), slopeAt(-stick)
		local steepest = math.max(up, down)
		local want = flat(aim - s.p).Unit
		local drive
		if need > steepest and before > 90 then
			local ang = math.acos(math.clamp(steepest / need, math.cos(math.rad(75)), 1))
			local sign = if math.floor(s.t / 4) % 2 == 0 then 1 else -1
			want = S.rotate(want, ang * sign)
			drive = if up >= down then stick else -stick
		elseif need <= slopeAt(0) then
			drive = 0 -- (the flattest it has)
		elseif need >= up then
			drive = if down > up then -stick else stick
		else
			local lo, hi = 0, stick
			for _ = 1, 20 do
				local mid = (lo + hi) / 2
				if slopeAt(mid) < need then
					lo = mid
				else
					hi = mid
				end
			end
			drive = hi
		end
		return { turn = math.clamp(S.signedAngle(s.heading, want) * 2.5, -1, 1) * stick, drive = drive }
	end
	-- where its canopy would cross ring idx's plane if it opened preT s from now (free fall with inpNow meanwhile): the offset
	-- from the ring's middle, "low" (it would come down under the ring first) or "high" (no crossing within 25 s)
	local function predictOpen(s0, inpNow, idx, preT)
		local c = table.clone(s0)
		local T = 0
		while T < preT - 1e-9 do
			local step = math.min(0.05, preT - T)
			S.step(c, inpNow, step)
			T += step
		end
		if c.phase ~= "fall" then
			return nil
		end
		S.open(c)
		local r = rings[idx]
		local n = r.cf.LookVector
		local centre = r.cf.Position
		local prev = c.p
		local past = {} -- (the rollout flies with the pilot's own lag: it steers on its state lag s ago)
		for _ = 1, 500 do
			table.insert(past, table.clone(c))
			local k = math.max(1, #past - math.floor(lag / 0.05 + 0.5))
			S.step(c, canopyRing(past[k], r), 0.05)
			local da, db = (prev - centre):Dot(n), (c.p - centre):Dot(n)
			if da <= 0 and db > 0 then
				local f = if da == db then 0 else da / (da - db)
				return (prev + (c.p - prev) * f) - centre
			end
			if c.p.Y < centre.Y - r.r - 10 or S.heightOver(c.p) <= 1 then
				return "low"
			end
			prev = c.p
		end
		return "high"
	end
	local mode = "in"
	return function(d, got)
		table.insert(hist, { t = d.t, d = table.clone(d) })
		while #hist > 400 do
			table.remove(hist, 1)
		end
		local seen = d
		if lag > 0 then
			seen = hist[1].d
			for k = #hist, 1, -1 do
				if hist[k].t <= d.t - lag then
					seen = hist[k].d
					break
				end
			end
		end
		if d.phase == "fall" then
			local list = nextTargets(seen, got)
			-- give up what even the best way misses by more than its reach
			while #list > 0 do
				local i = list[1]
				local aim = nil
				if missFirst and i == 1 then
					local nx = flat(rings[2].cf.Position - rings[1].cf.Position)
					aim = V3.new(-nx.Z, 0, nx.X).Unit * 120
				end
				local inp, miss = planFor(seen, rings[i], aim, force and force[i] or nil)
				if inp and (miss <= S.ringReach(rings[i]) + 10 or #list == 1) then
					-- look ahead: steer for the next one already when this one stays passed
					local j = list[2]
					if j and not aim and force == nil and secured(seen, rings[i], rings[j], nil) then
						local inp2 = planFor(seen, rings[j])
						if inp2 then
							return inp2, nil, i
						end
					end
					return inp, nil, i
				end
				skipped[i] = true
				table.remove(list, 1)
			end
			-- no ring left in free fall: toward the canopy's first ring's approach line; it OPENS when a rollout of its own
			-- canopy flight (from where it will be after its own lag) goes through that ring (or the canopy opens itself)
			if canopyFirst then
				-- (toward the point LEAD out on the ring's way in, as if it lay 100 under the ring: the planner then asks for a slow
				-- steady drift along that line while the body comes down, so it is MOVING the ring's way when the rollout says
				-- open: the canopy flies the way the body was going)
				local r = rings[canopyFirst]
				local face = flat(r.cf.LookVector).Unit
				local aimAt, aimY = r.cf.Position - face * LEAD, r.cf.Position.Y - 100
				local fake = { cf = CFrame.new(V3.new(aimAt.X, aimY, aimAt.Z)) * CFrame.Angles(-math.pi / 2, 0, 0), move = nil, r = 40 }
				local inp = planFor(seen, fake)
				if seen.p.Y <= (K.Canopy.OpenMaxY or 1400) then
					local off = predictOpen(seen, inp, canopyFirst, lag)
					if opts.debug and math.floor(seen.p.Y) % 15 == 0 then
						print(("  [pilot] seen y %.0f at (%.0f, %.0f): %s"):format(seen.p.Y, seen.p.X, seen.p.Z,
							if type(off) == "string" or off == nil then tostring(off) else ("%.0f off (%.0f, %.0f, %.0f)"):format(off.Magnitude, off.X, off.Y, off.Z)))
					end
					if off == "low" or (off ~= nil and off ~= "high" and off.Magnitude <= S.ringReach(r) - margin) then
						return inp, "open", nil
					end
				end
				return inp, nil, nil
			end
			if seen.p.Y <= OPEN_Y then
				return nil, "open", nil
			end
			return nil, nil, nil
		end
		-- THE CANOPY
		local ringIdx = canopyTarget(seen, got)
		if ringIdx then
			return canopyRing(seen, rings[ringIdx]), nil, ringIdx
		end
		local BULL = V3.new(K.Land.Islet.x, K.Land.Islet.top, K.Land.Islet.z)
		local to = flat(BULL - seen.p)
		local dist = math.max(to.Magnitude, 1)
		local h = S.heightOver(seen.p)
		local fwdB = C.Forward + (C.BrakeForward - C.Forward) * stick
		local steep = (C.Down + (C.BrakeDown - C.Down) * stick) / fwdB
		local plain = C.Down / C.Forward
		local rT = C.Forward / math.rad(C.Turn * stick)
		local need = h - 4
		local uCost = (1.5 * math.pi * rT + 2 * lag * C.Forward) * plain
		if mode == "in" and need > dist * steep * 3.5 + 12 then
			mode = "out"
		elseif mode == "out" and need - uCost <= dist * steep * 2.5 then
			mode = "in"
		end
		local want, drive
		if mode == "out" then
			want, drive = -to / dist, 0
		elseif need > dist * steep then
			local ang = math.acos(math.clamp(steep / (need / dist), math.cos(math.rad(75)), 1))
			local sign = if math.floor(seen.t / 4) % 2 == 0 then 1 else -1
			want, drive = S.rotate(to / dist, ang * sign), -1
		else
			want = to / dist
			drive = if h <= 7 then -1 else -math.clamp((need / dist - plain) / (steep - plain), 0, 1)
		end
		return { turn = math.clamp(S.signedAngle(seen.heading, want) * 2.5, -1, 1) * stick, drive = drive * stick }, nil, nil
	end, skipped
end

return P
