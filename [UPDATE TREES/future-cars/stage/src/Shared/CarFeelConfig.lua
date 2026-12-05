--!nonstrict
-- CarFeelConfig: every number behind how the Roadster drives, sounds and marks the road
-- (2026-10-20 "feel" pass; user: "much better engine sounds like engine speeding, changing
-- gears, spitting fire, tire marks on ground and stutter when a car changes gears", "have car
-- have different effects being on road vs grass", engine tiers, and Tesla-style drive modes).
-- 2026-10-28 (user: "remove flame and engine bursts in car, and make it so there arent gears anymore",
-- "that also means remove the smmooth, sport track", "save the burst flame vfx + sfx just in case. but
-- it should not be active"): the Roadster is an electric single-speed (Gearbox), every car drives with
-- one feel (Feel: the old SPORT mode's numbers; no Smooth / Track, no mode switch), and the exhaust
-- pops, flames and crackle are switched off (Exhaust.Enabled) with their numbers and code kept.
-- Read by AChassis/Tune + Drive (drivetrain, feel, surface grip), AChassis/Tires (marks, smoke,
-- surface sounds), EngineSoundController, ExhaustFxController, CarShakeController,
-- BlurController and the server's CarFxService.
--
-- How the pieces combine (all multiplicative):
--   shift time  = Gearbox.ShiftUpTime x Engines[tier].ShiftTime x Feel.ShiftTime (with a gearbox only)
--   pops/flames = Engines[tier].Pops/Flames x Feel.Pops (0 = never; only while Exhaust.Enabled)
--   loudness    = Engines[tier].Volume x Feel.Volume
-- The car model carries the engine as an attribute: "Engine" (tier id, set by the server's
-- progression code; missing = "Stock").

local CarFeelConfig = {}

local function id(n: number): string
	return "rbxassetid://" .. tostring(n)
end
CarFeelConfig.id = id

---------------------------------------------------------------------------------------------
-- Drivetrain (A-Chassis Tune + Drive). SINGLE-SPEED since 2026-10-28 (user: "make it so there arent
-- gears anymore"; the Roadster is electric): one forward ratio, so no shifts, torque cuts, rev limiter,
-- launch bog or engine-braking judder (Drive runs its gearbox and stutter only with 2+ ratios). The
-- motor (A-Chassis' Tune.Electric maths): full torque up to BaseShare of the redline, then falling as
-- (BaseShare x Redline / rpm) ^ PowerFall (1 = constant power, like a real EV), tuned so the car pulls
-- like the 4-speed did without its shifts (measured in CLAUDE.md). FinalDrive still comes from the
-- TopSpeed upgrade (redline = top speed) and torque from the Accel upgrade (launch = Accel x
-- LaunchGain), so upgrades keep their worth.
-- The 4-speed automatic it replaced (2026-10-20 .. 10-28) is kept below the line: its Ratios back
-- (2.4 / 1.65 / 1.25 / 1.0, Reverse 2.6) and BaseShare = nil (the TransitionRPM / RedlineTorque
-- curve) bring the gearbox, its shift schedule (Feel Up* / Down*) and its stutter back.
---------------------------------------------------------------------------------------------
CarFeelConfig.Gearbox = {
	Redline = 8000, -- motor rpm at top speed (x TopSpeedMargin)
	IdleRPM = 950, -- rpm heard at a standstill
	Ratios = { 1 }, -- forward ratios (relative): one = no gears
	Reverse = 1.08, -- the 4-speed's 2.6 over its 1st (2.4): the same pull in reverse
	LaunchGain = 1.84, -- launch acceleration = Accel attribute x this (1st gear on the 4-speed)
	BaseShare = 0.24, -- full torque up to this share of the redline...
	PowerFall = 1, -- ...then torque x (base rpm / rpm) ^ this
	-- the 4-speed (idle with one ratio) ---------------------------------------------------
	LaunchRPM = 3600, -- clutch-slip rpm when pulling away at full throttle in 1st / reverse
	TransitionRPM = 5200, -- torque flat up to here...
	RedlineTorque = 0.74, -- ...then falls to this share of peak at the redline
	ShiftUpTime = 0.15, -- s of torque cut on an up-shift (x tier x mode)
	ShiftDnTime = 0.12, -- s of the down-shift blip
	MinShiftGap = 0.35, -- s between automatic shifts (no hunting)
	RevBounce = 260, -- rpm the limiter drops before fuel comes back (lower gears only)
	TopGearSoftLimit = true, -- top gear never bounces off the limiter: a soft v-max governor
	-- Shift schedule (share of redline) by pedal position, in Feel below: upshift at
	-- lerp(UpLight, UpFull, throttle); downshift when the rpm falls under
	-- lerp(DownLight, DownFull, throttle) (kick-down with a heavy foot).
	-- Stutter (user: "add the stutter for engine when accelarating and decellerating"); every
	-- amount below is x Feel.Stutter x the engine tier's Stutter
	-- 2026-10-21 "make engine stutter a little less": every amount about a third lower
	ShiftLurch = 0.7, -- studs/s taken off as an up-shift cuts in (the body lurches forward)
	LimiterCut = 0.04, -- s of fuel cut per limiter bounce...
	LimiterOn = 0.07, -- ...and of fuel back on: a ~9 Hz rhythmic bounce at the top of a gear
	LimiterHoldMax = 0.2, -- s a floored up-shift may wait past its shift point for the limiter bounces
	BogTime = 0.2, -- s the engine bogs when the pedal is floored from a stop (not launch control)
	BogDepth = 0.3, -- share of torque lost at the start of the bog (it recovers over BogTime)
	JudderTime = 0.45, -- s of engine-braking judder after a lift-off / braking down-shift
	JudderHz = 11, -- pulses per second
	JudderBrake = 0.05, -- extra braking per pulse (x the brake force), fading out with the revs
	NoseDip = 0.2, -- rad/s of nose-down pitch rate given on each up-shift (box-inertia estimate)
	Squat = 0.05, -- and back up as the next gear bites
}

---------------------------------------------------------------------------------------------
-- Drive feel: one for every car (2026-10-28, user: "that also means remove the smmooth, sport
-- track"). These are the numbers of the old SPORT mode, the reference the car was tuned on; the
-- Tesla-style modes (2026-10-20 .. 10-28: Q / E, gamepad Y, the MODE button) are gone. SMOOTH was
-- ThrottleAccel 0.035, ThrottleCurve 1.7, Power 0.8, SteerSpeed 0.8, TCSThreshold 0.6, Volume
-- 0.72; TRACK ThrottleAccel 0.2, ThrottleCurve 0.85, SteerSpeed 1.25, TCSThreshold 1.3, Volume 1.12
-- and launch control (Launch = { RPM = 5600, MaxSpeed = 3 }: handbrake + gas at a stop).
---------------------------------------------------------------------------------------------
CarFeelConfig.Feel = {
	ThrottleAccel = 0.12, -- pedal rise per 1/60 s (A-Chassis ThrotAccel)
	ThrottleCurve = 1.0, -- pedal^curve
	SteerSpeed = 1.1, -- x Tune steering speeds
	TCSThreshold = 1.0, -- x Tune.TCSThreshold
	Volume = 1.0, -- x the engine tier's loudness
	Shake = 1.0, -- x the camera kicks (CarShakeController)
	Pops = 1.2, Crackle = 1.1, Blip = 1.0, -- the exhaust bursts (switched off: Exhaust.Enabled)
	-- the 4-speed's (idle with one ratio): shift time and nose dip (x Gearbox), the shift schedule
	-- (Gearbox), stutter (x every Gearbox stutter amount), limiter bounces before a floored
	-- up-shift, braking down-shifts under this share of the redline
	ShiftTime = 1.0, NoseDip = 1.0,
	UpLight = 0.55, UpFull = 0.98, DownLight = 0.3, DownFull = 0.62,
	Stutter = 1.0, LimiterHold = 1, BrakeDown = 0.5,
}

---------------------------------------------------------------------------------------------
-- Engine tiers: the SOUND and shift character of each purchasable engine (the progression
-- code owns the stats). Every id below loads in Studio (IsLoaded, TimeLength > 0, 2026-10-20).
--   on        loop(s) under load: { id, refRpm (rpm where PlaybackSpeed = 1), fromRpm, toRpm }
--             crossfaded by rpm (low, high); the off-throttle layer re-uses them through a
--             muffling EQ (DP VEXA's DynamicEngine does the same with its On/Off pairs)
--   idle      idle loop + its refRpm
--   limiter   one-shot of the rev limiter cutting in (nil = only the rpm bounce is heard)
--   crackle   overrun crackle loop (lift-off at high rpm, limiter)
--   pop       single backfire pops (shifts, lift-off) ; bov = blow-off on lift (turbo)
--   Rasp      0..1 DistortionSoundEffect on the load layers ; Volume = base loudness
--   ShiftTime x Gearbox.ShiftUpTime ; Pops / Flames = pop chance and flame size multipliers
-- Since 2026-10-28 (single-speed, bursts off): crackle, pop, Pops and Flames are kept but unused while
-- Exhaust.Enabled is false, and ShiftTime / Stutter only act with a gearbox. Every tier's loops are
-- heard at CarFeelConfig.heardRpm (road speed), so they rise in one smooth sweep.
---------------------------------------------------------------------------------------------
CarFeelConfig.EngineOrder = { "Stock", "Sport", "Race", "Hyper", "Aurora" }
CarFeelConfig.DefaultEngine = "Stock"
CarFeelConfig.Engines = {
	-- mild inline-six (raftre "rb26_in_on" low/high; DP VEXA's Supra engine pair)
	Stock = {
		label = "STOCK",
		on = { { id(1853832550), 3200, 0, 4600 }, { id(1853832702), 6000, 3600, math.huge } },
		idle = { id(84920197983206), 950 }, -- "2jz_supra_exh_idle" (DP VEXA Supra)
		limiter = nil,
		crackle = id(92668447575953), -- DP VEXA 240SX backfire loop
		pop = id(17865169434), -- "Backfire Pop" (DP VEXA Supra)
		bov = id(18609462234), -- DP VEXA Supra BOV
		Rasp = 0, Volume = 0.8, ShiftTime = 1.1, Pops = 0.7, Flames = 0.7, Turbo = 0.35, Stutter = 0.85,
	},
	-- SPORT and RACE use the STOCK engine's sound since 2026-10-31 (user: "use stock engine sound for sport
	-- and race"): Stock's loops, idle, crackle, blow-off, turbo whistle and loudness; each tier keeps its own
	-- shifts, stutter, pops and flames. Before: Sport = the Huracan twin-turbo (Tyudogg5 set: revloop
	-- 107926721142093 refRpm 6200, idle 80652339555077 @ 1000, crackle 86502356427205, bov 137814911844819,
	-- Rasp 0.18, Volume 0.65, Turbo 0.6); Race = the Huracan GT3 (JonathanRailsHoes set, Hyper's sound now:
	-- rev 82001843803967 refRpm 6400, idle 125206020865530 @ 1100, limiter 139921202301873, crackle
	-- 71553030580253, no bov, Rasp 0.3, Volume 0.97, Turbo 0). Their loudness ladder (2026-10-24, user:
	-- "sport should sound quitest, race should sound a little louder and the hyper should be loudest") is
	-- now Stock's level for both.
	Sport = {
		label = "SPORT",
		on = { { id(1853832550), 3200, 0, 4600 }, { id(1853832702), 6000, 3600, math.huge } }, -- = Stock
		idle = { id(84920197983206), 950 }, -- = Stock
		limiter = nil,
		crackle = id(92668447575953), -- = Stock
		pop = id(17865169434),
		bov = id(18609462234), -- = Stock
		Rasp = 0, Volume = 0.8, ShiftTime = 1.0, Pops = 0.8, Flames = 0.9, Turbo = 0.35, Stutter = 1.0,
	},
	Race = {
		label = "RACE",
		on = { { id(1853832550), 3200, 0, 4600 }, { id(1853832702), 6000, 3600, math.huge } }, -- = Stock
		idle = { id(84920197983206), 950 }, -- = Stock
		limiter = nil,
		crackle = id(92668447575953), -- = Stock
		pop = id(17865169434),
		bov = id(18609462234), -- = Stock
		Rasp = 0, Volume = 0.8, ShiftTime = 0.8, Pops = 1.45, Flames = 1.3, Turbo = 0.35, Stutter = 1.25,
	},
	-- the Huracan GT3 sound (Race's until 2026-10-31) since 2026-10-28 (user: "make hyper engine sound the same
	-- as race engine", then "only hyper should sound like race now"): its loops, idle, limiter, crackle, rasp and
	-- loudness, no RevScale; the tier keeps its own shifts, stutter, pops and flames. Before: a screaming
	-- V12 (Huracan_Spare "V12 low rev" 131681291577221 refRpm 3600 / 0-5200 and "V12 rev testing high"
	-- 100896132153450 refRpm 7000 / 4200+, layer gain 3.3 each), idle 80652339555077 @ 1000, Rasp 0.12,
	-- Volume 1.3, RevScale 1.12.
	Hyper = {
		label = "HYPER",
		on = { { id(82001843803967), 6400, 0, math.huge } }, -- "huracan gt3 rev"
		idle = { id(125206020865530), 1100 }, -- "huracan gt3 idle"
		-- the shop / garage rev plays this road voice (Shared/ShowcaseEngine VOICE; 2026-10-31, user: "all revs
		-- sound poor except the 1st two which are not supposed to sound better than last 2"); without it a tier
		-- revs its top loop by hand there (LOOP: Stock, Sport, Race)
		ShowcaseVoice = true,
		limiter = id(139921202301873),
		crackle = id(71553030580253),
		pop = id(17865169434),
		bov = nil,
		Rasp = 0.3, Volume = 0.97, ShiftTime = 0.7, Pops = 1.8, Flames = 1.6, Turbo = 0, Stutter = 1.4, -- 1.15 until 2026-10-24 (see Sport)
	},
	-- AURORA (2026-10-28, user: "for aurora engine make it futuristic, let me know what it sounds like too";
	-- the Roadster Aurora pass's own engine, Config.Cosmetics Engine "Aurora" = Hyper + 10 MPH): an electric /
	-- sci-fi voice instead of a combustion engine. Its layers play together (`stack`, no rpm crossfade) and take
	-- their pitch from ROAD SPEED, not the revs (lo .. hi = PlaybackSpeed at a standstill .. top speed): one
	-- smooth sweep with no gear steps, like an electric motor. No crackle, limiter bang, blow-off, turbo whistle
	-- or shift clunk (`voice`); shifts, stutter and the exhaust pops / flames are Hyper's. Every id is
	-- Roblox-licensed audio that loads here, measured 2026-10-28 (AudioPlayer:GetWaveformAsync + a Goertzel spectrum):
	--   whine  240323039 (the turbo whistle the jets already use: pure tones at 3.7-5.9 kHz) at x0.10-0.42 = an
	--          electric-motor whine from ~450 Hz at a crawl to ~2.4 kHz flat out (the file's slow pitch drift
	--          becomes a soft vibrato), through a flanger: the sci-fi shimmer
	--   body   9125674129 "Metallic Glow Constant Deep Ticking Bassy Hum 1" (Pro Sound Effects: 110 / 139 / 218 Hz)
	--          rising x0.8-1.5: a deep energy hum under the whine
	--   air    9116930984 "Mini Jet Car, Turbine Constants, Airy Whirring" (Pro Sound Effects: 70-140 Hz rumble +
	--          4.7 kHz whistle + air), quiet, x0.75-1.45: turbine rush that grows with speed
	--   idle   9116389843 "Magic Glow Constant Deep Ticking Bassy Hum 1" (Pro Sound Effects, 110-139 Hz)
	-- Gains bring each file (RMS -17 / -22 / -20 dB) to about the Race / Hyper loudness flat out.
	Aurora = {
		label = "AURORA",
		voice = "Aurora",
		ShowcaseVoice = true, -- the shop / garage rev plays this road voice (see Hyper)
		stack = true,
		on = {
			{ id = id(240323039), lo = 0.10, hi = 0.42, gain = 1.8, flange = { Depth = 0.45, Rate = 0.3, Mix = 0.55 } }, -- whine
			{ id = id(9125674129), lo = 0.8, hi = 1.5, gain = 2.5 }, -- deep energy hum
			{ id = id(9116930984), lo = 0.75, hi = 1.45, gain = 1.2 }, -- turbine air
		},
		idle = { id(9116389843), 1000 },
		-- (ShowcaseVolume 0.6, 2026-10-29 .. 10-31, quietened the shop's hand-made swell of the whine, user: "the
		-- actual engine is perfect just the showcase engine is kind of piercing"; the shop has played this very
		-- voice through Shared/EngineVoice since 2026-10-31, so it is gone)
		limiter = nil,
		crackle = nil,
		pop = id(17865169434),
		bov = nil,
		Rasp = 0, Volume = 0.97, ShiftTime = 0.7, Pops = 1.8, Flames = 1.6, Turbo = 0, Stutter = 1.4, -- (Hyper's shifts, pops, flames)
	},
}

function CarFeelConfig.engine(name: any)
	return CarFeelConfig.Engines[name] or CarFeelConfig.Engines[CarFeelConfig.DefaultEngine]
end

function CarFeelConfig.engineOf(model: Instance?)
	local n = model and model:GetAttribute("Engine")
	return CarFeelConfig.engine(n), (if CarFeelConfig.Engines[n] then n else CarFeelConfig.DefaultEngine)
end

-- Shared one-shots (DP VEXA unless noted)
CarFeelConfig.Sounds = {
	Shift = id(115081054169943), -- gear-change clunk (DP VEXA ShiftSound)
	Turbo = id(240323039), -- turbo whistle under boost (DP VEXA TUR_Turbo)
}

-- Engine sound mixing (EngineSoundController)
CarFeelConfig.EngineSound = {
	HearDistance = 260, -- other cars further than this are silent (and cost nothing)
	RollOffMin = 14, RollOffMax = 240, -- remote cars: inverse tapered rolloff
	OwnVolume = 0.62, RemoteVolume = 0.5,
	-- while your own car's radio plays (x the radio volume setting): your engine x RadioBoost,
	-- eased over RadioBoostTime s, so the full-volume 2D radio doesn't bury it (user 2026-10-23:
	-- "make it so the engine is louder when the radio is on"). Measured target: driving ~3 dB
	-- under the radio (was 7.7 dB under).
	RadioBoost = 1.7, RadioBoostTime = 0.3,
	IdleFadeRpm = { 1100, 2600 }, -- idle layer fades out over this rpm range
	OffVolume = 0.42, -- off-throttle layer loudness vs on
	OffPitch = 0.94, -- and slightly lower pitch (overrun)
	OffEq = { Low = 2, Mid = -6, High = -16 }, -- dB: the muffled overrun layer
	PitchMin = 0.36, PitchMax = 1.75,
	LoadRate = 9, -- 1/s: how fast the on/off crossfade follows the throttle
	LimiterDip = 0.35, -- volume dip while the limiter cuts fuel
	CrackleTime = 0.9, -- s of overrun crackle after a high-rpm lift
	OverrunMinRpm = 0.42, -- share of redline: below this the overrun burble has died away
	OverrunBurble = 0.45, -- crackle loudness while coasting on the overrun (x rpm, mode, tier)
	ShiftCrackle = 0.16, -- s of crackle as an up-shift cuts the fuel
	JudderDepth = 0.3, -- off-throttle layer volume dip on each judder pulse
	CrackleMinRpm = 0.68, -- share of redline for lift-off crackle / pops
	BovMinRpm = 0.55,
	TickRemote = 1 / 20, -- s between remote-car updates (own car every frame)
	-- single-speed (2026-10-28): the revs heard come from road speed, no gear steps (heardRpm below):
	-- idle at a standstill to SpeedRpm at top speed along k ^ SpeedCurve (k = speed / TopSpeed), and
	-- under throttle at least LaunchRpm x the throttle (pulling away flares like 1st gear did)
	SpeedRpm = 7600, SpeedCurve = 0.7, LaunchRpm = 3600,
}

-- The rpm the engine sounds at on a single-speed car (AChassis/Drive for your own car,
-- EngineSoundController for everyone else's): k = speed / TopSpeed, throttle 0..1.
function CarFeelConfig.heardRpm(k: number, throttle: number): number
	local ES, G = CarFeelConfig.EngineSound, CarFeelConfig.Gearbox
	local idle = G.IdleRPM
	local rpm = idle + (ES.SpeedRpm - idle) * math.clamp(k, 0, 1.3) ^ ES.SpeedCurve
	return math.min(math.max(rpm, idle + (ES.LaunchRpm - idle) * math.clamp(throttle, 0, 1)), G.Redline)
end

---------------------------------------------------------------------------------------------
-- Exhaust fire (ExhaustFxController). Anchors: every BasePart or Attachment named "Exhaust*"
-- in the car's visual, else the four rear ports "RearPort1..4" (X axis = outward normal).
-- An "Exhaust*" Attachment fires along its own LookVector... see ExhaustFxController.
---------------------------------------------------------------------------------------------
CarFeelConfig.Exhaust = {
	-- OFF since 2026-10-28 (user: "remove flame and engine bursts in car", then "save the burst flame vfx +
	-- sfx just in case. but it should not be active"): no pop flames, flash light or pop sounds
	-- (ExhaustFxController) and no crackle loop (EngineSoundController). The numbers below and the code
	-- are kept: true brings them back as they were.
	Enabled = false,
	-- a pop's flame (2026-10-27, user: "make it like a real flame", then "more like a flame shape, and
	-- shorter"; ExhaustFxController buildFlame): it streams for FlameTime s (a compact flame, ~1.5 studs)
	-- at the jet's speed range (studs/s) at intensity 1 (x the engine tier's Flames x the pop's power),
	-- FlameJetRate / FlameBodyRate particles per second per pipe (far cars FarShare of them; phones
	-- all of them, x the GRAPHICS particle level)
	-- (like the user's photo of two pops at night: compact billowing fireballs, tongues rising; the
	-- light holds FlashTime s)
	-- (then "more flame shaped and not last as long": shorter streams, more tongue, the light 0.08 s)
	FlameTime = 0.07,
	FlameSpeed = { 9, 15 },
	FlameJetRate = 130, FlameBodyRate = 60, FarShare = 0.5,
	FlashTime = 0.08,
	-- every pipe its own pop (user: "have some more variation between each of the 4"; firePop): it
	-- starts up to Stagger s after the others; on a pop of power p a pipe stays out with chance
	-- Skip x (1 - p) (one always fires)
	Stagger = 0.07, Skip = 0.5,
	LightRange = 11, LightBrightness = 4.5,
	Core = Color3.fromRGB(150, 190, 255), -- blue glow in the pipe's mouth
	Hot = Color3.fromRGB(255, 214, 140), -- yellow-white just out of it
	Mid = Color3.fromRGB(255, 150, 60), -- orange body
	Tip = Color3.fromRGB(255, 70, 20),
	Ash = Color3.fromRGB(110, 24, 6), -- the tongues' dark red ends
	Light = Color3.fromRGB(255, 140, 70),
	MaxDistance = 260, -- no flames rendered further away
	BurstGap = 0.05, -- s between the bangs of a multi-pop burst
	LimiterGap = 0.3, -- s: at most one limiter pop burst this often (launch control bangs away)
	-- event -> { pops, chance } (x engine Pops x mode Pops)
	Upshift = { 2, 1.0 }, Lift = { 3, 0.95 }, Limiter = { 2, 0.75 }, Downshift = { 2, 0.8 },
	Overrun = { 2, 0.7 }, -- a crackling series of spits while the revs fall on the overrun
	Blip = { 1, 0.9 }, -- a throttle tap at low revs (0.6 spat on 1 tap in 6 in Sport, 10-21)
	MinRpm = { Upshift = 0.4, Lift = 0.45, Limiter = 0, Downshift = 0.3, Overrun = 0.4, Blip = 0 },
	BurstGapMin = 0.18, -- s: at most one burst per car this often (no spam)
	-- (2026-11-21) pretend up-shifts on a body whose Shared/BodyKits row has `pops` (the Lambro Cyclone; user: "For the lambo i dont know
	-- if you still have the popping we had for gear shifting but can you add it to the lambo if we have it"; ExhaustFxController): the old
	-- 4-speed's shift points as shares of the car's top speed (1 / its ratios 2.4, 1.65, 1.25). A point pops once as the forward speed rises
	-- through it with the gas down, and again only after the speed has dropped PopRearm (share of top speed) under it. Enabled doesn't
	-- switch these off (it keeps every other pop off).
	PopShifts = { 1 / 2.4, 1 / 1.65, 1 / 1.25 },
	PopRearm = 0.05,
}

---------------------------------------------------------------------------------------------
-- FLY jets (ExhaustFxController; the user's night photo assets/reference/fly-vfx-reference.png)
---------------------------------------------------------------------------------------------
CarFeelConfig.Fly = {
	-- VAPOUR JETS (2026-10-27, user with video/The Ramp Roadster.mp4: "for the smoke reference how it
	-- looks in the video, not when it lands, but in the air how it comes out of the jets and how jets
	-- look"): every jet (FLY, side, flip, BOOST) is a pale icy-blue vapour stream, not a flame: dense
	-- and bright right at the nozzle (CoreLength), then a continuous stream (particles stretched
	-- along their flight, Orientation VelocityParallel + a NEGATIVE Squash: positive flattened them
	-- into discs across the stream) that widens and slows (Drag) into a feathery plume (sparse bigger
	-- WISPS round it) and fades out ~20 studs away. The JETS item tints it (Ice = this look); `fire`
	-- items (Inferno) keep their flames.
	-- (2026-10-27 later, user: "even jets on bottom look best, but still needs a little more force when
	-- its coming out": faster, a longer bright core, tighter and streakier at the nozzle)
	Vapor = {
		Hot = Color3.fromRGB(205, 236, 255), -- at the nozzle
		Cool = Color3.fromRGB(118, 178, 236), -- where it thins out
		CoreLength = 2.3, -- studs of dense bright vapour at the nozzle (was 1.7)
		Rate = 78, -- stream particles/s per nozzle (x FarShare beyond NEAR, x the particle setting)
		WispRate = 22, -- feathery wisps/s per nozzle
		Speed = 62, -- studs/s out of the nozzle (was 53) ...
		Drag = 1.8, -- ... slowing as it spreads: ~24 studs in Life
		Life = 0.65, -- s (shorter when the ground is nearer, so it never pours through it)
		Spread = 3.6, WispSpread = 9, -- degrees
		Stretch = -1.7, -- the stream's Squash at the nozzle (negative = along the flight; was -1.4)
		-- BOOST's thin vapour stream (ExhaustFxController buildBoost; on the road and in the air): when
		-- the chassis gets more than BoostAir studs over the ground while boosting (it rides ~1.9 up on
		-- the road; BoostAirRate per s in, 4x that out) it blasts out BoostBurst x faster (and denser),
		-- so it shoots out further, easing back to its own speed over BoostBurstTime s (user 2026-10-27:
		-- "when boosting off ground initially it should be coming out faster, then slow down to how fast
		-- it is now")
		BoostAir = 5, BoostAirRate = 10,
		BoostBurst = 2.2, BoostBurstTime = 0.6,
	},
	Reach = 40, -- studs: the ground cloud and the height scaling look this far down
	FlameMin = 1.8, FlameMax = 6, -- blue jet length (about a third of the hover height)
	FlameRate = 55, -- fire particles/s per nozzle (near only)
	SmokeRate = 44, -- column smoke particles/s per nozzle (x FarShare beyond 120 studs)
	SmokeSpeed = 28, -- studs/s the tight column pours down (lifetime is timed to reach the ground)
	SmokeLifeMax = 2.4, -- s
	CloudRate = 18, -- ground cloud puffs/s at the lowest hover (fewer higher up)
	CloudSize = 18, -- studs across the disc the cloud rolls out from
	CloudHeightRef = 16, -- hover height (studs) at which the cloud puffs are full size
	FarShare = 0.35,
	-- the underside lit by the jets while flying, in the JETS item's colour (2026-10-27, user: "make
	-- the glow under the flying car match the jet colour like the video"; it was this red-orange for
	-- every item): UnderGlow = Ice's shade (ExhaustFxController tints it per item like the other jet
	-- lights), UnderGlowFire = `fire` items' (Inferno) hot underside (red since 2026-10-27, user: "red
	-- jets look oranfge make it red"; was 255, 96, 40)
	UnderGlow = Color3.fromRGB(140, 200, 255),
	UnderGlowFire = Color3.fromRGB(255, 50, 38),
	UnderGlowBrightness = 3,
	UnderGlowRange = 6, -- short: lights the underbody, not the whole smoke column pink
	-- side thrusters low on each sill, mid-car (user 10-21: "add jets that come out of side of
	-- under car when going left and right. left ativates right jet and going right activates
	-- elft"). Driven by the car's own heading change while flying, so every client sees them
	-- for every car without replicating input (a full-lock air turn is ~1.5 rad/s).
	Side = {
		-- at each FRONT corner on the fender over the front wheel (assets/reference/side-jet-
		-- reference.png: "thats where the sides are supposed to go"), firing EXACTLY sideways and
		-- level (user 10-21, fly-vfx-reference-2.png: "need to be perfectly left and right not
		-- slanted"): a short blue flame into a soft plain-smoke plume. Visual-root space (car faces
		-- -Z, wheels on y = 0; front axle z -4.8, wheel centre x 3.2, radius 1.3).
		X = 3.7, Y = 1.9, Z = -4.3, -- studs: the right jet (the left one mirrors X)
		-- my own car fires them from the steer input (SteerMin .. SteerFull: off below, full above;
		-- 2026-10-27, user: "the side jets seem to come out delayed"), other cars from their turn rate
		SteerMin = 0.15, SteerFull = 0.6,
		YawMin = 0.1, YawFull = 0.85, -- rad/s of turn: off below, full strength above (was 0.12 / 1.1)
		EaseIn = 16, EaseOut = 9, -- 1/s (was 10 in / 5 out: they lingered after the turn)
		Length = 2.4, -- studs of flame at full strength (fire items)
		FlameRate = 30, -- fire particles/s at full (near only; fire items)
		-- the vapour jet (user 2026-10-27: "side jets need to come out with a lot more force like in
		-- referenced video", "need more smoke", "smoke needs to be condensed", then "it was better
		-- before ... just the bigger puff particles are too big when initially coming out of jet";
		-- ExhaustFxController sideStream / sideSmoke): a stream at Force x Fly.Vapor's speed for Life x
		-- its life with Drag (~28 studs), smoke puffs born small at the nozzle, a long bright core
		Scale = 0.85, -- x the core beam's widths (was 0.75)
		Rate = 1.5, -- x Fly.Vapor.Rate: the stream's particles at full (was 0.85)
		SmokeRate = 3.75, -- x Fly.Vapor.WispRate: the smoke puffs at full
		Force = 1.6, Life = 0.6, Drag = 1.6,
		CoreLength = 2.8, -- studs of bright core at full strength (vapour)
		Puff = 0, -- no puff blob at the nozzle (user: jets, not puffs)
	},
	-- FLIP jets (2026-10-26, user: "add proper jets for the flip"; the flip is AChassis/Arcade's):
	-- while the car turns over, each of the four under-car nozzles whose push drives that turn fires
	-- hard (rear ones for a front flip, front for a back flip, left for a roll right, a mix for
	-- diagonals), with an ignition burst and a whoosh as it starts. Read from the car's turn rate
	-- frame to frame (every client, every car; your own car only while it is flipping).
	Flip = {
		SpinMin = 4.5, -- rad/s about the pitch / roll axes where the jets start (air tilt is <= 2.6)
		SpinMinRemote = 5.5, -- other players' cars (a crash tumble spins 3-8)
		SpinFull = 9, -- full strength from here (a flip peaks at 12-16)
		EaseIn = 18, EaseOut = 7, -- 1/s
		Length = 4.5, -- studs of blue flame at full strength
		FlameRate = 70, -- fire particles/s per firing nozzle at full (near only)
		SmokeRate = 60, -- smoke per firing nozzle at full (x FarShare far away): curling trails
		SmokeLife = 0.6, -- s
		BurstFlame = 10, BurstSmoke = 6, -- particles from each firing nozzle as the flip starts
		Sound = "rbxassetid://112954561712691", -- the FLY ignition whoosh (DP VEXA blow-off), quicker
		SoundVolume = 0.6,
		SoundSpeed = 1.2,
		SoundRange = 260,
	},
}

---------------------------------------------------------------------------------------------
-- Tyre marks, smoke and per-surface behaviour (AChassis/Tires, Drive, TireFxController)
---------------------------------------------------------------------------------------------
CarFeelConfig.Skids = {
	Lifetime = 26, -- s a mark lasts (fades over the last FadeShare of it)
	FadeShare = 0.45,
	MaxMarks = 520, -- whole-client cap (oldest are recycled)
	MaxMarksPhone = 300,
	SegmentMin = 1.1, -- studs; segments get longer with speed (x SegmentPerSpeed)
	SegmentPerSpeed = 0.045,
	Width = 0.85, -- x tyre width
	Lift = 0.035, -- studs above the hit surface along its normal (no z-fight)
	Opacity = { 0.05, 0.45 }, -- decal transparency at full / light stress (x2 stacked grain decals)
	Color = Color3.fromRGB(16, 16, 17),
	BrakeDecel = 62, -- studs/s^2 of deceleration that marks the road (ABS braking)
	LandSpeed = 34, -- studs/s down onto the ground that leaves a landing mark + puff
	Range = 320, -- cars further than this make no tyre effects
	UpdateRate = 4, -- fade passes per second
	-- tyre smoke (user: "smoke for car needs to only happen when doing donuts ... not as extreme")
	Smoke = {
		HeavySlip = 30, -- studs/s of wheelspin / locked-wheel slide that counts as heavy (measured:
		-- a full-lock corner at 74 studs/s slips 8-10, ABS braking 20-22, a handbrake slide 50-200)
		LightAfter = 0.4, -- s of sustained heavy slip before any smoke (drifts, handbrake slides)
		LightBuild = 1.2, -- s more to reach the light rate
		LightRate = 8, -- particles/s per tyre: a light wisp
		BurnoutSpeed = 25, -- burnout: wheelspin over DonutSlip below this ground speed...
		DonutSlip = 22,
		DonutSpeed = 55, -- donut: circling faster than DonutYaw (rad/s) below this speed...
		DonutYaw = 0.9, -- (a floored full-lock circle measures 1.0-2.2 rad/s at ~45 studs/s)
		YawLat = 9, -- ...with the tyres scrubbing sideways at least this fast
		DonutAfter = 0.8, -- s of either before the thick smoke starts (was 1.8: "add more if they turn
		-- really sharp like donuts")
		LaunchAccel = 45, -- studs/s^2 pulling away from a stop: a short wisp...
		LaunchPuff = 3, -- ...of this many particles per driven rear tyre
		DonutBuild = 1.4, -- s more to reach the full rate
		-- cornering smoke (2026-10-21, user: "add a little smoke when player turns fast and add more if
		-- they turn really sharp"), from the car's cornering load = ground speed x yaw rate (studs/s^2;
		-- measured 10-21 on the flat strip (Stock, Sport): straight 0-5, lane change at ~95 studs/s
		-- peak 59 (mean 28), a gentle bend (steer 0.25) at ~105 peak 122 (mean 82), a full-lock
		-- corner at ~110 peak 177 (mean 127), a handbrake flick at ~87 peak 198, a floored donut
		-- peak 119 (mean 76; the donut smoke covers it). The first guesses (32 / 60) smoked on
		-- lane changes and gentle bends, so the wisp now starts above a gentle bend's peak.
		TurnMinSpeed = 20, -- studs/s: no cornering smoke when slower (donuts cover that)
		TurnAccel = 125, -- a fast turn starts a faint wisp here...
		TurnFull = 155, -- ...reaching TurnRate here
		TurnRate = 6, -- particles/s per rear tyre (fronts half)
		SharpAccel = 160, -- a really sharp turn (full lock at speed, handbrake flick) adds more...
		SharpFull = 200, -- ...up to SharpRate here
		SharpRate = 20,
		DonutRate = 42, -- particles/s per tyre: thick donut / burnout smoke
		MaxRate = 45,
		Ramp = 2.5, -- 1/s: rates ease in and out (no sudden big puffs)
	},
}

-- Per surface: Grip (x tyre friction), Drag (rolling resistance, x brake force per wheel),
-- Marks ("rubber" | "rut" | nil), MarkColor, Smoke (colour or nil), Debris (kicked-up bits),
-- Roll / Slide sounds (loop ids, nil = none; Slide replaces the asphalt screech),
-- RollPitch, Rumble (camera micro-shake while rolling, at speed).
local SCREECH = id(2458731104) -- DP VEXA Sound_road
CarFeelConfig.Surfaces = {
	road = {
		Grip = 1.0, Drag = 0, Marks = "rubber", Smoke = Color3.fromRGB(232, 232, 236),
		Roll = id(4471836491), RollVolume = 0.42, RollPitch = 1.0, -- DP VEXA body/road noise
		Slide = SCREECH, SlideVolume = 1.25, Rumble = 0,
	},
	metal = {
		Grip = 0.95, Drag = 0, Marks = "rubber", Smoke = Color3.fromRGB(232, 232, 236),
		Roll = id(4471836491), RollVolume = 0.5, RollPitch = 1.25,
		Slide = SCREECH, SlideVolume = 1.1, Rumble = 0.08,
	},
	wood = {
		Grip = 0.9, Drag = 0.01, Marks = "rubber", MarkColor = Color3.fromRGB(26, 22, 18), Smoke = Color3.fromRGB(220, 214, 204),
		Roll = id(9120074985), RollVolume = 0.7, RollPitch = 0.72, -- "Tires Cobblestones 4 (SFX)" pitched down: hollow plank rumble
		Slide = SCREECH, SlideVolume = 0.8, Rumble = 0.35,
	},
	-- (Grip 1 since 2026-10-26, user: "dont make the grass on the map slippery either"; was 0.68)
	grass = {
		Grip = 1.0, Drag = 0.04, Marks = "rut", MarkColor = Color3.fromRGB(46, 40, 24), Smoke = nil,
		Debris = { Color3.fromRGB(70, 104, 40), Color3.fromRGB(96, 74, 46) },
		Roll = id(3127764011), RollVolume = 0.5, RollPitch = 0.7, -- "Dirt Road Sound Effect" (DP VEXA Sound_dirt), soft
		Slide = id(95864537180257), SlideVolume = 0.9, -- "Tire grass skid/screech"
		Rumble = 0.55,
	},
	dirt = {
		Grip = 0.74, Drag = 0.05, Marks = "rut", MarkColor = Color3.fromRGB(70, 50, 32), Smoke = Color3.fromRGB(176, 140, 104),
		Dust = true,
		Roll = id(9126157118), RollVolume = 0.65, RollPitch = 1.0, -- "Vehicle Gravel Tire Pass By Constant No Engine 2 (SFX)"
		Slide = id(136296905927842), SlideVolume = 0.9, -- "brakeGravel"
		Rumble = 0.45,
	},
	sand = {
		Grip = 0.62, Drag = 0.12, Marks = "rut", MarkColor = Color3.fromRGB(150, 124, 84), Smoke = Color3.fromRGB(222, 200, 156),
		Dust = true,
		Roll = id(9126157118), RollVolume = 0.55, RollPitch = 0.82,
		Slide = id(3127764011), SlideVolume = 0.9, RollPitchSlide = 1.2,
		Rumble = 0.3,
	},
	snow = {
		Grip = 0.55, Drag = 0.06, Marks = "rut", MarkColor = Color3.fromRGB(180, 196, 206), Smoke = Color3.fromRGB(240, 248, 255),
		Roll = id(3127764011), RollVolume = 0.45, RollPitch = 1.15,
		Slide = id(3127764011), SlideVolume = 0.8, Rumble = 0.2,
	},
	water = {
		Grip = 0.5, Drag = 0.22, Marks = nil, Smoke = Color3.fromRGB(225, 238, 245), Splash = true,
		Roll = id(3127764011), RollVolume = 0.3, RollPitch = 0.55,
		Slide = nil, Rumble = 0.25,
	},
	ice = {
		Grip = 0.35, Drag = 0, Marks = nil, Smoke = Color3.fromRGB(240, 248, 255),
		Roll = id(4471836491), RollVolume = 0.3, RollPitch = 1.2, Slide = nil, Rumble = 0,
	},
}

local BY_MATERIAL = {}
for _, n in { "Plastic", "SmoothPlastic", "Slate", "Concrete", "Granite", "Brick", "Pebble", "Cobblestone", "Pavement", "Asphalt", "Marble", "Neon", "Basalt", "Rock", "CrackedLava", "Glass", "Fabric", "Carpet", "Cardboard", "Plaster", "Rubber", "Leather", "ClayRoofTiles", "RoofShingles", "Ceramic Tiles", "CeramicTiles" } do
	BY_MATERIAL[n] = "road"
end
for _, n in { "Metal", "DiamondPlate", "CorrodedMetal", "Foil" } do
	BY_MATERIAL[n] = "metal"
end
for _, n in { "Wood", "WoodPlanks" } do
	BY_MATERIAL[n] = "wood"
end
for _, n in { "Grass", "LeafyGrass" } do
	BY_MATERIAL[n] = "grass"
end
for _, n in { "Ground", "Mud" } do
	BY_MATERIAL[n] = "dirt"
end
for _, n in { "Sand", "Sandstone", "Salt", "Limestone" } do
	BY_MATERIAL[n] = "sand"
end
for _, n in { "Snow", "Glacier" } do
	BY_MATERIAL[n] = "snow"
end
BY_MATERIAL.Ice = "ice"
BY_MATERIAL.Water = "water"
-- MaterialVariant name keywords win over the base material ("DP Grass" on Grass, a "Dirt
-- Road" variant on Ground, a plank variant on Concrete, ...)
local VARIANT_WORDS = {
	{ "grass", "grass" }, { "lawn", "grass" }, { "turf", "grass" }, { "sand", "sand" }, { "beach", "sand" },
	{ "dirt", "dirt" }, { "mud", "dirt" }, { "gravel", "dirt" }, { "soil", "dirt" }, { "plank", "wood" },
	{ "wood", "wood" }, { "deck", "wood" }, { "metal", "metal" }, { "steel", "metal" }, { "snow", "snow" },
	{ "asphalt", "road" }, { "road", "road" }, { "concrete", "road" },
}
local variantCache = {}

-- Surface key for a raycast result (nil -> "road"); terrain uses its voxel material.
function CarFeelConfig.surfaceOf(res: RaycastResult?): string
	if not res then
		return "road"
	end
	local inst = res.Instance
	if inst and inst:IsA("BasePart") and inst.MaterialVariant ~= "" then
		local v = inst.MaterialVariant
		local hit = variantCache[v]
		if hit == nil then
			hit = false
			local low = string.lower(v)
			for _, w in VARIANT_WORDS do
				if string.find(low, w[1], 1, true) then
					hit = w[2]
					break
				end
			end
			variantCache[v] = hit
		end
		if hit then
			return hit
		end
	end
	return BY_MATERIAL[res.Material.Name] or "road"
end

---------------------------------------------------------------------------------------------
-- Camera micro-shake (CarShakeController): shift kicks and rough-surface rumble. Tiny
-- offsets layered after the driving camera; never steers the view. (The shift, judder and
-- limiter kicks only come with a gearbox: the single-speed car has the rumble alone.)
---------------------------------------------------------------------------------------------
CarFeelConfig.Shake = {
	ShiftKick = 0.055, -- studs of a single up-shift kick (x mode Shake)
	ShiftTime = 0.18,
	-- 0 (2026-11-03, user: "make the car not shaky at all when moving"): on grass, dirt and planks it moved the
	-- whole view up to 2 px at 23 Hz, the car with it. Was 0.035: studs at Rumble 1 at RumbleSpeed
	RumbleAmp = 0,
	RumbleSpeed = 70,
	RumbleFreq = 23, -- Hz
	FirstPerson = 0.6, -- multiplier in first person
	JudderAmp = 0.018, -- studs of camera jolt per engine-braking judder pulse
	LimiterKick = 0.012, -- studs per limiter bounce
}

---------------------------------------------------------------------------------------------
-- Hit pedestrians (PedHitController / RagdollService; user 10-21: "make it so player if gets hit
-- by a car flys and ragdolls and the other car gets hit too"). A player on foot hit by any car
-- (traffic, police, another player's car) above MinSpeed is launched along the car's travel
-- plus up, ragdolls for Time s, then gets back up. No damage, no death. The car that hit them
-- loses some speed, hops a little, thuds (the crash set) and shakes its driver's camera.
---------------------------------------------------------------------------------------------
CarFeelConfig.PedHit = {
	MinSpeed = 25, -- studs/s of the car relative to the person
	Pad = 1.3, -- studs around the car's box that count as touching
	ExitGrace = 1.2, -- s after getting out of a car before anything can hit you
	Cooldown = 1.0, -- s after getting up
	-- launch: car travel x Forward + away from the car's centre line x Side, + Up (+ per speed)
	Forward = 0.85,
	Side = 0.45,
	Up = 30,
	UpPerSpeed = 0.5, -- (10-21: 12 / 0.32 barely left the ground: ~3 studs at 70 studs/s)
	LaunchMax = 140, -- studs/s
	Spin = 8, -- rad/s tumble
	-- ragdoll time: TimeBase + speed x TimePerSpeed, clamped
	TimeBase = 1.7,
	TimePerSpeed = 0.012,
	TimeMin = 2.0,
	TimeMax = 3.2,
	-- the car that hit them
	CarLossBase = 0.06, -- share of its speed lost...
	CarLossPerSpeed = 0.0015, -- ...plus this per stud/s of impact
	CarLossMax = 0.3,
	CarHop = 3.5, -- studs/s up
	CarShake = 0.09, -- camera kick (studs) for its driver at 100 studs/s
	Severity = 0.55, -- crash-sound severity per stud/s (the set is for car crashes: lighter)
	HitVolume = 0.4, -- both hit sounds for the person on foot and anyone near (user: "make sfx when hit by car when you are out of car ... lower"); the driver's own car keeps its level
}

---------------------------------------------------------------------------------------------
-- Distance blur (BlurController): a gentle far-only depth of field while driving.
---------------------------------------------------------------------------------------------
CarFeelConfig.Blur = {
	-- sharp out to FocusDistance + InFocusRadius (~230 studs: the car, the road ahead, the next
	-- block), then the blur builds; the far city / boardwalk / hills (600+) read clearly soft
	-- (user: "for lighting add a blur far in distance", 2026-10-20 late)
	-- 2026-10-21: "more extreme" (sharp to ~130, 0.85) was then "way too extreme": settled between
	-- the two, sharp to ~170 studs, and it now also applies on foot (user: "should apply when
	-- walking too not just in car")
	-- then "blur radius further and not as strong still" (sharp to ~360, 0.4) was "i dont see any
	-- blur anymore": in between, sharp to ~260 studs
	FocusDistance = 140, -- studs (engine max 200)
	InFocusRadius = 120,
	FarIntensity = 0.55, -- at rest
	FarIntensitySpeed = 0.06, -- extra at top speed (driving only)
	NearIntensity = 0,
	FirstPerson = true, -- on in first person too (far only: the cabin and screen stay sharp; the
	-- user drove in first person and saw no blur at all)
	Fade = 2.5, -- 1/s
}

return CarFeelConfig
