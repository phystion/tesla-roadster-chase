--!strict
-- RaceReferee (server agent, races local copy 2026-11-06): the race rules as maths, no instances, no side effects.
-- RaceFlow samples each racer's chassis (RaceConfig.Referee.Hz) and asks this module what happened between two samples.
--
-- Checkpoints (TrackKit.resolve(track).cps, one lap in order; cf = road surface centre, LookVector = travel): a checkpoint
-- counts when the car moved forward (along LookVector) between two samples and TrackKit.crossedGate says it went through the
-- gate (one copy of the gate maths; Referee.crosses below is only the fallback without a TrackKit), and only the racer's NEXT
-- checkpoint counts (no counting one twice). Going through one of the next RaceConfig.Referee.SkipAhead checkpoints instead
-- (the due one missed) is a "skip": RaceFlow sends the racer back to the last checkpoint passed. So is going forward through
-- the due checkpoint's own plane outside its box, near it (Referee.missed: round it, over it; at once, 2026-11-06). Catch boxes: TrackKit.inCatch (box centred on cf). The box reaches Referee.BoxBelow under cf and size.Y above it. Laps: passing
-- the last checkpoint ends a lap (circuit: the start / finish line, the grid sits just behind it, so the first crossing at
-- GO is not the next checkpoint and counts nothing) or the race (sprint).
-- Positions: finishers by finishing time, then by progress (lap, next checkpoint), then by distance to the next checkpoint;
-- DNF / left last.

local RaceFolder = game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Race")
local RaceConfig = require(RaceFolder:WaitForChild("RaceConfig"))
local RoutePaths = require(RaceFolder:WaitForChild("RoutePaths")) -- ground tracks' route lines (pure data)

local Referee = {}

local function axis(v: Vector3, i: number): number
	return if i == 1 then v.X elseif i == 2 then v.Y else v.Z
end

-- Does the segment a -> b cross the checkpoint box (cf, size) going forward along cf.LookVector?
function Referee.crosses(a: Vector3, b: Vector3, cf: CFrame, size: Vector3): boolean
	local d = b - a
	if d:Dot(cf.LookVector) <= 0 then
		return false
	end
	local la, lb = cf:PointToObjectSpace(a), cf:PointToObjectSpace(b)
	local below = RaceConfig.Referee.BoxBelow
	local mn = Vector3.new(-size.X / 2, -below, -size.Z / 2)
	local mx = Vector3.new(size.X / 2, size.Y, size.Z / 2)
	local dl = lb - la
	local t0, t1 = 0, 1
	for i = 1, 3 do
		local s, e, lo, hi = axis(la, i), axis(dl, i), axis(mn, i), axis(mx, i)
		if math.abs(e) < 1e-9 then
			if s < lo or s > hi then
				return false
			end
		else
			local ta, tb = (lo - s) / e, (hi - s) / e
			if ta > tb then
				ta, tb = tb, ta
			end
			t0, t1 = math.max(t0, ta), math.min(t1, tb)
			if t0 > t1 then
				return false
			end
		end
	end
	return true
end

-- Is p inside one of the track's catch boxes (each centred on its cf: TrackKit's convention, pad top - 6 .. + 22)?
-- kit = TrackKit (its inCatch is used when it has one).
function Referee.inCatch(res: any, p: Vector3, kit: any?): boolean
	if kit and kit.inCatch then
		return kit.inCatch(res, p) == true
	end
	for _, c in res.catch or {} do
		local l = c.cf:PointToObjectSpace(p)
		local h = c.size / 2
		if math.abs(l.X) <= h.X and math.abs(l.Y) <= h.Y and math.abs(l.Z) <= h.Z then
			return true
		end
	end
	return false
end

-- Did a car going a -> b pass checkpoint cp (forward only)? TrackKit.crossedGate when the kit has it.
function Referee.passes(cp: any, a: Vector3, b: Vector3, kit: any?): boolean
	if (b - a):Dot(cp.cf.LookVector) <= 0 then
		return false
	end
	if kit and kit.crossedGate then
		return kit.crossedGate(cp, a, b) == true
	end
	return Referee.crosses(a, b, cp.cf, cp.size or RaceConfig.Referee.DefaultSize)
