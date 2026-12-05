--!strict
-- Lib/Activity/Golf (contract G2): CAR GOLF's judge. Judges shape: see Lib/Activity/Trial. The ball is each player's own:
-- their client simulates it (Shared/ActivityKinds/Golf) and reports; the server keeps the score and checks every report
-- against its own view of the car:
--   start   the car on hole 1's tee (within 24, under 12 over it, slower than 30)
--   stroke  { hole, at = the ball where it was struck, t }: this hole, after the last stroke by Touch s, the ball inside the
--           hole's area (+ 20), the car within Reach of the ball at that moment (the run's own sample history), not before the
--           hole began. A stroke counts once; MaxStrokes on one hole ends it at MaxStrokes + 1.
--   out     { hole, t }: the ball left the area: OutPenalty strokes (the client puts the ball back on its last spot)
--   holed   { hole, at, t }: at (the ball's centre) in the cup (Rules.golfInCup: within its half + 2, the ball's foot under
--           the green's top by Holed.Below), 1+ strokes, and not faster than the ball could have rolled from the last
--           stroke's spot (BallSpeed)
--   left    the car 600+ from every hole for 20 s, or 15 minutes: the round ends unpaid
local Golf = {}

local function v3(t: any): Vector3
	return if typeof(t) == "Vector3" then t else Vector3.new(t[1], t[2], t[3])
end

function Golf.start(_ctx: any, _player: Player, row: any, s: any): any?
	local tee = v3(row.holes[1].tee)
	local flat = Vector3.new(s.pos.X - tee.X, 0, s.pos.Z - tee.Z).Magnitude
	if flat > 24 or math.abs(s.pos.Y - tee.Y) > 12 or s.speed > 30 then
		return nil
	end
	return { row = row, t0 = s.t, hole = 1, holeT = s.t, strokes = table.create(#row.holes, 0), done = {}, last = nil, leftSince = nil, outFor = {} }
end

local function nextHole(ctx: any, run: any, s: any): any?
	run.done[run.hole] = run.strokes[run.hole]
	if run.hole >= #run.row.holes then
		local total = 0
		for _, n in run.done do
			total += n
		end
		return { ok = true, strokes = total, holes = table.clone(run.done) }
	end
	run.hole += 1
	run.holeT = s.t
	run.last = nil
	local h = run.row.holes[run.hole]
	ctx.event(run, "hole", { hole = run.hole, par = h.par, tee = h.tee, scores = table.clone(run.done) })
	return nil
end

function Golf.sample(_ctx: any, run: any, s: any): any?
	if s.t - run.t0 > 900 then
		return { ok = false, why = "time" }
	end
	local near = false
	for _, h in run.row.holes do
		local c = v3(h.cup.c)
		if Vector3.new(s.pos.X - c.X, 0, s.pos.Z - c.Z).Magnitude < 600 then
			near = true
		end
	end
	if not near then
		run.leftSince = run.leftSince or s.t
		if s.t - run.leftSince > 20 then
			return { ok = false, why = "left" }
		end
	else
		run.leftSince = nil
	end
	return nil
end

function Golf.report(ctx: any, run: any, what: string, data: any, s: any): any?
	local K = ctx.K.golf
	if type(data) ~= "table" or data.hole ~= run.hole then
		return nil
	end
	local h = run.row.holes[run.hole]
	local now = s.t
	local t = tonumber(data.t) or now
	if t > now + 0.5 or t < now - 3 or t < run.holeT - 0.5 then
		return nil
	end
	if what == "stroke" then
		local at = if typeof(data.at) == "Vector3" then data.at else nil
		if not at or not ctx.Rules.inPoly(h.area, at.X, at.Z, 20) then
			return nil
		end
		if run.last and t - run.last.t < K.Touch then
			return nil
		end
		local car = ctx.carAt(run, t)
		if not car or (car - at).Magnitude > K.Reach then
			return nil
		end
		run.strokes[run.hole] += 1
		run.last = { t = t, at = at }
		ctx.event(run, "stroke", { hole = run.hole, n = run.strokes[run.hole] })
		if run.strokes[run.hole] >= K.MaxStrokes then
			run.strokes[run.hole] = K.MaxStrokes + 1
			return nextHole(ctx, run, s)
		end
	elseif what == "out" then
		if run.last and not run.outFor[run.last] then
			-- (one penalty per stroke: the client puts the ball back once for each)
			run.outFor[run.last] = true
			run.strokes[run.hole] += K.OutPenalty
			ctx.event(run, "stroke", { hole = run.hole, n = run.strokes[run.hole], out = true })
			if run.strokes[run.hole] >= K.MaxStrokes then
				run.strokes[run.hole] = K.MaxStrokes + 1
				return nextHole(ctx, run, s)
			end
		end
	elseif what == "holed" then
		local at = if typeof(data.at) == "Vector3" then data.at else nil
		if not at or not run.last or run.strokes[run.hole] < 1 then
			return nil
		end
		local c = v3(h.cup.c)
		if not ctx.Rules.golfInCup(run.row, h, at, 2) then
			return nil
		end
		if (t - run.last.t) * K.BallSpeed < Vector3.new(c.X - run.last.at.X, 0, c.Z - run.last.at.Z).Magnitude - h.cup.half then
			return nil -- faster than a ball rolls
		end
		ctx.event(run, "holed", { hole = run.hole, n = run.strokes[run.hole], par = h.par })
		return nextHole(ctx, run, s)
	end
	return nil
end

return Golf
