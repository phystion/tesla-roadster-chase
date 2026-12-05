--!nocheck
-- tools/v2_flights.luau (contract V2, 2026-11-23; Lune): autopilots that fly the staged Shared/Skydive rules the way a
-- player would (the move control and a camera way for the free fall, the stick for the canopy, the switch), judged every
-- 0.1 s by the same pure tests the server uses (Skydive.plausibleStep / sinking / crossed). Used by tools/v2_skydive_sim.luau
-- (the checks) and tools/v2_dump.luau (the picture's traces). Pure Lua over the rules: no service, no engine.
local F = {}

-- fly one dive. S = Skydive, K = SkydiveConfig, V3 = Vector3. plan = {
--   pad      launch pad index (the dive starts at the ascent's end: the apex, the end's velocity), or
--   start    { pos, vel } (the old bail-out)
--   hz       steps a second (60)
--   pilot    function(d, st) -> input, switch?    switch = "open" | "cut" (asked; the rules decide)
--   judgeHz  10
--   maxT     s (default K.Judge.MaxTime)
-- } -> result { trace = { {t, x, y, z, phase} every 0.25 s }, rings = { index ... } (the judge's), got = set, strikes (the
--   worst run of bad samples), bad = { why ... }, landed = "islet" | "sea" | nil, pos, t, opens, cuts, refusedCut, maxFlat,
--   maxSink, minSink (canopy) }
function F.fly(S, K, V3, plan)
	local hz = plan.hz or 60
	local dt = 1 / hz
	local pos, vel
	if plan.pad then
		pos, vel = S.ascent(plan.pad, K.Launch.Time, nil)
	else
		pos, vel = plan.start.pos, plan.start.vel
	end
	local d = S.newDive(pos, vel, plan.look or vel, plan.pad ~= nil)
	local carry, carryAt = V3.new(vel.X, 0, vel.Z).Magnitude, 0
	local launch = vel.Magnitude
	local res = {
		trace = {}, rings = {}, got = {}, strikes = 0, bad = {}, landed = nil, opens = 0, cuts = 0, refusedCut = 0, refusedOpen = 0,
		maxFlat = 0, maxSink = 0, autoOpened = false, boosts = 0, miss = {},
	}
	local st = { got = res.got, t = 0 }
	local prevJ, prevJT = d.p, 0
	local samples = { { t = 0, y = d.p.Y } }
	local run = 0
	local lastRing: number? = nil
	local nextJudge = 1 / (plan.judgeHz or 10)
	local nextTrace = 0
	local maxT = plan.maxT or K.Judge.MaxTime
	local clientGot = {}
	while d.t < maxT do
		if d.t >= nextTrace then
			table.insert(res.trace, { d.t, d.p.X, d.p.Y, d.p.Z, d.phase })
			nextTrace += 0.25
		end
		local input, switch = plan.pilot(d, st)
		if switch == "open" then
			if S.canOpen(d) then
				S.open(d)
				res.opens += 1
			else
				res.refusedOpen += 1
			end
		elseif switch == "cut" then
			if S.canCut(d) then
				S.cut(d)
				res.cuts += 1
				carry, carryAt = S.cutCarry(), d.t
			else
				res.refusedCut += 1
			end
		end
		local was = d.phase
		local before = d.p
		S.step(d, input, dt)
		if was == "fall" and d.phase == "canopy" and switch ~= "open" then
			res.autoOpened = true
		end
		st.t = d.t
		-- the client's own ring passes boost at once in the sim's "instant" mode; by default the boost waits for the judge
		-- (as the real client waits for the server's word)
		if plan.instantBoost then
			for _, i in S.crossed(before, d.p, clientGot) do
				clientGot[i] = true
				S.boost(d)
				res.boosts += 1
			end
		end
		for i, ring in S.rings() do
			local n, c = ring.cf.LookVector, ring.cf.Position
			local da, db = (before - c):Dot(n), (d.p - c):Dot(n)
			if (da > 0) ~= (db > 0) and res.miss[i] == nil then
				local hit = before + (d.p - before) * (da / (da - db))
				res.miss[i] = (hit - c).Magnitude
			end
		end
		local fv = V3.new(d.v.X, 0, d.v.Z).Magnitude
		res.maxFlat = math.max(res.maxFlat, fv)
		res.maxSink = math.max(res.maxSink, -d.v.Y)
		-- the judge, 10 times a second, exactly as SkydiveService's
		if d.t >= nextJudge then
			nextJudge += 1 / (plan.judgeHz or 10)
			local jdt = d.t - prevJT
			local ok, why = S.plausibleStep(prevJ, d.p, jdt, d.t, carry, launch, if lastRing then d.t - lastRing else nil, d.t - carryAt)
			if ok then
				for _, i in S.crossed(prevJ, d.p, res.got) do
					res.got[i] = true
					table.insert(res.rings, i)
					lastRing = d.t
					if not plan.instantBoost then
						S.boost(d)
						res.boosts += 1
					end
				end
			end
			table.insert(samples, { t = d.t, y = d.p.Y })
			while #samples > 2 and d.t - samples[1].t > K.Judge.Window + 0.5 do
				table.remove(samples, 1)
			end
			if not ok or not S.sinking(samples, d.t, 0) then
				run += 1
				table.insert(res.bad, ("%s at t %.1f (%s, flat %.0f, vy %.0f)"):format(why or "hover", d.t, d.phase, fv, d.v.Y))
			else
				run = 0
			end
			res.strikes = math.max(res.strikes, run)
			prevJ, prevJT = d.p, d.t
			if not S.inArea(d.p) then
				res.landed = "area"
				break
			end
		end
		local where = S.classify(d.p, nil)
		if where then
			res.landed = where
			break
		end
	end
	table.insert(res.trace, { d.t, d.p.X, d.p.Y, d.p.Z, d.phase })
	res.pos, res.t, res.dive = d.p, d.t, d
	return res
end

local function flatOf(V3, v)
	return V3.new(v.X, 0, v.Z)
end

-- free fall toward a point in the air (a flat ring's centre): the move that puts the body over it as it reaches its height.
-- Returns the input. flareOk = may it flare to gain flat reach.
function F.fallTo(S, K, V3, d, target, flareOk)
	local to = flatOf(V3, target - d.p)
	local dist = to.Magnitude
	local sink = math.max(-d.v.Y, 20)
	local tgo = math.max((d.p.Y - target.Y) / sink, 0.05)
	-- what the carried and boosted speed will still move it (they die away) is taken off the way to go
	local drift = d.coast * (K.Fall.TauCoast * (1 - math.exp(-tgo / K.Fall.TauCoast))) + d.boost * (K.Rings.Boost.FallTau * (1 - math.exp(-tgo / K.Rings.Boost.FallTau)))
	local need = to - drift
	local nd = need.Magnitude
	if nd < 1e-3 then
		return { move = V3.new(0, 0, 0), look = d.heading }
	end
	local u = need / nd
	local speed = nd / tgo
	local look = V3.new(-u.Z, 0, u.X) -- the camera turned so the way to go is "sideways": a pure track
	local side = math.clamp(speed / K.Fall.Track, 0, 1)
	local along = 0
	if flareOk and speed > K.Fall.Track * 0.85 then
		-- the furthest flat reach for a drop: a part flare with the track (side sqrt(1 - f^2), sink 1 - 0.45 f: best near f 0.45)
		along = -0.45
		side = math.sqrt(1 - along * along)
	end
	return { move = u * side + look * along, look = look }
end

-- under the canopy toward a point: turn onto it and fly the glide that arrives at its height (plain 8.9 : 1 .. sped up
-- 5 : 1); far too high for that = hold a circle on the speed-up; the last studs over the surface = the flare
function F.canopyTo(S, K, V3, d, target, final)
	local to = flatOf(V3, target - d.p)
	local dist = math.max(to.Magnitude, 1)
	local ang = S.signedAngle(d.heading, to.Unit)
	local turn = math.clamp(ang * 2.5, -1, 1)
	local high = d.p.Y - target.Y
	local C = K.Canopy
	local plain, fast = C.Down / C.Forward, C.SpeedDown / C.SpeedForward
	local slope = high / dist
	local drive = math.clamp((slope - plain) / (fast - plain), 0, 1)
	if slope > fast * 1.25 and high > 30 then
		turn = 1
		drive = 1
	end
	if final and S.heightOver(d.p) <= 7 then
		drive = -1
	end
	return { turn = turn, drive = drive }
end

-- A pilot down a course: `fall` = what to fall through in order (a ring's index, or a point in the air to fall past), the
-- canopy opened at openY, then `canopy` rings flown through, then the islet's bull's-eye and the flare.
function F.course(S, K, V3, fall, openY, canopy, flare)
	local rings = S.rings()
	local fi, ci = 1, 1
	local bull = V3.new(K.Land.Islet.x, K.Land.Islet.top, K.Land.Islet.z)
	local function point(e)
		return if type(e) == "number" then rings[e].pos else e
	end
	return function(d, st)
		if d.phase == "fall" then
			while fall[fi] and ((type(fall[fi]) == "number" and st.got[fall[fi]]) or d.p.Y < point(fall[fi]).Y - 6) do
				fi += 1
			end
			if fall[fi] then
				return F.fallTo(S, K, V3, d, point(fall[fi]), flare)
			end
			if d.p.Y <= openY then
				return nil, "open"
			end
			local aim = if canopy[1] then rings[canopy[1]].pos - rings[canopy[1]].cf.LookVector * 260 else bull
			return F.fallTo(S, K, V3, d, V3.new(aim.X, openY, aim.Z), false)
		end
		while canopy[ci] and (st.got[canopy[ci]] or d.p.Y < rings[canopy[ci]].pos.Y - 30) do
			ci += 1
		end
		if canopy[ci] then
			return F.canopyTo(S, K, V3, d, rings[canopy[ci]].pos, false)
		end
		return F.canopyTo(S, K, V3, d, bull, true)
	end
end

-- every free-fall ring in order, each stack entered through a lead-in point on its row's line (so the body is already
-- tracking along the row as it falls through the first ring, and each boost pushes it on to the next)
function F.chain(S, K, V3)
	local rings = S.rings()
	local out = {}
	local i = 1
	while rings[i] and rings[i + 2] and rings[i].stack == rings[i + 2].stack and math.abs(rings[i].cf.LookVector.Y) > 0.9 do
		local a, b = rings[i].pos, rings[i + 1].pos
		local row = flatOf(V3, b - a).Unit
		table.insert(out, V3.new(a.X, a.Y + 80, a.Z) - row * 75)
		table.insert(out, i)
		table.insert(out, i + 1)
		table.insert(out, i + 2)
		i += 3
	end
	return out
end

return F
