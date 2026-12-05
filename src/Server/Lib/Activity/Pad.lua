--!strict
-- Lib/Activity/Pad (contract G2): the JUMP PAD judge (the ten pads and ROADSTER LABS' rail cannon). Judges shape: see
-- Lib/Activity/Trial. The push itself is the client's (Controllers/RaceFeatureController LAUNCH, the zone's attributes);
-- the server only judges where the car came down, from its own view of the car:
--   start   the car's chassis crossed the plate's middle plane along its arrow at 25+ studs/s
--   air     the car flew: Pad.Air over the surface under it (a ray: ctx.below) within Pad.AirWait s, else the run ends
--           ("slow": the plate never threw it, the car drove on); a car that never flew can't score by driving onto a target
--   touch   inside the landing's box, not climbing, its wheels near a surface (the ray) after at least 0.6 of the
--           row's flight time (a car put on the target faster than it can fly there is refused); none within the flight
--           time + 3 s = missed
--   result  a target: Pad.Settle s after the touchdown or the car still: the points of the ring it stands in, upright; a deck
--           or the road's far side: still upright 0.6 s after the touchdown, anywhere on it (its far end is a ramp down)
local Pad = {}

function Pad.start(ctx: any, _player: Player, row: any, s: any): any?
	if not s.prev then
		return nil
	end
	local Rules = ctx.Rules
	local cf = Rules.cf(row.launch.box)
	local la, lb = cf:PointToObjectSpace(s.prev), cf:PointToObjectSpace(s.pos)
	if not (la.Z > 0 and lb.Z <= 0) then
		return nil
	end
	local p = la:Lerp(lb, la.Z / (la.Z - lb.Z))
	local size = Rules.v3(row.launch.size)
	if math.abs(p.X) > size.X / 2 or math.abs(p.Y) > size.Y / 2 then
		return nil
	end
	local dt = math.max(1e-3, s.t - s.tPrev)
	local along = (s.pos - s.prev):Dot(cf.LookVector) / dt
	if along < 25 then
		return nil
	end
	return { row = row, t0 = s.t, touched = nil, hoop = false, air = false }
end

function Pad.sample(ctx: any, run: any, s: any): any?
	local row, Rules, K = run.row, ctx.Rules, ctx.K.pad
	if row.hoop and s.prev and Rules.ringCross(row.hoop, s.prev, s.pos, 1.5) then
		if not run.hoop then
			ctx.event(run, "hoop", {})
		end
		run.hoop = true
	end
	local inLand = Rules.inBox(row.land.box, row.land.size, s.pos)
	if not run.touched then
		local under = ctx.below(s.pos)
		if not run.air then
			if under >= K.Air then
				run.air = true
			elseif s.t - run.t0 > K.AirWait then
				return { ok = false, why = "slow" }
			end
			return nil
		end
		if inLand and s.vel.Y <= 2 and under < 4.5 then
			if s.t - run.t0 < (row.flight or 1) * 0.6 then
				return { ok = false, why = "quick" }
			end
			run.touched = s.t
			ctx.event(run, "touch", {})
		elseif s.t - run.t0 > (row.flight or 1) + 3 then
			return { ok = false, why = "miss" }
		end
		return nil
	end
	local upright = s.up.Y > K.Upright
	if row.target then
		if s.speed < K.Still or s.t - run.touched >= K.Settle then
			local pts = if upright then Rules.darts(row.target, s.pos) else 0
			return { ok = pts > 0, points = pts, why = if pts > 0 then nil else "miss" }
		end
		return nil
	end
	if s.t - run.touched >= 0.6 then
		return { ok = upright, hoop = run.hoop, why = if upright then nil else "flip" }
	end
	return nil
end

return Pad
