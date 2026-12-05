--!nonstrict
-- AChassis/Tune: the Roadster's A-Chassis tune. Same field names and units as DP VEXA
-- Chassis' S14 tune (ServerStorage.Vehicles.S14.ECT), retuned for a fast AWD EV:
--   * A-Chassis' electric torque maths (instant torque). Since 2026-10-28 a single-speed EV
--     (user: "make it so there arent gears anymore"): one forward ratio, full torque up to
--     E_BaseRPM, then constant power (CarFeelConfig.Gearbox BaseShare / PowerFall). From the
--     2026-10-20 "feel" pass until then it was dressed as a combustion sports car (a 4-speed
--     automatic with shift cuts and a rev limiter, torque flat to E_TransitionRPM then
--     falling); those numbers stay in CarFeelConfig.Gearbox. "Old" auto-shift: brake at a
--     stop = reverse, like every arcade racer;
--   * heavier car (1700 kg-ish) and GravComp 90 (DP VEXA uses 50; our ramps and rockets
--     were built for strong gravity), springs and dampers scaled for that load;
--   * high tyre friction with a high FrictionWeight so the tyres, not the map's
--     SmoothPlastic roads, decide the grip.
-- Tune.forCar(model) returns a copy with the upgrade stats mapped in (VehicleService copies
-- Config.stats onto the car as TopSpeed / Accel / GripScale attributes):
--   TopSpeed (studs/s)  -> FinalDrive, so the motor's redline in top gear is the top speed
--   Accel (studs/s^2)   -> E_Torque, so the launch (first gear) = Accel x LaunchGain
--   GripScale           -> tyre friction and a little more steering at speed

local Units = require(script.Parent:WaitForChild("Units"))
local CarFeelConfig = require(script.Parent.Parent:WaitForChild("CarFeelConfig"))
local G = CarFeelConfig.Gearbox

local Tune = {}

