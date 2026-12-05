local Tune = {}

Tune.LoadDelay		= 1
Tune.AutoStart		= false
Tune.AutoFlip		= true
Tune.Mobile			= true
Tune.FlipType		= "New"

Tune.FCamber		= -1
Tune.RCamber		= -1
Tune.FCaster		= 4
Tune.RCaster		= 0
Tune.FToe			= 0
Tune.RToe			= 0

Tune.Weight			= 1224
Tune.WeightBSize	= 
	{
		1802,
		1408,
		4551
	}

Tune.WeightDist		= 50
Tune.CGHeight		= .1
Tune.WBVisible		= false
Tune.GravComp		= 50
Tune.FWheelWeight	= 22
Tune.RWheelWeight	= 23
Tune.AxleSize		= 1.5
Tune.AxleDensity	= .1
Tune.CustomSuspensionDensity	= 0

Tune.SuspensionEnabled	= true

Tune.FSusStiffness	= 12.3
Tune.FSusDamping	= 3.9
Tune.FSwayBar		= 3.2

Tune.FSusLength		= 1
Tune.FPreCompress	= .2
Tune.FExtensionLim	= .5
Tune.FCompressLim	= .3

Tune.RSusStiffness	= 13.2
Tune.RSusDamping	= 4.4
Tune.RSwayBar		= 1.1

Tune.RSusLength		= 1
Tune.RPreCompress	= .2
Tune.RExtensionLim	= .5
Tune.RCompressLim	= .3

Tune.FSusAngle		= 80
Tune.FWsBoneLen		= 4
Tune.FWsBoneAngle	= 0
Tune.FAnchorOffset	= {
	-.4,
	-.5,
	0 }

Tune.FSpringOffset	= {
	-.4,
	0,
	0 }

Tune.RSusAngle		= 80
Tune.RWsBoneLen		= 4
Tune.RWsBoneAngle	= 0
Tune.RAnchorOffset	= {
	-.4,
	-.5,
	0 }

Tune.RSpringOffset	= {
	-.4,
	0,
	0 }

Tune.SusVisible		= false
Tune.SpringsVisible	= false
Tune.SusRadius		= .2
Tune.SusThickness	= .1
Tune.SusColor		= "Bright red"
Tune.SusCoilCount	= 6

Tune.SteeringType		= "Auto"
Tune.SteerRatio			= 15/1
Tune.LockToLock			= 2.6
Tune.Ackerman			= 1.1
Tune.SteerInner			= 39
Tune.SteerOuter			= 36
Tune.SteerSpeed			= .025
Tune.ReturnSpeed		= .05
Tune.ContlrSteerSpeed	= 0
Tune.ContlrReturnSpeed	= 0
Tune.MSteerUsesContlr	= true
Tune.SteerDecay			= 260
Tune.SteerSpeedDecay	= 260
Tune.MinSteer			= 25
Tune.MinSteerSpeed		= 60
Tune.MSteerExp			= 1
Tune.CSEnabled			= true
Tune.CSAmt				= 100
Tune.CSSteerThresh		= 10
Tune.CSSpeedThresh		= 10
Tune.FWSteer			= "None"
Tune.RSteerOuter		= 10
Tune.RSteerInner		= 10
Tune.RSteerSpeed		= 60
Tune.RSteerDecay		= 330
Tune.RSteerD				= 1000
Tune.RSteerP				= 50000
Tune.RSteerMaxTorque		= 20000
Tune.SteerSmoothing		= 3
Tune.PowerSteeringType	= "Old"
Tune.SteerD				= 1000
Tune.SteerP				= 50000
Tune.SteerMaxTorque		= 20000

Tune.CustomEngineCalculations	= true
Tune.Engine 		= true
Tune.PeakTorque				= 472
Tune.PeakTorqueRPM			= 6500
Tune.IdleRPM				= 1000
Tune.IdleTorque				= 148
Tune.IdleTorqueCurve		= 0.5
Tune.Redline				= 7000
Tune.RedlineTorque			= 415
Tune.RedlineTorqueCurve		= 0.6
Tune.ShiftRPM				= 6500
Tune.PeakRPM				= Tune.ShiftRPM
Tune.VVLTorque				= 22
Tune.VVLRPM					= 6000
Tune.VVLTime				= 500
Tune.VVLCurve				= 0.002
Tune.HPLimit				= 247

Tune.Electric		= false
Tune.E_Torque				= 150
Tune.E_TransitionRPM		= 2500
Tune.E_Redline				= 20000
Tune.E_RedlineTorque		= 205
Tune.E_Curve				= 0.84

Tune.Turbochargers	= 0
Tune.T_Boost			= 8.7
Tune.T_PeakRPM			= 5020
Tune.T_IdleBoost		= 1.2
Tune.T_Curve			= 0.2
Tune.T_Efficiency		= 5
Tune.T_Size				= 9.1
Tune.T_SpoolIncrease	= .06
Tune.T_SpoolDecrease	= .03

Tune.Superchargers	= 0
Tune.S_Boost			= 8
Tune.S_PeakRPM			= 5500
Tune.S_IdleBoost		= 6.1
Tune.S_IdleCurve		= 0.31
Tune.S_RedlineBoost		= 5.6
Tune.S_RedlineCurve		= 0.187
Tune.S_Efficiency		= 4.34
Tune.S_Response			= .1
Tune.IgnitionRPM	= 1200
Tune.IgnitionAccel	= 30
Tune.IgnitionMinRPM	= 800
Tune.ThrotAccel		= .05
Tune.ThrotDecel		= .2
Tune.BrakeAccel		= .1
Tune.BrakeDecel		= .2
Tune.RevBounce		= 200