end

-- Is p inside a bounds box { min, max } grown by margin?
function Referee.inBounds(p: Vector3, bounds: any, margin: number): boolean
	if type(bounds) ~= "table" or typeof(bounds.min) ~= "Vector3" or typeof(bounds.max) ~= "Vector3" then
		return true
	end
	local mn, mx = bounds.min, bounds.max
	return p.X >= mn.X - margin and p.X <= mx.X + margin and p.Y >= mn.Y - margin and p.Y <= mx.Y + margin
		and p.Z >= mn.Z - margin and p.Z <= mx.Z + margin
end

-- The killY of a resolved track: its own, else (sky) Respawn.KillYBelow under its bounds, else nil (ground: VehicleService's
-- own world checks route to the race).
function Referee.killY(res: any): number?
	if type(res.killY) == "number" then
		return res.killY
	end
	if res.kind == "Sky" and type(res.bounds) == "table" and typeof(res.bounds.min) == "Vector3" then
		return res.bounds.min.Y - RaceConfig.Respawn.KillYBelow
	end
	return nil
end

-- Where along a -> b (0..1) the segment crosses cp's plane going forward (local Z from > 0 to <= 0 in cp.cf space, as in
-- TrackKit.crossedGate); 1 when it doesn't cross it (it ended inside the box, or the fallback maths counted it).
function Referee.crossFrac(cp: any, a: Vector3, b: Vector3): number
	local la, lb = cp.cf:PointToObjectSpace(a), cp.cf:PointToObjectSpace(b)
	if la.Z > 0 and lb.Z <= 0 then
		return math.clamp(la.Z / (la.Z - lb.Z), 0, 1)
	end
	return 1
end

-- Did a car going a -> b miss checkpoint cp: forward through its plane (local Z from > 0 to <= 0, as TrackKit.crossedGate)
-- at a point outside its box by more than Miss.Margin, but within Miss.Side beside it / Miss.Above over it / Miss.Below under
-- it (RaceConfig.Referee.Miss; the box: local X within +-size.X/2, local Y from -BoxBelow to size.Y). A crossing farther away
-- is another part of the track, not this gate.
function Referee.missed(cp: any, a: Vector3, b: Vector3): boolean
	local M = RaceConfig.Referee.Miss
	if type(M) ~= "table" or (b - a):Dot(cp.cf.LookVector) <= 0 then
		return false
	end
	local la, lb = cp.cf:PointToObjectSpace(a), cp.cf:PointToObjectSpace(b)
	if not (la.Z > 0 and lb.Z <= 0) then
		return false
	end
	local p = la:Lerp(lb, la.Z / (la.Z - lb.Z))
	local size = cp.size or RaceConfig.Referee.DefaultSize
	local hx, top, bottom = size.X / 2, size.Y, -RaceConfig.Referee.BoxBelow
	local x = math.abs(p.X)
	if x <= hx + M.Margin and p.Y <= top + M.Margin and p.Y >= bottom - M.Margin then
		return false -- through the box (or on its edge): the gate's own maths decides
	end
	return x <= hx + M.Side and p.Y <= top + M.Above and p.Y >= bottom - M.Below
end

-- The checkpoints after the one a racer has due, in race order (laps wrap only while laps remain, never past the finish),
-- at most RaceConfig.Referee.SkipAhead of them: { { index, lap } }. At the start of a circuit (nothing passed yet) the
-- start / finish line is left out: the grid sits just behind it, so every car crosses it at GO.
function Referee.ahead(res: any, r: any): { any }
	local out = {}
	local n, laps = #res.cps, res.laps or 1
	local index, lap = r.next, r.lap
	for _ = 1, RaceConfig.Referee.SkipAhead do
		if index >= n then
			if lap >= laps then
				break
			end
			index, lap = 1, lap + 1
		else
			index += 1
		end
		if not (index == n and lap == 1 and (r.lastCp or 0) == 0 and laps > 1) then
			table.insert(out, { index = index, lap = lap })
		end
	end
	return out
end