-- Rig geometry (Roadster visual: wheel centres x = +-3.2, z = -4.8 / 5.0, radius 1.3) ------------
Tune.Rig = {
	WheelX = 3.2,
	FrontZ = -4.8,
	RearZ = 5.0,
	WheelRadius = 1.3,
	WheelWidth = 0.9,
	ChassisY = 1.85, -- chassis centre above the road at rest (= RideHeight attribute)
	Collider = Vector3.new(7.0, 1.9, 15.4), -- main body box, centred on the chassis
	Cabin = { Size = Vector3.new(4.6, 1.2, 7.0), Offset = Vector3.new(0, 1.55, 0.3) }, -- canopy box
	AxleSize = 0.6,
	AxleDensity = 0.1,
	PivotY = -0.15, -- swing-arm pivot height relative to the wheel centre
	SpringInset = 0.45, -- spring bottom this far inboard of the wheel centre
	-- swing-arm hinge stops, degrees from the build pose (2026-10-29; user: "my wheel in game right
	-- now is messed up"): the spring's MinLength stops an arm 5.7 up and its MaxLength 8.2 down,
	-- and these sit just past that. Without them a hard hit could push an arm past ~16 up, where
	-- the spring's two ends meet and its push turns the arm UP: it then rested 36 up with the wheel
	-- 2.3 studs up inside the body (geometry: backups\2026-10-29-wheel\arm_geom.py)
	SusStop = { Up = 9, Down = 11 },
}

Tune.LoadDelay = 0
Tune.AutoStart = true
Tune.AutoFlip = true
Tune.FlipType = "New"
Tune.FlipAfter = 1.5 -- seconds on its side or roof (and slow) before the flip gyro rights it

-- Wheel alignment
Tune.FCamber = -1
Tune.RCamber = -1
Tune.FToe = 0
Tune.RToe = 0

-- Weight and balance
Tune.Weight = 1700 -- A-Chassis mass units (x Units.Mass_kg = studs mass): about 77 for the whole car
Tune.WeightBSize = { 1900, 900, 4200 } -- mm
Tune.WeightDist = 48 -- % on the front axle
Tune.CGHeight = -0.35 -- studs above the chassis centre (low: battery floor)
Tune.WBVisible = false
Tune.GravComp = 90 -- the car feels this gravity (studs/s^2); workspace.Gravity is compensated per part
Tune.FWheelWeight = 30
Tune.RWheelWeight = 32

-- Suspension (legacy A-Chassis swing arm: hinge inboard, coil spring at the wheel)
Tune.SuspensionEnabled = true
Tune.FSusStiffness = 30
Tune.FSusDamping = 7.2
Tune.FSusLength = 1
Tune.FPreCompress = 0.2
Tune.FExtensionLim = 0.5
Tune.FCompressLim = 0.35
Tune.FSusAngle = 80
Tune.FWsBoneLen = 4
Tune.RSusStiffness = 32
Tune.RSusDamping = 8
Tune.RSusLength = 1
Tune.RPreCompress = 0.2
Tune.RExtensionLim = 0.5
Tune.RCompressLim = 0.35
Tune.RSusAngle = 80
Tune.RWsBoneLen = 4
Tune.SusVisible = false
Tune.SpringsVisible = false

-- Steering
Tune.SteeringType = "Auto"
Tune.SteerRatio = 14 / 1
Tune.LockToLock = 2.4
Tune.Ackerman = 1.1
Tune.SteerSpeed = 0.05
Tune.ReturnSpeed = 0.08
Tune.ContlrSteerSpeed = 0.06
Tune.ContlrReturnSpeed = 0.09
Tune.SteerDecay = 300 -- speed at which steering is down to MinSteer
Tune.SteerSpeedDecay = 400
Tune.MinSteer = 20
Tune.MinSteerSpeed = 60
Tune.CSEnabled = true -- counter-steer assist (holds drifts)
Tune.CSAmt = 100
Tune.CSSteerThresh = 10
Tune.CSSpeedThresh = 10
Tune.FWSteer = "None"
Tune.RSteerOuter = 10
Tune.RSteerInner = 10
Tune.RSteerSpeed = 60
Tune.RSteerDecay = 330
Tune.SteerSmoothing = 3
Tune.PowerSteeringType = "New" -- AlignOrientation (the S14 used the deprecated BodyGyro)

-- Powertrain: electric only
Tune.CustomEngineCalculations = false
Tune.Engine = false
Tune.Electric = true
Tune.PeakTorque = 0
Tune.PeakTorqueRPM = 6000
Tune.IdleRPM = 0
Tune.IdleTorque = 0
Tune.IdleTorqueCurve = 0.5
Tune.Redline = 16000
Tune.RedlineTorque = 0
Tune.RedlineTorqueCurve = 0.6
Tune.ShiftRPM = 16000
Tune.VVLTorque = 0
Tune.VVLRPM = 6000
Tune.VVLTime = 500
Tune.VVLCurve = 0.002
Tune.HPLimit = 0
Tune.E_Torque = 300 -- lb-ft, replaced by forCar
Tune.E_TransitionRPM = G.TransitionRPM
Tune.E_Redline = G.Redline
Tune.E_RedlineTorque = 110 -- replaced by forCar (G.RedlineTorque x E_Torque)
Tune.E_Curve = 0.84
-- single-speed (Drive): full torque to E_BaseRPM, then x (E_BaseRPM / rpm) ^ E_PowerFall; nil = the
-- E_TransitionRPM / E_RedlineTorque / E_Curve curve above (the 4-speed's)
Tune.E_BaseRPM = if G.BaseShare then G.BaseShare * G.Redline else nil
Tune.E_PowerFall = G.PowerFall or 1
Tune.Turbochargers = 0
Tune.Superchargers = 0
Tune.IgnitionRPM = 0
Tune.IgnitionAccel = 30
Tune.IgnitionMinRPM = 0
Tune.ThrotAccel = 0.12 -- per 1/60 s: instant EV pedal
Tune.ThrotDecel = 0.25
Tune.BrakeAccel = 0.15
Tune.BrakeDecel = 0.3
Tune.RevBounce = G.RevBounce
Tune.OverRev = false
Tune.RevAccel = 900
Tune.RevDecay = 120
Tune.RevDecayRPM = 60
Tune.Flywheel = 1600 -- rpm smoothing (800 let the rpm lag the wheels by 2000+ in 1st)
Tune.DumpMult = 1.0
Tune.IdleThrottle = 0
Tune.IdleDamping = 4800
Tune.IdlePadding = 800
Tune.RemoveCreep = true
Tune.InclineComp = 1.0

-- Drivetrain: AWD, 70% rear
Tune.Config = "AWD"
Tune.TorqueVector = 0.4
Tune.FDiffPower = 20
Tune.FDiffCoast = 60
Tune.FDiffPreload = 40
Tune.RDiffPower = 30
Tune.RDiffCoast = 60
Tune.RDiffPreload = 40
Tune.TCSEnabled = true
Tune.TCSThreshold = 16 -- km/h of wheel slip before TCS cuts power (a bit of slide allowed)
Tune.TCSGradient = 12
Tune.TCSLimit = 12
Tune.ESCEnabled = false

-- Transmission
Tune.Clutch = false
Tune.TransModes = { "Auto" }
Tune.ClutchType = "Clutch"
Tune.ClutchEngage = 10
Tune.SpeedEngage = 40
Tune.AutoShiftMode = "Speed"
Tune.AutoShiftType = "DCT"
Tune.AutoShiftVers = "Old"
Tune.AutoUpThresh = -150
Tune.AutoDownThresh = 1400
Tune.ShiftThrot = 100
Tune.ShiftUpTime = G.ShiftUpTime -- x engine tier x Feel (Drive reads them per shift; a gearbox only)
Tune.ShiftDnTime = G.ShiftDnTime
Tune.FinalDrive = 12 -- replaced by forCar
Tune.Ratios = { G.Reverse, 0 } -- reverse, neutral, then 1st..top from CarFeelConfig
for _, r in G.Ratios do
	table.insert(Tune.Ratios, r)
end
Tune.FDMult = 1
Tune.SpeedLimit = 0
Tune.ReverseSpeed = 40
Tune.SLimitGradient = 2
Tune.SLimitBrake = true

-- Brakes
Tune.ABSEnabled = true
Tune.ABSThreshold = 3
Tune.ABSGradient = 8
Tune.ABSLimit = 0
Tune.BrakeForce = 3400 -- replaced by forCar (BrakeDecel)
Tune.BrakeBias = 0.6
Tune.PBrakeForce = 4000 -- handbrake: rear only, enough to lock the rears for a drift
Tune.PBrakeBias = 0
Tune.EBrakeForce = 250 -- regen drag off throttle (raw torque units, as in the original)

-- Tyres (A-Chassis Tires plugin): friction at working temperature, x GripScale
Tune.FTireFriction = 1.6
Tune.RTireFriction = 1.5
Tune.TireFrictionWeight = 3
Tune.GripFriction = 0.6 -- share of GripScale's gain that reaches the friction

-- Upgrade mapping
Tune.LaunchGain = G.LaunchGain -- launch acceleration (first gear) = Accel attribute x this (2.0 on the 2-speed)
Tune.TopSpeedMargin = 1.02
Tune.BrakeDecel = 105 -- studs/s^2 of full braking
Tune.DefaultTopSpeed = 120
Tune.DefaultAccel = 38

-- Total mass of the rig in studs mass units (used for torque/brake mapping and the arcade forces).
function Tune.mass(t)
	return t.Weight * Units.Mass_kg
end

-- A copy of the tune for this car's upgrade attributes.
function Tune.forCar(model: Model?)
	local t = table.clone(Tune)
	t.Ratios = table.clone(Tune.Ratios)
	local top = (model and model:GetAttribute("TopSpeed")) or Tune.DefaultTopSpeed
	local accel = (model and model:GetAttribute("Accel")) or Tune.DefaultAccel
	local grip = (model and model:GetAttribute("GripScale")) or 1
	-- (2026-11-21, user of the V2: "v2 should have better traction ... so faster accelorating cars") the body's traction x the tyres' friction
	-- weight: their friction counts that much more against the road's (Config.stats traction, the car attribute Traction)
	local traction = (model and model:GetAttribute("Traction")) or 1
	local r = Tune.Rig.WheelRadius
	local wDia = 2 * r
	local topRatio = t.Ratios[#t.Ratios]
	local firstRatio = t.Ratios[3]
	-- top speed (studs/s) = redline (rpm) * pi * wheel diameter / (60 * ratio * FD)
	t.FinalDrive = t.E_Redline * math.pi * wDia / (60 * topRatio * top * Tune.TopSpeedMargin)
	-- launch: wheel torque = E_Torque * 1.356 * Units.Torque_nm * ratio * FD = a * M * r
	local m = Tune.mass(t)
	local launch = accel * Tune.LaunchGain
	t.E_Torque = launch * m * r / (1.356 * Units.Torque_nm * firstRatio * t.FinalDrive)
	t.E_RedlineTorque = t.E_Torque * G.RedlineTorque
	-- brakes: 4 wheels, BrakeForce * 9.80665 * Force_N each (split by bias) = decel * M * r
	t.BrakeForce = Tune.BrakeDecel * m * r / (2 * 9.80665 * Units.Force_N)
	t.GripScale = grip
	local f = 1 + (grip - 1) * Tune.GripFriction
	t.FTireFriction = Tune.FTireFriction * f
	t.RTireFriction = Tune.RTireFriction * f
	t.SteerDecay = Tune.SteerDecay * (1 + (grip - 1) * 0.5)
	t.TireFrictionWeight = Tune.TireFrictionWeight * traction
	t.TopSpeed = top
	t.Accel = accel
	t.Traction = traction
	-- (2026-11-21) the body's BOOST: x on Boost.Accel and TopSpeedBonus (Config.stats boostScale, the car attribute BoostScale; Arcade)
	t.BoostScale = (model and model:GetAttribute("BoostScale")) or 1
	return t
end

return Tune
