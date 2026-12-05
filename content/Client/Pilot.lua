--!strict
-- Pilot (content bot, CONTENT PLACE ONLY): turns a plan (Planner) into a driver's inputs for one car.
-- Steering = a yaw-rate request: the planned line's own curvature (the road's bend at the car's
-- offset + the lane change's) fed forward, plus corrections for being off the line and pointing off
-- it (a critically damped pair: no corner cutting, no weave), divided by what the A-Chassis steering
-- gives per unit of input at this speed (front wheels SteerOuter / SteerInner degrees, decaying with
-- speed like AChassis/Drive does: Tune.SteerDecay / MinSteer; kinematic yaw rate v x tan(angle) /
-- wheelbase). Gas / brake toward the planned speed, BOOST while the plan asks for it.
-- Human hands: the wheel moves at a limited rate and eases in and out, with a faint wander.
-- API: Pilot.new() -> pilot ; pilot:step(dt, road, car, plan, now) -> { axis, steer, boost }
--      Pilot.P: every number (tests change them live)
local Planner = require(script.Parent:WaitForChild("Planner"))

local Pilot = {}
Pilot.__index = Pilot

local P = {
	T_LINE = 0.6, -- s: how quickly an offset from the planned line is taken out (critically damped)
	STEER_DEG = 32.4, -- front wheel lock at a standstill (SteerOuter / SteerInner average)
	STEER_DECAY = 378, -- studs/s at which it is down to MIN_STEER (Tune.SteerDecay x grip)
	MIN_STEER = 0.2,
	WHEELBASE = 9.8,
	K_YAW = 0.25, -- feedback on the yaw-rate error
	STEER_RATE = 2.4, -- input units per s (hands on the wheel)
	STEER_EASE = 16, -- 1/s low-pass on the steer input
	WANDER = 0.004, -- faint hand wander (input units)
	K_SPEED = 0.08, -- gas per stud/s under the planned speed
	BRAKE_K = 0.06, -- brake per stud/s over it (past 3 studs/s)
}
Pilot.P = P

-- yaw rate (rad/s, + right) per unit of steer input at speed v (studs/s)
local function yawPerSteer(v: number): number
	local decay = 1 - math.min(v / P.STEER_DECAY, 1 - P.MIN_STEER)
	local delta = math.rad(P.STEER_DEG * decay)
	return math.max(v, 8) * math.tan(delta) / P.WHEELBASE
end
Pilot.yawPerSteer = yawPerSteer

function Pilot.new()
	return setmetatable({ steer = 0, axis = 0, seed = math.random() * 100, hint = nil }, Pilot)
end

-- car = { cf: CFrame, vel: Vector3, yawRate: number, top: number }
function Pilot.step(self: any, dt: number, road: any, car: any, plan: any, now: number): any
	local cf: CFrame = car.cf
	local pos = cf.Position
	local vel = car.vel
	local s, d, idx = road:project(pos, self.hint)
	self.hint = idx
	local _, tx, tz = road:at(s)
	local vs = vel.X * tx + vel.Z * tz
	local vd = -vel.X * tz + vel.Z * tx
	local speed = math.max(vs, 0)
	local tau = math.max(0, now - plan.t0)
	-- where the plan wants the car now (across), and its heading / bend there
	local dPlan, vdPlan = Planner.dAt(plan, tau)
	local vsPlan = math.max(Planner.vAt(plan, tau), 5)
	local ddPlan = Planner.ddAt(plan, tau)
	-- the road's bend at this offset (+ = bending right), plus the lane change's own
	local K = road.K[idx]
	local kRoad = K / math.max(0.2, 1 - K * d)
	local kRef = kRoad + ddPlan / (vsPlan * vsPlan)
	-- off the line (+ = right of it) and pointing off it (+ = right of it); heading from the
	-- velocity once moving, else from the nose
	local e = d - dPlan
	local look = cf.LookVector
	local hCar = if speed > 15 then vd / speed else (-look.X * tz + look.Z * tx) / math.max(look.X * tx + look.Z * tz, 0.2)
	local psi = hCar - vdPlan / vsPlan
	local T = P.T_LINE
	local v = math.max(speed, 10)
	local wantYaw = speed * kRef - 2 * e / (v * T * T) - 2 * psi / T
	local gain = yawPerSteer(speed)
	local steer = wantYaw / gain + P.K_YAW * (wantYaw - (car.yawRate or 0)) / gain
	-- faint wander (two slow sines), none while steering hard
	local t = now + self.seed
	steer += P.WANDER * (math.sin(t * 1.3) * 0.6 + math.sin(t * 0.47 + 1.7) * 0.4)
	steer = math.clamp(steer, -1, 1)
	-- hands: rate-limited, eased
	local maxStep = P.STEER_RATE * dt
	local want = math.clamp(steer, self.steer - maxStep, self.steer + maxStep)
	self.steer += (want - self.steer) * math.min(1, dt * P.STEER_EASE)
	-- speed
	local vTarget = Planner.vAt(plan, tau + 0.25)
	local err = vTarget - vs
	local axis
	if err > 6 or (vTarget >= (car.top or 0) - 1 and err > -2) then
		axis = 1
	elseif err > -3 then
		axis = math.clamp(0.4 + err * P.K_SPEED, 0.05, 1)
	else
		axis = -math.clamp((-err - 3) * P.BRAKE_K, 0, 1)
	end
	self.axis = axis
	self.e, self.psi = e, psi
	local boost = plan.boost == true and vs < vTarget + 4
	return { axis = axis, steer = self.steer, boost = boost }
end

return Pilot