-- A racer's progress: r.lap (1-based), r.next (next checkpoint index, 1-based), r.lastCp (0 = none yet this race).
-- Advances r over the segment a -> b. Returns a list of { kind = "cp", index, lap } and at most one { kind = "lap" } or
-- { kind = "finish", k } (k = where along a -> b the finish plane was crossed, for the finish time). Never more than one
-- checkpoint per call past what the segment really crosses. A segment that counts nothing but goes through one of the
-- next checkpoints after the due one (Referee.ahead) returns { { kind = "skip", missed = r.next, hit = index } }, and one
-- that goes through the due one's plane outside its box (Referee.missed) { { kind = "skip", missed = r.next, how = "miss" } }:
-- the racer is sent back (RaceFlow), r is not changed.
function Referee.advance(res: any, r: any, a: Vector3, b: Vector3, kit: any?): { any }
	local out = {}
	local cps = res.cps
	local n = #cps
	if n == 0 or r.done then
		return out
	end
	if (b - a).Magnitude > RaceConfig.Referee.JumpSkip then
		return out -- a teleport: the segment counts nothing
	end
	for _ = 1, 3 do
		local cp = cps[r.next]
		-- The finish never counts while the car is still in front of the line itself (main, 2026-11-06): a gate's box
		-- reaches Depth / 2 in front of its plane, and counting a sample inside the box there stopped the clock up to ~5
		-- studs early (crossFrac = 1), unfair on the best-time boards. It counts on the sample that is on or past the
		-- plane: exact when the segment crosses it, else (entered the box past the line) at that sample, never early.
		local early = cp ~= nil and r.next >= n and r.lap >= (res.laps or 1) and cp.cf:PointToObjectSpace(b).Z > 0
		if not cp or early or not Referee.passes(cp, a, b, kit) then
			if #out == 0 then
				for _, x in Referee.ahead(res, r) do
					local later = cps[x.index]
					if later and Referee.passes(later, a, b, kit) then
						return { { kind = "skip", missed = r.next, hit = x.index, lap = x.lap } }
					end
				end
				-- the due one missed right there (user, 2026-11-06: "if lets say you miss a checkpoint instantly teleport
				-- back too"): through its plane beside / over / under its box. Only on a segment that counted nothing: a
				-- gate that just became due is never judged on the segment that passed the one before it.
				if cp and not early and Referee.missed(cp, a, b) then
					return { { kind = "skip", missed = r.next, how = "miss", lap = r.lap } }
				end
			end
			break
		end
		local index = r.next
		r.lastCp = index
		table.insert(out, { kind = "cp", index = index, lap = r.lap })
		if index >= n then
			if r.lap >= (res.laps or 1) then
				r.done = true
				table.insert(out, { kind = "finish", k = Referee.crossFrac(cp, a, b) })
				break
			end
			r.lap += 1
			r.next = 1
			table.insert(out, { kind = "lap", lap = r.lap })
		else
			r.next = index + 1
		end
	end
	return out
end

-- The stuck rule (RaceConfig.Stuck): r.stillPos / r.stillAt = where the car was and since when. true = it has stayed within
-- Move studs of there for Time s (RaceFlow then sends it back unless that is where it would go back to anyway).
function Referee.stuck(r: any, pos: Vector3, now: number): boolean
	local S = RaceConfig.Stuck
	if type(S) ~= "table" then
		return false
	end
	if r.stillPos == nil or r.stillAt == nil or (pos - r.stillPos).Magnitude > S.Move then
		r.stillPos, r.stillAt = pos, now
		return false
	end
	return now - r.stillAt >= S.Time
end

-- How far along: checkpoints passed in the whole race.
function Referee.passed(res: any, r: any): number
	return (r.lap - 1) * #res.cps + (r.next - 1)
end

-- Orders racers (array of r): finished by time, then racing by progress / distance to the next checkpoint (r.dist, set by
-- the caller from the last sample), then DNF / left. Writes r.pos (1-based) and returns the ordered array.
function Referee.rank(res: any, list: { any }): { any }
	local function group(r: any): number
		if r.finishTime then
			return 1
		elseif r.dnf or r.left then
			return 3
		end
		return 2
	end
	local sorted = table.clone(list)
	table.sort(sorted, function(x: any, y: any): boolean
		local gx, gy = group(x), group(y)
		if gx ~= gy then
			return gx < gy
		end
		if gx == 1 then
			if x.finishTime ~= y.finishTime then
				return x.finishTime < y.finishTime
			end
			return x.slot < y.slot
		end
		local px, py = Referee.passed(res, x), Referee.passed(res, y)
		if px ~= py then
			return px > py
		end
		local dx, dy = x.dist or math.huge, y.dist or math.huge
		if dx ~= dy then
			return dx < dy
		end
		return x.slot < y.slot
	end)
	for i, r in sorted do
		r.pos = i
	end
	return sorted
end

-- Ground CFrame a racer goes back to: the last checkpoint's respawn, or the grid slot before the first. A respawn that isn't
-- upright (a gate at a loop top or on a wall ride, if a track ever puts one there) is skipped for the one before it: a car
-- placed upside down at a standstill would just drop. (All 15 tracks' respawns are upright on 2026-11-06.)
function Referee.respawnPoint(res: any, r: any): CFrame
	local i = if r.lastCp then r.lastCp else 0
	while i > 0 do
		local cp = res.cps[i]
		local cf = cp and (cp.respawn or (cp.cf * CFrame.new(0, 0, -14)))
		if cf and cf.UpVector.Y >= 0.7 then
			return cf
		end
		i -= 1
	end
	return res.grid[r.slot] or res.grid[1]
end

---------------------------------------------------------------------------------------------------------------------------
-- Off the route (main session, 2026-11-06; user: "for races as soon as someone veers off of path either by falling or driving
-- somewhere else have the players screen fade black and fade back to correct position"). RaceConfig.OffRoute has the numbers.
---------------------------------------------------------------------------------------------------------------------------

-- The route a track's racers must stay near: sky = the road spine's stations (p on the road surface centre, r = right,
-- u = surface normal, w = width, q = "road" | "air" | "loop" for the span ending there); ground = the route line from
-- Race/RoutePaths. kit = TrackKit (its internal() gives the spine). nil = no route known: nothing is checked.
function Referee.route(track: any, kit: any?): any?
	if type(track) ~= "table" then
		return nil
	end
	if track.road then
		if not (kit and kit.internal) then
			return nil
		end
		local ok, I = pcall(kit.internal, track)
		local sp = ok and type(I) == "table" and I.sp or nil
		if not sp or type(sp.stations) ~= "table" or #sp.stations < 2 then
			return nil
		end
		local pts = {}
		for i, st in sp.stations do
			pts[i] = { p = st.p, r = st.r, u = st.u, w = st.w or sp.width or 40, q = st.q or "road" }
		end
		return { kind = "Sky", pts = pts, closed = sp.closed == true }
	end
	local rp = RoutePaths[track.id]
	if type(rp) ~= "table" or type(rp.pts) ~= "table" or #rp.pts < 2 then
		return nil
	end
	return { kind = "Ground", pts = rp.pts, closed = rp.closed == true }
end

-- the nearest point of the sky spine to pos: (distance, station index of the span's start, fraction along it)
local function nearSpine(route: any, pos: Vector3, i0: number?, window: number?): (number, number, number)
	local pts = route.pts
	local n = #pts
	local last = if route.closed then n else n - 1
	local best, bi, bk = math.huge, 1, 0
	local function span(i: number)
		local j = if i < n then i + 1 else 1
		local a, b = pts[i].p, pts[j].p
		local ab = b - a
		local l2 = ab:Dot(ab)
		local k = if l2 > 1e-6 then math.clamp((pos - a):Dot(ab) / l2, 0, 1) else 0
		local d = (pos - (a + ab * k)).Magnitude
		if d < best then
			best, bi, bk = d, i, k
		end
	end
	if i0 and window then
		for o = -window, window do
			local i = i0 + o
			if route.closed then
				i = (i - 1) % n + 1
			elseif i < 1 or i > last then
				continue
			end
			span(i)
		end
	else
		for i = 1, last do
			span(i)
		end
	end
	return best, bi, bk
end

-- Where pos is against the route: nil (on it) | "fall" (dropped off: go at once) | "wide" (outside the corridor).
-- r.routeIdx (sky) remembers the racer's span between calls.
function Referee.routeCheck(route: any, r: any, pos: Vector3): string?
	local O = RaceConfig.OffRoute
	local pts = route.pts
	local n = #pts
	if route.kind == "Sky" then
		local d, i, k = nearSpine(route, pos, r.routeIdx, O.Window)
		if r.routeIdx == nil or d > O.Lost then
			d, i, k = nearSpine(route, pos, nil, nil)
		end
		r.routeIdx = i
		local a, b = pts[i], pts[if i < n then i + 1 else 1]
		local q = b.q -- the span's kind is its end station's
		local here = a.p:Lerp(b.p, k)
		local off = pos - here
		local w = a.w + (b.w - a.w) * k
		if q == "loop" then
			return if d > w / 2 + O.SkySide + 40 then "wide" else nil -- riding a loop: only a car far from it is off
		end
		local up = a.u:Lerp(b.u, k)
		up = if up.Magnitude > 1e-6 then up.Unit else Vector3.yAxis
		local right = a.r:Lerp(b.r, k)
		right = if right.Magnitude > 1e-6 then right.Unit else Vector3.xAxis
		if off:Dot(up) < -(if q == "air" then O.SkyAirBelow else O.SkyBelow) then
			return "fall"
		end
		if math.abs(off:Dot(right)) > w / 2 + O.SkySide then
			return "wide"
		end
		return nil
	end
	-- ground: flat distance to the route line, and the height against the lower end of that segment
	local last = if route.closed then n else n - 1
	local best, lowY = math.huge, 0
	local px, pz = pos.X, pos.Z
	for i = 1, last do
		local a, b = pts[i], pts[if i < n then i + 1 else 1]
		local abx, abz = b.X - a.X, b.Z - a.Z
		local l2 = abx * abx + abz * abz
		local k = if l2 > 1e-6 then math.clamp(((px - a.X) * abx + (pz - a.Z) * abz) / l2, 0, 1) else 0
		local dx, dz = px - (a.X + abx * k), pz - (a.Z + abz * k)
		local d = math.sqrt(dx * dx + dz * dz)
		if d < best then
			best, lowY = d, math.min(a.Y, b.Y)
		end
	end
	if best > O.GroundSide then
		return "wide"
	end
	if pos.Y < lowY - O.GroundBelow then
		return "fall"
	end
	return nil
end

-- The off-route rule with its grace: returns "fall" / "off" when the racer should go back now, else nil. It starts once
-- the racer has been on the route (r.joined): some city grids sit on a verge beside the route line (CityCoast, CityPark,
-- CityRing: up to ~100 studs off it), and the drive from there onto the route mustn't count as leaving it.
function Referee.offPath(route: any, r: any, pos: Vector3, now: number): string?
	local why = Referee.routeCheck(route, r, pos)
	if not r.joined then
		if why == nil then
			r.joined = true
		end
		r.offSince = nil
		return nil
	end
	if why == "fall" then
		r.offSince = nil
		return "fall"
	elseif why == "wide" then
		r.offSince = r.offSince or now
		if now - r.offSince >= RaceConfig.OffRoute.Grace then
			r.offSince = nil
			return "off"
		end
		return nil
	end
	r.offSince = nil
	return nil
end

-- A racer who has finished (or is DNF in the results) and drops off a SKY road: true = send them back (2026-11-06: the
-- catch pads under the sky tracks are gone, user "Remove them"; without this a finished racer would fall to killY, ~100
-- studs under the lowest road, before anything caught them). Only the fall, never "wide": a finished racer may drive where
-- they like. Ground routes: nothing (no drop to fall into; under an overpass beside the route would read as a fall).
function Referee.fellOff(route: any, r: any, pos: Vector3): boolean
	if not route or route.kind ~= "Sky" then
		return false
	end
	return Referee.routeCheck(route, r, pos) == "fall"
end

return Referee
