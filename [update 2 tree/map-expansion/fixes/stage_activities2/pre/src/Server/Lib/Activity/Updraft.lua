--!strict
-- Lib/Activity/Updraft (contract G2): the UPDRAFT judge. Judges shape: see Lib/Activity/Trial. The lift is the client's
-- (RaceFeatureController's FLOAT air: the column's box and the glide's boxes, attribute Lift); the server counts what it sees:
--   start   the car on the fan's grille (within its radius, under 12 over it)
--   rings   through any ring's plane within its radius + 2 (any order; ring 1 is the level one at the column's top)
--   landed  on the landing deck: in its box, its wheels near the deck (a ray), slower than Still, upright
--   over    back on the ground elsewhere after 3 s (off the fan and the landing deck, a surface under the wheels, and
--           slower than Still or on the ground for 1.5 s: a ring's rim under a car passing through it is not the ground), or
--           MaxTime: paid by the rings it passed (none = nothing)
local Updraft = {}

function Updraft.start(ctx: any, _player: Player, row: any, s: any): any?
	local c = ctx.Rules.v3(row.fan.c)
	local flat = Vector3.new(s.pos.X - c.X, 0, s.pos.Z - c.Z).Magnitude
	if flat > row.fan.r or s.pos.Y - c.Y > 12 or s.pos.Y - c.Y < -4 then
		return nil
	end
	return { row = row, t0 = s.t, got = {}, n = 0, groundSince = nil }
end

function Updraft.sample(ctx: any, run: any, s: any): any?
	local row, Rules, K = run.row, ctx.Rules, ctx.K.updraft
	if s.prev then
		for i, ring in row.rings do
			if not run.got[i] and Rules.ringCross(ring, s.prev, s.pos, 2) then
				run.got[i] = true
				run.n += 1
				ctx.event(run, "ring", { index = i, got = run.n, of = #row.rings })
			end
		end
	end
	local upright = s.up.Y > K.Upright
	local onGround = ctx.below(s.pos) < 4.5
	local inLand = Rules.inBox(row.land.box, row.land.size, s.pos)
	if inLand and s.speed < K.Still and upright and onGround then
		return { ok = true, rings = run.n, landed = true }
	end
	if s.t - run.t0 > (row.maxTime or K.MaxTime) then
		return { ok = run.n > 0, rings = run.n, landed = false, why = if run.n > 0 then nil else "time" }
	end
	local c = Rules.v3(row.fan.c)
	local flat = Vector3.new(s.pos.X - c.X, 0, s.pos.Z - c.Z).Magnitude
	if onGround and not inLand and flat > row.fan.r + 10 then
		run.groundSince = run.groundSince or s.t
		if s.t - run.t0 > 3 and (s.speed < K.Still or s.t - run.groundSince >= 1.5) then
			return { ok = run.n > 0, rings = run.n, landed = false, why = if run.n > 0 then nil else "miss" }
		end
	else
		run.groundSince = nil
	end
	return nil
end

return Updraft
