--!nonstrict
-- AChassis/Drive (owning client): A-Chassis 6.x's drivetrain, as shipped in DP VEXA Chassis
-- (ECT/ECI/Drive LocalScript), ported to a module that DriveController steps every frame.
-- The maths is the original's (input smoothing, steering with speed decay and counter-steer,
-- automatic gearbox, RPM/flywheel model, electric/ICE torque curves, torque split,
-- differentials, TCS, ABS, brakes, handbrake, flip); what changed:
--   * no seat, character, GUI or Values: inputs come in as a table, outputs are fields;
--   * shifting is time-based instead of task.wait inside Heartbeat;
--   * gamepad steering speed bug fixed (the original read the nil `_Tune.Steerspeed`);
--   * ESC and mouse steering removed; wheel physics read AssemblyAngular/LinearVelocity.
-- SINGLE-SPEED since 2026-10-28 (user: "make it so there arent gears anymore", "that also means
-- remove the smmooth, sport track"): CarFeelConfig.Gearbox has one forward ratio and the motor
-- holds full torque to Tune.E_BaseRPM, then constant power; d.geared is false, so the gearbox,
-- limiter, launch control and stutter below never run, and every car drives with
-- CarFeelConfig.Feel (d.feel). They are kept for a gearbox: with 2+ ratios they act as before.
-- "Feel" pass (2026-10-20, numbers in Shared/CarFeelConfig):
--   * 4-speed automatic (long gears) with a throttle-dependent shift schedule (Feel Up* / Down*;
--     per drive mode until 2026-10-28), checked at 30 Hz with a minimum gap (no hunting);
--   * every up-shift is a short torque cut (Gearbox.ShiftUpTime x engine tier x Feel) during
--     which the rpm falls to the next gear's, with a nose-dip impulse and a squat as the gear
--     bites; down-shifts blip the rpm up to the lower gear's;
--   * stutter (2026-10-20 late, user: "add the stutter for engine when accelarating and
--     decellerating"; x Feel Stutter x tier Stutter): up-shifts lurch (speed cut + nose dip),
--     a floored pedal bounces off the limiter (rhythmic ~8 Hz fuel cuts, LimiterHold bounces
--     before the up-shift), a floored pedal from a stop bogs briefly, and a
--     lift-off or braking down-shift from high revs judders (short pulsed engine braking);
--     braking down-shifts come early (Feel BrakeDown) with a blip; d.judder / d.bogK /
--     d.limiting expose the live state for the sound and camera;
--   * rev limiter below top gear (top gear is a soft governor: top speed never bounces);
--   * launch control (a Feel with Launch; TRACK mode had it): handbrake + gas at a stop holds
--     Launch.RPM on the limiter;
--   * per-wheel surface under the tyres (CarFeelConfig.surfaceOf): tyre friction x Grip (spikes
--     kept) and rolling drag on the brake motor;
--   * d.engineRpm: what the engine "sounds" like: single-speed = CarFeelConfig.heardRpm (road
--     speed, a launch flare under throttle); a gearbox = the rpm (idle floor, clutch slip
--     when pulling away).
--   * wheel safety net (user: "when you hit another car the wheels sometimes get messed up"):
--     a wheel that stays off its rig pose (out of its arch, tilted, twisted) for WHEEL_FIX.Hold s
--     is put back with its arm / carrier and the chassis' velocity (d.wheelFixes counts them).
--     The poses are AChassis/Build's (each moving part's RigRest attribute, chassis space), so
--     it works from the first frame. Until 2026-10-29 it waited for the car to stand still on
--     four good wheels, so a wheel broken before that stayed broken (user: "my wheel in game
--     right now is messed up": a rear arm stuck over centre, the wheel up inside the body).
--
-- API:
--   Drive.new(model, tune) -> d       tune = AChassis/Tune.forCar(model)
--   Drive.step(d, dt, input)          input = { throttle 0..1, brake 0..1, steer -1..1,
--                                      handbrake bool, gamepad bool, speedLimit studs/s?,
--                                      hold bool (full brakes, no throttle, no gear change),
--                                      park bool (standing still, no pedal: all four brakes at the
--                                      parked car's torque, d.ParkBrakeF / R; DriveController decides,
--                                      DriveConfig.AChassis.StandHold) }
--   Drive.release(d)                  motors off, parking brake on (leaving the car)
--   fields: d.rpm, d.gear (-1 R, 0 N, 1..), d.shifting, d.throttle, d.brake, d.steer (-1..1,
--           the smoothed steering), d.velocity, d.speed (forward studs/s), d.redline,
--           d.tcsActive, d.absActive, d.wheels {[name] = data}, d.shiftedAt (os.clock of last shift)
--   feel fields: d.engineRpm, d.pedal (0-1 gas pedal), d.shiftSeq / d.shiftDir (+1 up, -1 down) /
--           d.shiftAt / d.shiftDur (the shift being made), d.limiterSeq / d.limiterAt (each fuel
--           cut), d.launch (launch control armed), d.engineName, d.grounded, d.geared (2+
--           forward ratios), data.surface per wheel ("road", "grass", ...)

local Units = require(script.Parent:WaitForChild("Units"))
local WheelRay = require(script.Parent:WaitForChild("WheelRay"))
local CarFeelConfig = require(script.Parent.Parent:WaitForChild("CarFeelConfig"))
local DriveConfig = require(script.Parent.Parent:WaitForChild("DriveConfig"))
local G = CarFeelConfig.Gearbox
local SURF = CarFeelConfig.Surfaces

-- how far a wheel may sit from its rest pose (chassis space) before it counts as displaced:
-- studs sideways / along the car, the suspension's travel band, axle tilt (camber) and yaw
-- beyond the steering lock, in degrees
local WHEEL_FIX = { Side = 0.5, Along = 0.7, Down = 1.3, Up = 1.0, Tilt = 18, Yaw = 14, Hold = 0.25 }

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = false
rayParams.RespectCanCollide = true

local Drive = {}

-- Constraint writes only when the value moved (2026-10-25 perf pass: every write makes the engine
-- recompute the joint; the 12 motor + 2 steer writes a frame were ~5 ms per second in Studio).
-- Torques count as moved past 0.01 % (or 0.001), steer angles past 0.001 degrees: far below
-- anything the car can feel. Drive.release writes directly and forgets these, so the next step
-- writes again.
local function setTorque(data, key: string, motor: HingeConstraint, value: number)
	local last = data[key]
	if last == nil or math.abs(value - last) > math.max(math.abs(last) * 1e-4, 1e-3) then
		motor.MotorMaxTorque = value
		data[key] = value
	end
end

local function setSpin(data, motor: HingeConstraint, value: number)
	if data.lastSpin ~= value then
		motor.AngularVelocity = value
		data.lastSpin = value
	end
end

local function f(m, n, p, q, M, b, x)
	return math.clamp(M - ((q - n) / (b ^ p - b ^ m) * (b ^ x - b ^ m) + n), 0, M)
end

function Drive.new(model: Model, tune)
	local T = tune
	-- Electric only setup (as the original)
	if not T.Engine and T.Electric then
		T.Redline = T.E_Redline
		T.ShiftRPM = T.E_Redline
		T.Turbochargers = 0
		T.Superchargers = 0
		T.Clutch = false
		T.IdleRPM = 0
		T.IdleThrottle = 0
		T.ClutchType = "Clutch"
		T.AutoShiftType = "DCT"
	end
	local d = {
		model = model,
		T = T,
		weightB = model:FindFirstChild("#Weight"),
		chassis = model.PrimaryPart,
		wheels = {},
		driveList = {},
		fCount = 0,
		rCount = 0,
		GSteerT = 0,
		GSteerC = 0,
		GThrot = 0,
		InThrot = 0,
		IThrot = 0,
		GBrake = 0,
		InBrake = 0,
		IBrake = 0,
		Clutch = 0,
		ClPressing = false,
		ClutchKick = 0,
		ClutchModulate = 0,
		RPM = 0,
		GoalRPM = 0,
		OutTorque = 0,
		CGear = 0,
		ShiftUp = false,
		ShiftDn = false,
		Shifting = false,
		shiftUntil = 0,
		spLimit = 0,
		FlywheelEnergy = 0,
		TQ = 0,
		HP = 0,
		PBrake = false,
		TCS = T.TCSEnabled,
		ABS = T.ABSEnabled,
		CS = T.CSEnabled,
		CSAmt = 0,
		revLimiting = false,
		IsOn = T.AutoStart,
		Velocity = Vector3.zero,
		OldVelocity = Vector3.zero,
		Acceleration = Vector3.zero,
		Center = CFrame.new(),
		maxSpin = 0,
		driveWheelSpeed = 0,
		speedHist = {},
		autoAcc = 0,
		shiftedAt = -math.huge,
		gamepad = false,
		tcsActive = false,
		absActive = false,
		-- feel pass
		engineRpm = 0,
		pedal = 0,
		shiftSeq = 0,
		shiftDir = 0,
		shiftAt = -math.huge,
		shiftDur = 0,
		shiftFrom = 0,
		shiftTo = 0,
		lastAutoShift = -math.huge,
		limiterSeq = 0,
		limiterAt = -math.huge,
		launch = false,
		grounded = false,
		feel = CarFeelConfig.Feel,
		engineName = "",
		engine = CarFeelConfig.engine(nil),
		wheelFixes = 0,
		stutter = 1,
		limCutUntil = 0,
		limOnUntil = 0,
		limHits = 0,
		limiting = false,
		bogUntil = 0,
		bogDur = 0,
		bogK = 0,
		bogArmed = true,
		judderUntil = 0,
		judderDur = 0,
		judder = 0,
		liftArmed = false,
	}
	d.ParkingGearEnabled = T.Ratios[1] == 0
	d.PGO = if d.ParkingGearEnabled then 1 else 0
	-- a gearbox (2+ forward ratios): shifts, limiter, launch control and stutter; one = single-speed
	d.geared = #T.Ratios - 2 - d.PGO > 1
	d.CurrentRatio = T.Ratios[d.CGear + 2 + d.PGO]
	d.fFD = T.FinalDrive * T.FDMult
	d.fFDr = d.fFD * 30 / math.pi
	d.cGrav = (if T.GravComp > 0 then T.GravComp else workspace.Gravity) * T.InclineComp / 35
	d.FBrakeForce = T.BrakeForce * 9.80665 * Units.Force_N * T.BrakeBias
	d.RBrakeForce = T.BrakeForce * 9.80665 * Units.Force_N * (1 - T.BrakeBias)
	d.PBrakeForceF = T.PBrakeForce * 9.80665 * Units.Force_N * T.PBrakeBias
	d.PBrakeForceR = T.PBrakeForce * 9.80665 * Units.Force_N * (1 - T.PBrakeBias)
	-- a parked car's brakes (Drive.release), also a car standing still with no pedal (input.park)
	d.ParkBrakeF = d.PBrakeForceF + d.FBrakeForce * 0.5
	d.ParkBrakeR = d.PBrakeForceR + d.RBrakeForce * 0.5
	d.EBrakeForce = T.EBrakeForce
	d.redline = T.Redline
	if T.SteeringType == "Auto" or T.SteeringType == nil then
		d.SteerOuter = (T.LockToLock * 180) / T.SteerRatio
		d.SteerInner = math.min(d.SteerOuter - (d.SteerOuter * (1 - T.Ackerman)), d.SteerOuter * 1.2)
	else
		d.SteerOuter, d.SteerInner = T.SteerOuter, T.SteerInner
	end

	local wheelsFolder = model:FindFirstChild("Wheels")
	for _, v in (if wheelsFolder then wheelsFolder:GetChildren() else {}) do
		local name = v.Name
		if not v:IsA("BasePart") or not (name == "FL" or name == "FR" or name == "F" or name == "RL" or name == "RR" or name == "R") then
			continue
		end
		local isFront = string.find(name, "F") ~= nil
		local driven = ((T.Config == "FWD" or T.Config == "AWD") and isFront) or ((T.Config == "RWD" or T.Config == "AWD") and not isFront)
		local arm = v:FindFirstChild("Arm")
		local steer = arm and arm:FindFirstChild("Steer")
		local data = {
			Object = v,
			Name = name,
			Size = v.Size,
			Base = v:FindFirstChild("Base"),
			Arm = arm,
			Steer = steer,
			SteerAttach0 = steer and steer.Attachment0,
			AV = v:FindFirstChild("#AV"),
			BV = v:FindFirstChild("#BV"),
			isFront = isFront,
			driven = driven,
			RotVelocityMagnitude = 0,
			WheelVelocityMagnitude = 0,
			CanSteer = if arm and steer then 2 else 0,
			speedAvg = 0,
			hist = {},
			surface = "road",
			grip = 1,
		}
		-- rest poses (chassis space) of the wheel and its arm / carrier, set by AChassis/Build
		local rest = {}
		for _, p in v:GetDescendants() do
			local off = p:IsA("BasePart") and p:GetAttribute("RigRest")
			if typeof(off) == "CFrame" then
				rest[p] = off
			end
		end
		local own = v:GetAttribute("RigRest")
		if typeof(own) == "CFrame" then
			rest[v] = own
			data.rest, data.restWheel, data.badFor = rest, own, 0
		end
		if isFront then
			d.fCount += 1
		else
			d.rCount += 1
		end
		d.wheels[name] = data
		if driven then
			table.insert(d.driveList, data)
		end
	end
	for name, data in d.wheels do
		local opp = (name == "FL" and "FR") or (name == "FR" and "FL") or (name == "RL" and "RR") or (name == "RR" and "RL")
		data.Opposite = opp and d.wheels[opp]
	end
	local wDia = 0
	for _, data in d.driveList do
		wDia = math.max(wDia, data.Size.Y)
	end
	d.wDia = wDia
	d.wDRatio = wDia * math.pi / 60
	return d
end

local function inputs(d, dt)
	local T = d.T
	local k = 60 * dt
	if d.InThrot <= d.IThrot then
		d.InThrot = math.min(d.IThrot, d.InThrot + (d.feel.ThrottleAccel or T.ThrotAccel) * k)
	else
		d.InThrot = math.max(d.IThrot, d.InThrot - T.ThrotDecel * k)
	end
	if d.InBrake <= d.IBrake then
		d.InBrake = math.min(d.IBrake, d.InBrake + T.BrakeAccel * k)
	else
		d.InBrake = math.max(d.IBrake, d.InBrake - T.BrakeDecel * k)
	end
end

local function steering(d, dt)
	local T = d.T
	local k = 60 * dt
	local V = d.Velocity.Magnitude
	local kmh = V / (Units.Velocity_mdivs / 3.6)
	local decay = 1 - math.min(kmh / T.SteerSpeedDecay, 1 - (T.MinSteerSpeed / 100))
	local SteerSpeed, ReturnSpeed
	if d.gamepad then
		SteerSpeed = if T.ContlrSteerSpeed > 0 then T.ContlrSteerSpeed else T.SteerSpeed
		ReturnSpeed = if T.ContlrReturnSpeed > 0 then T.ContlrReturnSpeed else T.ReturnSpeed
	else
		SteerSpeed = T.SteerSpeed * decay
		ReturnSpeed = T.ReturnSpeed * decay
	end
	SteerSpeed *= d.feel.SteerSpeed or 1
	ReturnSpeed *= d.feel.SteerSpeed or 1
	-- counter-steer assist
	if math.abs(d.GSteerT) < T.CSSteerThresh / 100 and d.CS and V * (Units.Length_mm / 1000) * 3.6 > T.CSSpeedThresh then
		d.CSAmt = (d.Center:VectorToObjectSpace(d.Velocity):Dot(Vector3.new(1, 0, 0)) / math.max(V * (Units.Length_mm / 1000) * 3.6, T.CSSpeedThresh)) * (T.CSAmt / 100)
	else
		d.CSAmt = 0
	end
	local target = math.clamp(d.GSteerT + d.CSAmt, -1, 1)
	local smoothing = math.clamp(math.abs(target - d.GSteerC) ^ (1 / math.max(T.SteerSmoothing, 0.001)), 0, 1)
	if d.GSteerC < target then
		if d.GSteerC < 0 then
			d.GSteerC = math.min(target, d.GSteerC + ReturnSpeed * smoothing * k)
		else
			d.GSteerC = math.min(target, d.GSteerC + SteerSpeed * smoothing * k)
		end
	else
		if d.GSteerC > 0 then
			d.GSteerC = math.max(target, d.GSteerC - ReturnSpeed * smoothing * k)
		else
			d.GSteerC = math.max(target, d.GSteerC - SteerSpeed * smoothing * k)
		end
	end
	local sDecay = 1 - math.min(V / T.SteerDecay, 1 - (T.MinSteer / 100))
	local rsDecay = 1 - math.min(V / T.RSteerDecay, 1 - (T.MinSteer / 100))
	for _, data in d.wheels do
		if data.CanSteer == 0 then
			continue
		end
		local angle = 0
		local n = data.Name
		if n == "FL" then
			angle = (if d.GSteerC < 0 then d.SteerInner else d.SteerOuter) * sDecay
		elseif n == "FR" then
			angle = (if d.GSteerC < 0 then d.SteerOuter else d.SteerInner) * sDecay
		elseif n == "F" then
			angle = d.SteerInner * sDecay
		elseif n == "RL" then
			angle = (if d.GSteerC < 0 then T.RSteerInner else T.RSteerOuter) * rsDecay
		elseif n == "RR" then
			angle = (if d.GSteerC < 0 then T.RSteerOuter else T.RSteerInner) * rsDecay
		end
		if data.SteerAttach0 then
			local yaw = d.GSteerC * angle
			if data.lastSteer == nil or math.abs(yaw - data.lastSteer) > 1e-3 then
				data.SteerAttach0.Orientation = Vector3.new(0, yaw, 0)
				data.lastSteer = yaw
			end
		end
	end
end

-- Engine rpm in gear g at the car's road speed (no wheelspin).
local function speedRpm(d, g: number): number
	local ratio = d.T.Ratios[g + 2 + d.PGO] or 0
	return d.Velocity.Magnitude / d.wDRatio * ratio * d.fFD
end

-- Automatic gearbox (30 Hz; the original ran 8 Hz on fixed rpm bands). The feel pass shifts
-- by pedal position like a road car's automatic: a light foot short-shifts, a floored pedal
-- holds each gear to the redline and kicks down (CarFeelConfig.Feel Up*/Down*). Single-speed:
-- only forward / reverse (brake at a stop) is chosen here.
local function auto(d)
	local T = d.T
	if not d.IsOn then
		return
	end
	local V = d.Velocity.Magnitude
	if T.AutoShiftVers == "Old" and (d.CGear == 0 or (d.ParkingGearEnabled and d.CGear == -2)) then
		d.CGear = 1
		d.ClPressing = false
	end
	if d.CGear >= 1 then
		if d.CGear == 1 and d.InBrake > 0 and V < 5 and T.AutoShiftVers == "Old" then
			d.CGear = -1
			d.ClPressing = false
		elseif V <= 5 and d.CGear > 1 and not d.Shifting then
			d.CGear = 1 -- stopped (a hard stop outruns the down-shifts): pull away in 1st
			d.ShiftUp, d.ShiftDn = false, false
			d.ClPressing = false
		elseif V > 5 and d.geared and not d.Shifting and not d.ShiftUp and not d.ShiftDn and not d.launch then
			local now = os.clock()
			local M = d.feel
			local th = d.InThrot
			local braking = d.InBrake > 0.3
			local up = (M.UpLight + (M.UpFull - M.UpLight) * th) * T.Redline
			local dn = (M.DownLight + (M.DownFull - M.DownLight) * th) * T.Redline
			if braking then
				dn = math.max(dn, (M.BrakeDown or M.DownLight) * T.Redline)
			end
			local top = #T.Ratios - 2 - d.PGO
			local rpmNow = speedRpm(d, d.CGear)
			-- floored: hold the gear for a bounce or two off the limiter first
			if d.limGear ~= d.CGear then
				d.limGear = d.CGear
				d.limHits = 0
				d.gearSince = now
			end
			-- (only briefly: once the shift point is passed, at most LimiterHoldMax s, so a gear whose
			-- torque fades near the redline never sits there)
			if rpmNow > up then
				d.upSince = d.upSince or now
			else
				d.upSince = nil
			end
			local hold = th > 0.9 and (M.LimiterHold or 0) > 0 and d.limHits < M.LimiterHold
				and now - (d.upSince or now) < G.LimiterHoldMax
			-- wheelspin can put the engine on the limiter before the road speed reaches the shift
			-- point: once it has bounced there, change up anyway (or it would sit cutting fuel)
			local spinning = th > 0.9 and d.limHits >= math.max(M.LimiterHold or 0, 1) and d.RPM >= T.Redline - 150
			if d.CGear < top and (rpmNow > up or spinning) and not braking and not hold and now - d.lastAutoShift > G.MinShiftGap then
				d.ShiftUp = true
				d.lastAutoShift = now
			elseif d.CGear > 1 and rpmNow < dn and now - d.lastAutoShift > G.ShiftDnTime + 0.05 then
				local lower = speedRpm(d, d.CGear - 1)
				if lower < (if braking then T.Redline * 0.9 else math.min(up, T.Redline) * 0.93) then
					d.ShiftDn = true
					d.lastAutoShift = now
				end
			end
		end
	else
		if d.InThrot > 0 and V < 5 and T.AutoShiftVers == "Old" then
			d.CGear = 1
			d.ClPressing = false
		end
	end
end

-- The nose dips as the torque cuts (rate < 0) and squats back as the next gear bites (> 0).
-- rate is a pitch-rate change in rad/s on a box-inertia estimate of the chassis assembly.
local function pitchKick(d, rate: number)
	local ch = d.chassis
	if not ch or not ch.Parent or not d.grounded or rate == 0 then
		return
	end
	local len = d.T.Rig.Collider.Z
	local inertia = ch.AssemblyMass * len * len / 12
	pcall(function()
		ch:ApplyAngularImpulse(ch.CFrame.RightVector * (rate * inertia))
	end)
end

-- How long this shift takes: tier x Feel.
local function shiftTime(d, up: boolean): number
	local base = if up then d.T.ShiftUpTime else d.T.ShiftDnTime
	return base * (d.engine.ShiftTime or 1) * (if up then (d.feel.ShiftTime or 1) else 1)
end

local function gear(d)
	local T = d.T
	local now = os.clock()
	local top = #T.Ratios - 2 - d.PGO
	if d.Shifting then
		if now < d.shiftUntil then
			return
		end
		-- the shift completes
		if d.ShiftUp then
			d.CGear = math.min(d.CGear + 1, top)
			d.ShiftUp = false
			pitchKick(d, G.Squat * (d.feel.NoseDip or 1))
		elseif d.ShiftDn then
			d.CGear = math.max(d.CGear - 1, if d.Velocity.Magnitude > 5 then -1 else -2)
			d.ShiftDn = false
		end
		d.Shifting = false
		d.ClPressing = false
		d.shiftedAt = now
		d.limHits = 0
		return
	end
	if d.ShiftUp then
		if d.CGear == top or not d.IsOn then
			d.ShiftUp = false
			return
		end
		if d.CGear > 0 then
			local dur = shiftTime(d, true)
			d.Shifting = true
			d.shiftUntil = now + dur
			d.shiftSeq += 1
			d.shiftDir = 1
			d.shiftAt = now
			d.shiftDur = dur
			d.shiftFrom = d.RPM
			d.shiftTo = d.RPM * (T.Ratios[d.CGear + 3 + d.PGO] or 1) / math.max(T.Ratios[d.CGear + 2 + d.PGO] or 1, 1e-3)
			pitchKick(d, -G.NoseDip * (d.feel.NoseDip or 1) * (d.engine.Stutter or 1))
			-- the lurch: the drive lets go for a moment
			local ch = d.chassis
			if ch and d.grounded then
				pcall(function()
					ch:ApplyImpulse(-ch.CFrame.LookVector * (G.ShiftLurch * d.stutter * ch.AssemblyMass))
				end)
			end
		else
			d.CGear = math.min(d.CGear + 1, top)
			d.ShiftUp = false
			d.ClPressing = false
		end
	elseif d.ShiftDn then
		if d.CGear == -1 - d.PGO or not d.IsOn then
			d.ShiftDn = false
			return
		end
		if d.CGear > 1 then
			local dur = shiftTime(d, false)
			d.Shifting = true
			d.shiftUntil = now + dur
			d.shiftSeq += 1
			d.shiftDir = -1
			d.shiftAt = now
			d.shiftDur = dur
			d.shiftFrom = d.RPM
			local blip = 1 + 0.05 * (d.feel.Blip or 1)
			if d.InThrot < 0.2 and d.RPM > T.Redline * 0.4 then
				d.judderUntil = now + G.JudderTime
				d.judderDur = G.JudderTime
			end
			d.shiftTo = math.min(T.Redline - 100, d.RPM * (T.Ratios[d.CGear + 1 + d.PGO] or 1) / math.max(T.Ratios[d.CGear + 2 + d.PGO] or 1, 1e-3) * blip)
		else
			d.CGear = math.max(d.CGear - 1, if d.Velocity.Magnitude > 5 then -1 else -2)
			d.ShiftDn = false
			d.ClPressing = false
		end
	end
end

local function engine(d, dt, speedLimit)
	local T = d.T
	local k = math.min(60 * dt, 1)
	local revThrot = d.GThrot
	local wheelRPM = d.driveWheelSpeed * d.CurrentRatio * d.fFDr
	d.CurrentRatio = T.Ratios[d.CGear + 2 + d.PGO]
	d.spLimit = if d.CurrentRatio * d.fFDr == 0 then 0 else T.Redline / (d.fFDr * d.CurrentRatio)
	d.FlywheelEnergy = math.max((d.RPM - wheelRPM) * T.DumpMult, 0) * (1 - d.Clutch) * 1.356 * Units.Torque_nm

	local goalMax = T.Redline
	if d.Shifting and d.ShiftUp then
		d.GThrot = T.IdleThrottle / 100
	elseif d.Shifting and d.ShiftDn then
		d.GThrot = T.ShiftThrot / 100
	elseif T.AutoShiftVers == "Old" and d.CGear == -1 then
		d.GThrot = d.InBrake
	else
		d.GThrot = math.max(d.InThrot, T.IdleThrottle / 100)
	end
	if T.AutoShiftVers == "Old" and d.CGear == -1 then
		d.GBrake = d.InThrot
	else
		d.GBrake = d.InBrake
	end
	if not d.IsOn then
		d.Clutch = 1
		d.GThrot = 0
	end
	-- rev limiter / speed limiter
	if d.hold then
		d.GThrot = 0
		d.GBrake = 1
	end
	-- rev limiter: below top gear a floored pedal at the redline gets rhythmic fuel cuts
	-- (LimiterCut off / LimiterOn on); top gear is a soft governor (never bounces), and so is the
	-- single-speed's one ratio
	local topGear = #T.Ratios - 2 - d.PGO
	local soft = G.TopGearSoftLimit and d.CGear == topGear
	local now = os.clock()
	if d.geared and not soft and d.CGear ~= 0 and d.RPM >= T.Redline - 40 and d.GThrot > 0.05 and now >= d.limOnUntil then
		d.limCutUntil = now + G.LimiterCut
		d.limOnUntil = d.limCutUntil + G.LimiterOn
		d.limiterSeq += 1
		d.limiterAt = now
		d.limHits += 1
	end
	d.limiting = now < d.limCutUntil
	d.revLimiting = d.limiting
	if d.limiting then
		d.GThrot = T.IdleThrottle / 100
	end
	-- launch control (a Feel with Launch, the old TRACK mode; a gearbox only): handbrake + gas at a
	-- stop holds the launch rpm off the clutch; letting go of the handbrake drops the clutch
	local L = d.feel.Launch
	d.launch = L ~= nil and d.geared and d.PBrake and not d.hold and d.InThrot > 0.5 and d.CGear == 1 and d.Velocity.Magnitude < L.MaxSpeed
	-- launch bog: the pedal floored from a stop (not on launch control) stumbles, then catches
	-- (a gearbox only, like the judder below: an electric motor has neither)
	local V0 = d.Velocity.Magnitude
	if V0 < 2 and d.pedal < 0.3 then
		d.bogArmed = true
	end
	if d.launch then
		d.bogArmed = false -- launch control is the cure for the bog
	end
	if d.geared and d.bogArmed and d.pedal > 0.8 and V0 < 3 and d.CGear == 1 and not d.launch and not d.PBrake and d.stutter > 0.2 then
		d.bogArmed = false
		d.bogDur = G.BogTime * math.min(d.stutter, 1.5)
		d.bogUntil = now + d.bogDur
	elseif V0 > 6 then
		d.bogArmed = false
	end
	d.bogK = if now < d.bogUntil then (d.bogUntil - now) / math.max(d.bogDur, 1e-3) else 0
	-- engine-braking judder: a lift-off from high revs (and every braking down-shift, see gear())
	if d.InThrot > 0.6 then
		d.liftArmed = true
	elseif d.liftArmed and d.InThrot < 0.1 then
		d.liftArmed = false
		if d.geared and d.RPM > T.Redline * 0.55 and d.CGear >= 1 then
			d.judderUntil = now + G.JudderTime
			d.judderDur = G.JudderTime
		end
	end
	if now < d.judderUntil and d.InThrot < 0.2 and d.CGear >= 1 and V0 > 12 then
		local fade = (d.judderUntil - now) / math.max(d.judderDur, 1e-3)
		local revs = math.clamp((d.RPM / T.Redline - 0.3) / 0.5, 0, 1)
		local pulse = if (now * G.JudderHz) % 1 < 0.5 then 1 else 0
		d.judder = pulse * fade * revs * math.min(d.stutter, 1.5)
	else
		d.judder = 0
	end
	local kmh = d.Velocity.Magnitude / (Units.Velocity_mdivs / 3.6)
	local limit = if d.CGear < 0 then T.ReverseSpeed else T.SpeedLimit
	if speedLimit and speedLimit > 0 and d.CGear > 0 then
		limit = if limit > 0 then math.min(limit, speedLimit) else speedLimit
	end
	if limit > 0 then
		d.GThrot = math.min(d.GThrot, math.max(1 - math.clamp((kmh - (limit - T.SLimitGradient)) / T.SLimitGradient, 0, 1), T.IdleThrottle / 100))
		if T.SLimitBrake then
			d.GBrake = math.max(d.GBrake, math.clamp((kmh - limit) / T.SLimitGradient, 0, 1) * 0.5)
		end
	end
	-- idle
	if d.RPM < T.IdleRPM + (T.IdlePadding or 0) and d.IsOn and T.IdleRPM > 0 then
		d.GThrot = math.max(d.GThrot, math.clamp((T.IdleRPM + (T.IdlePadding or 0) - d.RPM) / (T.IdleDamping or 400), 0, 1))
	end
	d.GoalRPM = math.clamp(d.RPM - T.RevDecay * k + T.RevAccel * revThrot * k - (math.clamp(math.max(d.RPM - T.IdleRPM, 0) / math.max(T.Redline - T.IdleRPM, 1), 0, 1) * T.RevDecayRPM * k), 0, goalMax)
	-- RPM follows the wheels through the clutch, smoothed by the flywheel
	local aRPM = math.max((d.GoalRPM * (1 - k) + wheelRPM * k) * (1 - d.Clutch) + d.GoalRPM * d.Clutch, 0)
	local clutchP = math.min(math.abs(aRPM - d.RPM) / (T.Flywheel * k), 0.9)
	if d.ClPressing then
		clutchP = 0
	end
	d.RPM = aRPM * (1 - clutchP) + d.RPM * clutchP
	if T.OverRev == false and d.RPM > T.Redline then
		d.RPM = T.Redline
	end
	-- the feel pass's rpm during a shift / launch (the clutch is out, so this is free)
	if d.Shifting and d.shiftDur > 0 then
		local p = math.clamp((os.clock() - d.shiftAt) / d.shiftDur, 0, 1)
		local e = if d.shiftDir > 0 then 1 - (1 - p) ^ 2 else p ^ 0.6
		d.RPM = d.shiftFrom + (d.shiftTo - d.shiftFrom) * e
	elseif d.launch then
		-- its own rpm state (the free-rev maths above would jump it back to the limiter every frame)
		local target = L.RPM
		local lr = d.launchRpm or d.RPM
		if lr >= target then
			lr = target - T.RevBounce * 1.6 -- fuel cut: a ~10 Hz bounce on the launch limiter
			d.limiterSeq += 1
			d.limiterAt = os.clock()
		else
			lr = math.min(target, lr + (if lr < target - 600 then 14000 else 4500) * dt)
		end
		d.launchRpm = lr
		d.RPM = lr
	end
	if not d.launch then
		d.launchRpm = nil
	end
	-- clutch
	if d.launch then
		d.ClPressing = true
		d.Clutch = 1
		d.GBrake = 1
	end
	if d.Shifting or (d.CGear == 0 or (d.ParkingGearEnabled and d.CGear == -2)) then
		d.ClPressing = true
		d.Clutch = 1
	end
	if T.Clutch then
		if d.ClPressing then
			d.ClutchKick = 1
		end
		d.ClutchKick = d.ClutchKick * (T.ClutchEngage / 100)
		d.ClutchModulate = math.min((((kmh / T.SpeedEngage) / math.max(math.abs(d.CGear), 1))) - d.ClutchKick, 1)
		d.Clutch = if d.ClPressing then 1 else math.min(1 - d.ClutchModulate, 1)
	else
		d.Clutch = if not d.ClPressing and not d.Shifting then 0 else 1
	end
	if d.launch then
		d.Clutch = 1
	elseif d.ClPressing and not d.Shifting and d.CGear ~= 0 and not (d.ParkingGearEnabled and d.CGear == -2) then
		d.ClPressing = false -- launch control let go of the handbrake: the clutch bites
		d.Clutch = 0
	end
	if T.RemoveCreep and d.RPM < T.IdleRPM + (T.IdlePadding or 0) and d.IThrot < 0.1 and T.IdleRPM > 0 then
		d.Clutch = 1
	end

	-- torque (Detomiks' curves from the original)
	local x = d.RPM / 1000
	local NTorque, ETorque = 0, 0
	if T.Engine then
		local NIdle = f(T.IdleRPM / 1000, T.IdleTorque, T.PeakTorqueRPM / 1000, T.PeakTorque, T.PeakTorque, T.IdleTorqueCurve, x)
		local NRed = f(T.PeakTorqueRPM / 1000, T.PeakTorque, T.Redline / 1000, T.RedlineTorque, T.PeakTorque, 1 / T.RedlineTorqueCurve, x)
		NTorque = T.PeakTorque - NIdle - NRed
	end
	if T.Electric and T.E_BaseRPM then
		-- single-speed motor: full torque to E_BaseRPM, then constant power (E_PowerFall 1)
		ETorque = T.E_Torque * math.min(1, (T.E_BaseRPM / math.max(d.RPM, 1)) ^ T.E_PowerFall)
	elseif T.Electric then
		ETorque = T.E_Torque - f(T.E_TransitionRPM / 1000, T.E_Torque, T.E_Redline / 1000, T.E_RedlineTorque, T.E_Torque, T.E_Curve, x)
	end
	local hpCap = (if T.HPLimit > 0 then T.HPLimit else math.huge) * (5.252 / math.max(x, 1e-3))
	local total = math.clamp(NTorque + ETorque, T.IdleTorque, math.max(T.IdleTorque, hpCap))
	d.TQ = total
	d.HP = total * x / 5.252
	d.OutTorque = d.TQ * d.CurrentRatio * d.fFD * (d.feel.Power or 1) -- (SMOOTH mode had Power 0.8)
	if d.bogK > 0 then
		d.OutTorque *= 1 - G.BogDepth * math.min(d.stutter, 1.5) * d.bogK -- the launch stumble
	end
	local iComp = d.Center.LookVector.Y * d.cGrav * math.sign(d.CGear)
	d.OutTorque = d.OutTorque * math.max(1, 1 + iComp)

	-- wheels
	local on = if d.IsOn then 1 else 0
	local clutch = if d.ClPressing then 0 else 1
	local PBrakeV = if d.PBrake or d.CGear == -2 then 1 else 0
	-- standing still with no pedal (input.park): with no pedal there is no other brake at a standstill (road drag 0,
	-- regen grows with speed), so the car rolled down slopes and back and forth after a shove
	local parkV = if d.park then 1 else 0
	local bias = (T.Config == "AWD" and (T.TorqueVector + 1) / 2) or (T.Config == "FWD" and 0) or 1
	local tcsAny, absAny = false, false
	for _, data in d.wheels do
		local throt = d.GThrot
		local brake = d.GBrake
		local tqABS = 1
		if d.ABS and brake > 0 then
			tqABS = 1 - (math.min(math.max(0, math.abs(data.RotVelocityMagnitude * (data.Size.Y / 2) / (Units.Velocity_mdivs / 3.6) - data.WheelVelocityMagnitude / (Units.Velocity_mdivs / 3.6)) - T.ABSThreshold) / T.ABSGradient, 1) * (1 - (T.ABSLimit / 100)))
		end
		absAny = absAny or tqABS < 1
		local AV, BV = data.AV, data.BV
		if not AV or not BV then
			continue
		end
		if data.driven then
			-- differential
			local mult = 1
			local opp = data.Opposite
			if opp then
				local power = if data.isFront then T.FDiffPower else T.RDiffPower
				local coast = if data.isFront then T.FDiffCoast else T.RDiffCoast
				local pre = if data.isFront then T.FDiffPreload else T.RDiffPreload
				local avg = ((data.RotVelocityMagnitude / math.max(opp.RotVelocityMagnitude, 0.5)) - 1) * (pre / 10)
				mult = math.ceil(math.max(0, math.min(2, 1 - (((power / 100) * avg * d.GThrot) + ((coast / 100) * avg * (1 - d.GThrot))))) * 100) / 100
			end
			local tq = if data.isFront then (d.OutTorque * (1 - bias)) / math.max(d.fCount, 1) else (d.OutTorque * bias) / math.max(d.rCount, 1)
			local tqTCS = 1
			if d.TCS and throt > T.IdleThrottle / 100 then
				tqTCS = 1 - (math.min(math.max(0, math.abs(data.RotVelocityMagnitude * (data.Size.Y / 2) / (Units.Velocity_mdivs / 3.6) - data.WheelVelocityMagnitude / (Units.Velocity_mdivs / 3.6)) - T.TCSThreshold * (d.feel.TCSThreshold or 1)) / T.TCSGradient, 1) * (1 - (T.TCSLimit / 100)))
			end
			tcsAny = tcsAny or tqTCS < 1
			local tqOUT = (tq * 1.356 * Units.Torque_nm * throt * tqTCS * on * clutch) + (d.FlywheelEnergy / math.max(#d.driveList, 1))
			if tqOUT ~= tqOUT or tqOUT > 1e7 then
				tqOUT = 0 -- physics-death guard
			end
			setTorque(data, "lastAV", AV, tqOUT * mult)
			setSpin(data, AV, d.spLimit * math.sign(d.CGear))
			local regen = d.EBrakeForce * clutch * ((1 - throt) * (d.RPM / T.Redline))
			local drag = ((SURF[data.surface] or SURF.road).Drag + d.judder * G.JudderBrake) * (if data.isFront then d.FBrakeForce else d.RBrakeForce)
			if data.isFront then
				setTorque(data, "lastBV", BV, (d.FBrakeForce * brake * tqABS) + regen + drag + (d.PBrakeForceF * PBrakeV) + (d.ParkBrakeF * parkV))
			else
				setTorque(data, "lastBV", BV, (d.RBrakeForce * brake * tqABS) + regen + drag + (d.PBrakeForceR * PBrakeV) + (d.ParkBrakeR * parkV))
			end
		else
			setTorque(data, "lastAV", AV, 0)
			setSpin(data, AV, 0)
			local drag = (SURF[data.surface] or SURF.road).Drag * (if data.isFront then d.FBrakeForce else d.RBrakeForce)
			if data.isFront then
				setTorque(data, "lastBV", BV, (d.FBrakeForce * brake * tqABS) + drag + (d.PBrakeForceF * PBrakeV) + (d.ParkBrakeF * parkV))
			else
				setTorque(data, "lastBV", BV, (d.RBrakeForce * brake * tqABS) + drag + (d.PBrakeForceR * PBrakeV) + (d.ParkBrakeR * parkV))
			end
		end
	end
	d.tcsActive, d.absActive = tcsAny, absAny

	-- what the engine sounds like: never below idle, clutch slip when pulling away; single-speed:
	-- from road speed (CarFeelConfig.heardRpm, the same for everyone else's car), no steps
	local e = d.RPM
	if not d.geared then
		e = CarFeelConfig.heardRpm(d.Velocity.Magnitude / math.max(T.TopSpeed or 1, 1), d.GThrot)
	elseif (d.CGear == 1 or d.CGear == -1) and not d.Shifting then
		e = math.max(e, G.IdleRPM + (G.LaunchRPM - G.IdleRPM) * math.clamp(d.GThrot, 0, 1))
	end
	if d.limiting then
		e -= T.RevBounce * math.min(d.stutter, 1.5) -- the bounce you hear
	end
	if d.bogK > 0 then
		e = G.IdleRPM + (e - G.IdleRPM) * (1 - 0.55 * d.bogK) -- the revs sag, then catch
	end
	if d.hold or not d.IsOn then
		e = G.IdleRPM
	end
	d.engineRpm = math.max(e, G.IdleRPM)
end

-- Per-wheel surface under the tyres: friction x Grip (keeping the spike strip penalty that
-- DriveController applies) and the rolling drag used above.
local function surfaces(d)
	local T = d.T
	local model = d.model
	local filterSet = false
	local spiked = (model:GetAttribute("SpikedUntil") or 0) > workspace:GetServerTimeNow()
	local spike = if spiked then DriveConfig.Spike.Grip else 1
	local up = d.chassis.CFrame.UpVector
	local any = false
	for _, data in d.wheels do
		local w = data.Object
		local r = data.Size.Y / 2
		-- Tires cast this very ray after the last physics step (Shared/AChassis/WheelRay)
		local found, res = WheelRay.reuse(w, up, r + 0.7)
		if not found then
			if not filterSet then
				filterSet = true
				rayParams.FilterDescendantsInstances = { model.Parent or model, workspace.CurrentCamera }
			end
			res = WheelRay.cast(w, up, r + 0.7, rayParams)
		end
		if res then
			any = true
			data.surface = CarFeelConfig.surfaceOf(res)
		end
		local grip = (SURF[data.surface] or SURF.road).Grip
		data.grip = grip
		local want = math.clamp((if data.isFront then T.FTireFriction else T.RTireFriction) * grip * spike, 0, 2)
		local cpp = w.CurrentPhysicalProperties
		if math.abs(cpp.Friction - want) > 0.01 then
			w.CustomPhysicalProperties = PhysicalProperties.new(cpp.Density, want, cpp.Elasticity, T.TireFrictionWeight, cpp.ElasticityWeight)
		end
	end
	d.grounded = any
end

-- Put displaced wheels back (see WHEEL_FIX) to their RigRest poses (Drive.new).
local function wheelGuard(d, dt: number)
	local ch = d.chassis
	if not ch or not ch.Parent or ch.Anchored then
		return
	end
	local ccf = ch.CFrame
	local lock = math.max(d.SteerOuter or 0, d.SteerInner or 0)
	for _, data in d.wheels do
		local rest = data.restWheel
		if not rest then
			continue
		end
		local rel = ccf:ToObjectSpace(data.Object.CFrame)
		local dp = rel.Position - rest.Position
		local ax, rx = rel.RightVector, rest.RightVector
		local tilt = math.abs(math.deg(math.asin(math.clamp(ax.Y, -1, 1)) - math.asin(math.clamp(rx.Y, -1, 1))))
		local yaw = math.abs(math.deg(math.atan2(ax.Z, ax.X) - math.atan2(rx.Z, rx.X)))
		if yaw > 180 then
			yaw = 360 - yaw
		end
		local allowYaw = (if data.CanSteer > 0 then lock else 0) + WHEEL_FIX.Yaw
		local bad = math.abs(dp.X) > WHEEL_FIX.Side or math.abs(dp.Z) > WHEEL_FIX.Along or dp.Y < -WHEEL_FIX.Down
			or dp.Y > WHEEL_FIX.Up or tilt > WHEEL_FIX.Tilt or yaw > allowYaw
		data.badFor = if bad then (data.badFor or 0) + dt else 0
		if data.badFor >= WHEEL_FIX.Hold then
			data.badFor = 0
			d.wheelFixes += 1
			local lv, av = ch.AssemblyLinearVelocity, ch.AssemblyAngularVelocity
			for p, off in data.rest do
				if p.Parent then
					p.CFrame = ccf * off
				end
			end
			for p in data.rest do
				if p.Parent then
					p.AssemblyLinearVelocity = lv
					p.AssemblyAngularVelocity = av
				end
			end
		end
	end
end

local function readChoices(d)
	local m = d.model
	d.stutter = (d.feel.Stutter or 1) * (d.engine.Stutter or 1)
	local en = m:GetAttribute("Engine")
	if en ~= d.engineName then
		d.engineName = en
		d.engine = CarFeelConfig.engine(en)
	end
end

local function getCenter(d)
	local cF, cR = Vector3.zero, Vector3.zero
	local nF, nR = 0, 0
	for _, data in d.wheels do
		if data.isFront then
			cF += data.Object.Position
			nF += 1
		else
			cR += data.Object.Position
			nR += 1
		end
	end
	if nF == 0 or nR == 0 then
		return d.chassis.CFrame
	end
	cF /= nF
	cR /= nR
	return CFrame.lookAt(cR:Lerp(cF, 0.5), cF, d.chassis.CFrame.UpVector)
end

local function wheelOutput(d)
	d.maxSpin = 0
	local sum, count = 0, 0
	for _, data in d.wheels do
		local v = data.Object
		data.RotVelocityMagnitude = v.AssemblyAngularVelocity.Magnitude
		data.WheelVelocityMagnitude = v.AssemblyLinearVelocity.Magnitude
		local h = data.hist
		table.insert(h, data.RotVelocityMagnitude)
		if #h > 8 then
			table.remove(h, 1)
		end
		local avg = 0
		for _, a in h do
			avg += a
		end
		avg /= #h
		data.speedAvg = avg
		if data.driven then
			sum += avg
			count += 1
			d.maxSpin = math.max(d.maxSpin, avg)
		end
	end
	d.driveWheelSpeed = if count > 0 then sum / count else 0
end

function Drive.step(d, dt: number, input)
	if dt <= 0 then
		dt = 1 / 1000
	end
	dt = math.min(dt, 1 / 15)
	local w = d.weightB
	if not w or not w.Parent then
		return
	end
	d.Center = getCenter(d)
	d.Velocity = w.AssemblyLinearVelocity
	if d.Velocity ~= d.OldVelocity then
		d.Acceleration = (d.Velocity - d.OldVelocity) / dt
	end
	d.OldVelocity = d.Velocity
	d.speed = d.Velocity:Dot(d.Center.LookVector)

	readChoices(d)
	d.pedal = math.clamp(input.throttle or 0, 0, 1)
	d.IThrot = d.pedal ^ (d.feel.ThrottleCurve or 1)
	d.IBrake = math.clamp(input.brake or 0, 0, 1)
	d.GSteerT = math.clamp(input.steer or 0, -1, 1)
	d.PBrake = input.handbrake == true or input.hold == true
	d.gamepad = input.gamepad == true
	d.hold = input.hold == true
	d.park = input.park == true

	wheelOutput(d)
	surfaces(d)
	wheelGuard(d, dt)
	inputs(d, dt)
	steering(d, dt)
	d.autoAcc += dt
	if d.autoAcc >= 1 / 30 then
		d.autoAcc = 0
		if d.T.TransModes[1] == "Auto" and not d.hold then
			auto(d)
		end
	end
	gear(d)
	engine(d, dt, input.speedLimit)

	d.rpm = d.RPM
	d.gear = d.CGear
	d.shifting = d.Shifting
	d.throttle = d.GThrot
	d.brake = d.GBrake
	d.steer = d.GSteerC
end

function Drive.release(d)
	for _, data in d.wheels do
		if data.AV then
			data.AV.MotorMaxTorque = 0
			data.AV.AngularVelocity = 0
		end
		if data.BV then
			data.BV.MotorMaxTorque = if data.isFront then d.ParkBrakeF else d.ParkBrakeR
		end
		if data.SteerAttach0 then
			data.SteerAttach0.Orientation = Vector3.zero
		end
		-- written directly above: the next step must write again (setTorque / setSpin / steering)
		data.lastAV, data.lastBV, data.lastSpin, data.lastSteer = nil, nil, nil, nil
	end
end

return Drive
