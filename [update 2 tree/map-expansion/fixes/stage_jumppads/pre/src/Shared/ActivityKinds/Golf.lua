--!strict
-- Shared/ActivityKinds/Golf (contract G2, 2026-11-23): CAR GOLF's ball, on the driver's own client (each player's own ball:
-- nobody else sees it, nobody can knock it, nothing of it crosses the network but the reports). The ball is maths, not a
-- physics part: a sphere moved in small steps against the world (a sphere cast along each step), so its roll is the same at
-- any frame rate and nothing it does can shove a car. Controllers/ActivityController draws it and sends the reports the
-- server's judge (Lib/Activity/Golf) checks.
--   Golf.new(pos, R) -> ball                   a ball at rest, its centre at pos
--   Golf.touch(ball, carCF, carVel, half, now) -> boolean   the car's box (half sizes) meets the ball while closing in on
--                                              it: the ball leaves at the car's flat speed x Kick.Factor + Kick.Base (at most
--                                              Kick.Max) along the car's way (mostly) and away from it, with Kick.Lift of
--                                              that up. Two touches Touch s apart at least.
--   Golf.step(ball, dt, world)                 moves it: gravity, sphere casts (world.sphere(origin, radius, dir) ->
--                                              distance?, normal?), a bounce keeping Bounce of the speed into a surface,
--                                              slowing by Roll studs/s^2 while it is on the ground, at rest under Stop;
--                                              world.ray(origin, dir) -> point?, normal? keeps it from sinking into the
--                                              ground (a cast never sees a surface it already touches)
--   Golf.judge(ball, row, hole, dt) -> "holed" | "out" | nil   in the cup (Rules.golfInCup) slower than Holed.Speed for
--                                              Holed.Rest s; out of the hole's area (+ 10) or Fall under its cup's top
--   Golf.place(ball, pos)                      at rest at pos (a new hole's tee; back to the last spot after "out")
-- The numbers: Shared/Activities.Kinds.golf (Kick, Holed, Ball). tools/g2_check.luau runs this file on a fake world.
local Shared = script.Parent.Parent
local Activities = require(Shared:WaitForChild("Activities"))
local Rules = require(Shared:WaitForChild("ActivityRules"))

local K = Activities.Kinds.golf
local B = K.Ball
local UP = Vector3.yAxis
local STEP = 1 / 120

local Golf = {}

export type Ball = {
	pos: Vector3,
	vel: Vector3,
	R: number,
	rest: boolean,
	grounded: boolean,
	lastKick: number,
	spot: Vector3, -- where the last stroke was struck from (an "out" puts it back here)
	cupT: number, -- seconds in the cup, slow
	outT: number, -- seconds out of bounds
	spin: CFrame, -- (drawing) its turn as it rolls
}

function Golf.new(pos: Vector3, R: number): Ball
	return { pos = pos, vel = Vector3.zero, R = R, rest = true, grounded = true, lastKick = -math.huge, spot = pos, cupT = 0, outT = 0, spin = CFrame.identity }
end

function Golf.place(ball: Ball, pos: Vector3)
	ball.pos = pos
	ball.vel = Vector3.zero
	ball.rest = true
	ball.grounded = true
	ball.spot = pos
	ball.cupT = 0
	ball.outT = 0
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

function Golf.touch(ball: Ball, carCF: CFrame, carVel: Vector3, half: Vector3, now: number): boolean
	if now - ball.lastKick < K.Touch then
		return false
	end
	local lp = carCF:PointToObjectSpace(ball.pos)
	local pad = ball.R + B.Pad
	if math.abs(lp.X) > half.X + pad or math.abs(lp.Z) > half.Z + pad or math.abs(lp.Y) > half.Y + pad then
		return false
	end
	local away = flat(ball.pos - carCF.Position)
	if away.Magnitude < 1e-3 then
		away = flat(carCF.LookVector)
	end
	if away.Magnitude < 1e-3 then
		return false
	end
	away = away.Unit
	local fv = flat(carVel)
	-- closing in: the car's speed toward the ball beats the ball's own speed away from it
	if fv:Dot(away) - flat(ball.vel):Dot(away) < 3 then
		return false
	end
	local dir = if fv.Magnitude > 1 then (fv.Unit * 0.7 + away * 0.3).Unit else away
	local speed = math.min(K.Kick.Max, fv.Magnitude * K.Kick.Factor + K.Kick.Base)
	ball.spot = ball.pos
	ball.vel = dir * speed + UP * (speed * K.Kick.Lift)
	ball.rest = false
	ball.grounded = false
	ball.lastKick = now
	ball.cupT = 0
	return true
end

-- one small step
local function sub(ball: Ball, h: number, world: any)
	ball.vel -= UP * (B.Gravity * h)
	local move = ball.vel * h
	local touched = false
	if move.Magnitude > 1e-6 then
		local d, n = world.sphere(ball.pos, ball.R, move)
		if d and n then
			ball.pos += move.Unit * math.max(0, d - 0.01)
			local vn = ball.vel:Dot(n)
			if vn < 0 then
				-- off the surface: keep Bounce of the speed into it (a small one is let go: it rolls on)
				local vt = ball.vel - n * vn
				ball.vel = vt + n * (if -vn > 6 then -vn * B.Bounce else 0)
			end
			if n.Y > 0.5 then
				touched = true
			end
		else
			ball.pos += move
		end
	end
	-- never into the ground under it (a cast can't see a surface it already touches)
	local p, n2 = world.ray(ball.pos + UP * ball.R, -UP * (2 * ball.R + 0.3))
	if p and n2 and n2.Y > 0.5 then
		local foot = ball.pos.Y - ball.R
		if foot < p.Y + 0.02 then
			ball.pos = Vector3.new(ball.pos.X, p.Y + ball.R + 0.02, ball.pos.Z)
			local vn = ball.vel:Dot(n2)
			if vn < 0 then
				ball.vel -= n2 * vn
			end
			touched = true
		elseif foot < p.Y + 0.15 then
			touched = true
		end
	end
	ball.grounded = touched
	if touched then
		local sp = ball.vel.Magnitude
		local dec = B.Roll * h
		ball.vel = if sp > dec then ball.vel * ((sp - dec) / sp) else Vector3.zero
	end
	-- (drawing) roll about the axis across its way
	local fv = flat(ball.vel)
	if fv.Magnitude > 0.05 then
		local axis = fv.Unit:Cross(UP)
		ball.spin = CFrame.fromAxisAngle(axis, -fv.Magnitude * h / ball.R) * ball.spin
	end
end

function Golf.step(ball: Ball, dt: number, world: any)
	if ball.rest then
		return
	end
	local n = math.clamp(math.ceil(dt / STEP), 1, 30)
	local h = dt / n
	for _ = 1, n do
		sub(ball, h, world)
	end
	if ball.grounded and ball.vel.Magnitude < B.Stop then
		ball.vel = Vector3.zero
		ball.rest = true
	end
end

function Golf.judge(ball: Ball, row: any, hole: any, dt: number): string?
	if Rules.golfInCup(row, hole, ball.pos, 0) and ball.vel.Magnitude < K.Holed.Speed then
		ball.cupT += dt
		if ball.cupT >= K.Holed.Rest then
			return "holed"
		end
	else
		ball.cupT = 0
	end
	local out = not Rules.inPoly(hole.area, ball.pos.X, ball.pos.Z, 10) or ball.pos.Y < hole.cup.top - B.Fall
	if out then
		ball.outT += dt
		if ball.outT >= 0.3 then
			return "out"
		end
	else
		ball.outT = 0
	end
	return nil
end

-- where a hole's ball waits: its tee (the row's own point: the ball's centre)
function Golf.teeOf(hole: any): Vector3
	return Rules.v3(hole.tee)
end

return Golf