Tune.OverRev		= false
Tune.RevAccel		= 180
Tune.RevDecay		= 30
Tune.RevDecayRPM	= 60
Tune.Flywheel		= 800
Tune.DumpMult		= 1.0
Tune.IdleThrottle	= 5
Tune.IdleDamping	= 4800
Tune.IdlePadding	= 800
Tune.RemoveCreep	= true
Tune.InclineComp	= 1.0

Tune.Config			= "RWD"
Tune.TorqueVector	= .2
Tune.FDiffPower		= 20
Tune.FDiffCoast		= 60
Tune.FDiffPreload	= 40
Tune.RDiffPower		= 20
Tune.RDiffCoast		= 60
Tune.RDiffPreload	= 40
Tune.TCSEnabled		= true
Tune.TCSThreshold	= 10
Tune.TCSGradient	= 10
Tune.TCSLimit		= 4
Tune.ESCEnabled		= true
Tune.ESCVector		= -0.2
Tune.ESCThreshold	= 0.85
Tune.ESCSpeed		= 30
Tune.ESCThrottle	= 60
Tune.ESCBrake		= 60

Tune.Clutch			= true
Tune.TransModes		= {"Semi"}
Tune.ClutchMode		= "New"
Tune.ClutchType 	= "Clutch"
Tune.Stall			= false
Tune.ClutchRel		= false
Tune.ClutchEngage	= 10
Tune.SpeedEngage 	= 40
Tune.ClutchRPMMult	= 1.0
Tune.TQLock 		= false
Tune.RPMEngage 		= 3500
Tune.CVTRPM			= 7000
Tune.CVTMaxRatio	= 6
Tune.CVTMinRatio	= 1
Tune.NeutralLimit	= false
Tune.NeutralRevRPM	= 5000
Tune.LimitClutch	= false
Tune.AutoShiftMode	= "Speed"
Tune.AutoShiftType	= "DCT"
Tune.AutoShiftVers	= "New"
Tune.AutoUpThresh	= -200
Tune.AutoDownThresh = 1400
Tune.ShiftThrot		= 100
Tune.ShiftUpTime	= 0.2
Tune.ShiftDnTime	= 0.1

Tune.FinalDrive		= 3.621
Tune.Ratios			= {
	3.18,
	0,
	2.95,
	2.1,
	1.65,
	1.175,
	0.95,
}

Tune.FDMult			= 1
Tune.SpeedLimit 	= 0
Tune.ReverseSpeed	= 40
Tune.SLimitGradient	= 2
Tune.SLimitBrake	= true
Tune.ExitBrake		= true
Tune.ABSEnabled		= false
Tune.ABSThreshold	= 3
Tune.ABSGradient	= 8
Tune.ABSLimit		= 0
Tune.BrakeForce		= 750
Tune.BrakeBias		= 0.65
Tune.PBrakeForce	= 2500
Tune.PBrakeBias		= 0
Tune.EBrakeForce	= 500

Tune.Peripherals = {
	MSteerWidth				= 67,
	MSteerDZone				= 10,
	ControlLDZone			= 5,
	ControlRDZone			= 5,
}

Tune.Controls = {
	ToggleTCS				= Enum.KeyCode.T,
	ToggleABS				= Enum.KeyCode.Y,
	ToggleCS				= Enum.KeyCode.U,
	ToggleTransMode			= Enum.KeyCode.M,
	Throttle				= Enum.KeyCode.Up,
	Brake					= Enum.KeyCode.Down,
	SteerLeft				= Enum.KeyCode.Left,
	SteerRight				= Enum.KeyCode.Right,
	Throttle2				= Enum.KeyCode.W,
	Brake2					= Enum.KeyCode.S,
	SteerLeft2				= Enum.KeyCode.A,
	SteerRight2				= Enum.KeyCode.D,
	ShiftUp					= Enum.KeyCode.E,
	ShiftDown				= Enum.KeyCode.Q,
	Clutch					= Enum.KeyCode.LeftShift,
	PBrake					= Enum.KeyCode.Space,
	
	MouseThrottle			= Enum.UserInputType.MouseButton1,
	MouseBrake				= Enum.UserInputType.MouseButton2,
	MouseClutch				= Enum.KeyCode.W,
	MouseShiftUp			= Enum.KeyCode.E,
	MouseShiftDown			= Enum.KeyCode.Q,
	
	MousePBrake				= Enum.KeyCode.LeftShift,
	
	ContlrThrottle			= Enum.KeyCode.ButtonR2,
	ContlrBrake				= Enum.KeyCode.ButtonL2,
	
	ContlrSteer				= Enum.KeyCode.Thumbstick1,
	
	ContlrShiftUp			= Enum.KeyCode.ButtonR1,
	ContlrShiftDown			= Enum.KeyCode.ButtonL1,
	
	ContlrClutch			= Enum.KeyCode.ButtonR1,
	
	ContlrPBrake			= Enum.KeyCode.ButtonB,
	
	ContlrToggleTMode		= Enum.KeyCode.DPadUp,
	
	ContlrToggleTCS			= Enum.KeyCode.DPadDown,
	
	ContlrToggleABS			= Enum.KeyCode.DPadRight,
	ContlrToggleCS			= Enum.KeyCode.DPadLeft,
}

return Tune
