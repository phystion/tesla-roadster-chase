--!strict
-- Lib/Activity/Orbs (contract G2): ZERO-G's judge. Judges shape: see Lib/Activity/Trial. The floating is the client's
-- (RaceFeatureController's FLOAT air in the dome, Lift 25); the server sees the car:
--   start   forward through the cage's entrance (its gate box)
--   orb     the car's chassis passes within orbR of an orb (on the segment between two samples): taken (any order)
--   done    all taken: the time; out of the dome's box for 1 s, or MaxTime: the run ends with the orbs it has (none = nothing)
local Orbs = {}

function Orbs.start(ctx: any, _player: Player, row: any, s: any): any?
	if not s.prev or not ctx.Rules.crossed(row.gate.box, row.gate.size, s.prev, s.pos, 2) then
		return nil
	end
	return { row = row, t0 = s.t, got = {}, n = 0, outSince = nil }
end

function Orbs.sample(ctx: any, run: any, s: any): any?
	local row, Rules = run.row, ctx.Rules
	local a = s.prev or s.pos
	for i, o in row.orbs do
		if not run.got[i] and Rules.nearSegment(a, s.pos, Rules.v3(o), row.orbR or 10) then
			run.got[i] = true
			run.n += 1
			ctx.event(run, "orb", { index = i, got = run.n, of = #row.orbs })
		end
	end
	if run.n >= #row.orbs then
		return { ok = true, got = run.n, time = s.t - run.t0 }
	end
	if not Rules.inBox(row.zone.box, row.zone.size, s.pos) then
		run.outSince = run.outSince or s.t
		if s.t - run.outSince > 1 then
			return { ok = run.n > 0, got = run.n, why = if run.n > 0 then nil else "left" }
		end
	else
		run.outSince = nil
	end
	if s.t - run.t0 > (row.maxTime or ctx.K.orbs.MaxTime) then
		return { ok = run.n > 0, got = run.n, why = if run.n > 0 then nil else "time" }
	end
	return nil
end

return Orbs
