local Tune = {}

	Tune.SaveHeatData		= true
	Tune.TireWearOn			= true
	Tune.Haptics			= "Controller"
	Tune.AmbientTemp		= workspace:GetAttribute("GlobalTemperature") or 22
	
	Tune.DirtBumps			= 100
	Tune.SandForce			= 20

	Tune.SmokeEffects				= "All"
	Tune.SmokeStressOffset			= 5
	Tune.SmokePollingRate			= 1/8
	Tune.TireMarkTransparencyLevels	= 5
	Tune.TireMarkTransparency		= .8

	Tune.FMinTemp			= 8
	Tune.FMaxTemp			= 100
	Tune.FMaxFriction		= 1.8
	Tune.FColdStats			= {.38, 11.7, .32}
	Tune.FHotStats			= {.96, 18.3, 1.05}
	Tune.FDirtLoss			= .1
	Tune.FDirtFadeRate		= .001
	Tune.FHeating			= .1
	Tune.FCooling			= .075
	Tune.FSpeedStress		= .06

	Tune.RMinTemp			= 8
	Tune.RMaxTemp			= 100
	Tune.RMaxFriction		= 1.8
	Tune.RColdStats			= {.65, 11.7, .54}
	Tune.RHotStats			= {.96, 18.3, 1.05}
	Tune.RDirtLoss			= .1
	Tune.RDirtFadeRate		= .001
	Tune.RHeating			= .012
	Tune.RCooling			= .005
	Tune.RSpeedStress		= .04

	Tune.TireFlex			= false
	Tune.ShowTF				= false

	Tune.FPressureForce		= 40
	Tune.FTireThickness		= 50
	Tune.FTireWeight		= 12.5

	Tune.RPressureForce		= 40
	Tune.RTireThickness		= 50
	Tune.RTireWeight		= 12.5

return Tune
