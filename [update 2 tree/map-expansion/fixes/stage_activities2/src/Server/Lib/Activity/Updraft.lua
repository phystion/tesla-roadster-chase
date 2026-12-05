--!strict
-- Lib/Activity/Updraft (contract G2): the UPDRAFT judge. Judges shape: see Lib/Activity/Trial. The throw is the client's
-- (RaceFeatureController's COLUMN on the column's box, the rings' pushes, the FLOAT air of the glide's boxes); the server
-- counts what it sees. ACTIVITIES 2 2026-11-23 (contract G2b: the column is a throw of about 1.3 s now; the rings are
-- BOOST rings, no share of the pay; the pay is the landing alone):
--   start   the car over the fan's grille (within its radius + 3: the column's box; up to updraft.StartUp over it: the
--           throw moves a car 9 studs in three samples)
--   column  UP through the top ring (ring 1: its plane within its radius + 2, the car higher after than before), no sooner
--           than updraft.RiseMin s after the start (sooner = "quick": no car is thrown that fast). Until then nothing else
--           counts: a car that leaves the fan on the ground, or flies to the rings or the deck some other way, flew no
--           column and gets no result.
--   rings   after the column: through a glide ring's plane within its radius + 2 (any order): counted for the HUD only
--   landed  after the column: a touchdown on the landing deck (in its box, its wheels near the deck (a ray), not climbing),
--           and still upright updraft.Settle s later, wherever it has rolled to (a glide comes in at 150+ studs/s)
--   over    back on the ground elsewhere after 3 s (off the fan and the landing deck, a surface under the wheels, and
--           slower than Still or on the ground for 1.5 s: a ring's rim under a car passing through it is not the ground), or
--           MaxTime: a result if the column was flown (landed = false: the least pay), none if not
local Updraft = {}

function Updraft.start(ctx: any, _player: Player, row: any, s: any): any?
	local c = ctx.Rules.v3(row.fan.c)
	local flat = Vector3.new(s.pos.X - c.X, 0, s.pos.Z - c.Z).Magnitude
	if flat > row.fan.r + 3 or s.pos.Y - c.Y > ctx.K.updraft.StartUp or s.pos.Y - c.Y < -4 then
		return nil
	end
	return { row = row, t0 = s.t, got = {}, n = 0, groundSince = nil, top = false, touched = nil }
end

function Updraft.sample(ctx: any, run: any, s: any): any?
	local row, Rules, K = run.row, ctx.Rules, ctx.K.updraft
	if s.prev then
		for i, ring in row.rings do
			if not run.got[i] and Rules.ringCross(ring, s.prev, s.pos, 2) then
				if i == 1 then
					if s.pos.Y <= s.prev.Y then
						continue -- (down through the top ring is no column)
					end
					if s.t - run.t0 < K.RiseMin then
						return { ok = false, why = "quick" }
					end
					run.top = true
				elseif not run.top then
					continue
				end
				run.got[i] = true
				run.n += 1
				ctx.event(run, "ring", { index = i, got = run.n, of = #row.rings })
			end
		end
	end
	local upright = s.up.Y > K.Upright
	local onGround = ctx.below(s.pos) < 4.5
	local inLand = Rules.inBox(row.land.box, row.land.size, s.pos)
	if run.touched then
		if s.t - run.touched >= K.Settle then
			return { ok = true, rings = run.n, landed = upright, why = if upright then nil else "flip" }
		end
		return nil
	end
	if run.top and inLand and onGround and s.vel.Y <= 2 then
		run.touched = s.t
		ctx.event(run, "touch", {})
		return nil
	end
	if s.t - run.t0 > (row.maxTime or K.MaxTime) then
		return { ok = run.top, rings = run.n, landed = false, why = if run.top then nil else "time" }
	end
	local c = Rules.v3(row.fan.c)
	local flat = Vector3.new(s.pos.X - c.X, 0, s.pos.Z - c.Z).Magnitude
	if onGround and not inLand and flat > row.fan.r + 10 then
		run.groundSince = run.groundSince or s.t
		if s.t - run.t0 > 3 and (s.speed < K.Still or s.t - run.groundSince >= 1.5) then
			return { ok = run.top, rings = run.n, landed = false, why = if run.top then nil else "miss" }
		end
	else
		run.groundSince = nil
	end
	return nil
end

return Updraft
