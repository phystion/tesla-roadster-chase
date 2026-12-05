--!strict
-- Lib/Activity/Trial (contract G2): the TIME TRIAL judge (the mini tracks, the sky climb, the holo run, the mag roll).
-- Every judge has the same shape (Services/ActivityService calls it): start(ctx, player, row, s) -> run? when the car's
-- sample s begins a run here; sample(ctx, run, s) -> result? when the run ends ({ ok, why?, ... }); report(ctx, run, what,
-- data) for a client's report (none here). s = { pos, prev, t, tPrev, up, speed, vel }.
-- The gates are the race referee's (Lib/RaceReferee.advance: forward through a gate's box, in order; one of the next two
-- instead = the due one missed; through the due one's plane beside its box = missed; a jump over JumpSkip = counts nothing),
-- fed with the row's gates as its checkpoints. A circuit starts and ends on its last gate (the start / finish arch); a
-- sprint starts at its own start gate. Off the route (Rules.route farther than the row's routeHalf for 0.4 s), a fall (14
-- under the route's line), MaxTime, a missed gate or the mag roll's roll not done: the run ends, nothing paid.
local Trial = {}

local resCache: { [any]: any } = {}

local function res(row: any, Rules: any): any
	local r = resCache[row]
	if r then
		return r
	end
	local cps = {}
	for i, g in row.cps do
		cps[i] = { cf = Rules.cf(g.box), size = Rules.v3(g.size) }
	end
	r = { cps = cps, laps = 1, kind = "Ground" }
	resCache[row] = r
	return r
end

function Trial.startGate(row: any): any
	return if row.closed == false then row.startGate else row.cps[#row.cps]
end

function Trial.start(ctx: any, _player: Player, row: any, s: any): any?
	if not s.prev then
		return nil
	end
	local g = Trial.startGate(row)
	local Rules = ctx.Rules
	if not Rules.crossed(g.box, g.size, s.prev, s.pos, 2) then
		return nil
	end
	local k = Rules.crossFrac(g.box, s.prev, s.pos)
	local t0 = s.tPrev + (s.t - s.tPrev) * k
	return { row = row, t0 = t0, r = { lap = 1, next = 1, lastCp = 0 }, rolled = false, offSince = nil }
end

function Trial.sample(ctx: any, run: any, s: any): any?
	local row, Rules, K = run.row, ctx.Rules, ctx.K.trial
	if s.t - run.t0 > (row.maxTime or 300) then
		return { ok = false, why = "time" }
	end
	-- off the route / fell off a raised stretch
	local d, ry = Rules.route(row.route, s.pos)
	if d > (row.routeHalf or 40) then
		run.offSince = run.offSince or s.t
		if s.t - run.offSince >= 0.4 then
			return { ok = false, why = "off" }
		end
	else
		run.offSince = nil
	end
	if s.pos.Y < ry - K.Fall then
		return { ok = false, why = "fall" }
	end
	-- the mag roll: upside down at least once between its two roll gates
	if row.roll and run.r.next > row.roll.from and run.r.next <= row.roll.to and s.up.Y < -0.5 then
		run.rolled = true
	end
	if not s.prev then
		return nil
	end
	local before = run.r.next
	for _, e in ctx.Referee.advance(res(row, Rules), run.r, s.prev, s.pos, nil) do
		if e.kind == "cp" then
			if row.roll and e.index == row.roll.to and not run.rolled then
				return { ok = false, why = "roll" }
			end
			ctx.event(run, "cp", { index = e.index, of = #row.cps, time = s.t - run.t0 })
		elseif e.kind == "finish" then
			local t = s.tPrev + (s.t - s.tPrev) * math.clamp(e.k or 1, 0, 1)
			return { ok = true, time = math.max(0.1, t - run.t0) }
		elseif e.kind == "skip" then
			return { ok = false, why = "skip" }
		end
	end
	local _ = before
	return nil
end

return Trial
