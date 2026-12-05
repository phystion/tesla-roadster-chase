--!strict
-- DriveConfig: the base driving feel, shared by CarPhysics (client player cars, server
-- police/AI), VehicleService, DriveController, CameraController and the visuals.
-- Upgrade-dependent numbers (top speed, acceleration, grip multiplier, rocket time and
-- recharge) come from Config.stats(levels); VehicleService copies them onto the car as
-- attributes (TopSpeed, Accel, GripScale, RocketSeconds, RocketRecharge), and the values
-- below are the fallbacks for cars without them (police, AI).
-- Units: studs, seconds, studs/s, studs/s^2. Gravity is workspace.Gravity (196.2).

local DriveConfig = {
	-- Chassis: an invisible block about the size of the Roadster body, hovering on four
	-- raycast probes placed at the wheels (Visuals: wheel centres x = +-3.2, z = -4.8 / 5.0).
	ChassisSize = Vector3.new(7, 1.6, 14.6),
	RideHeight = 2.2, -- chassis centre above the road; the visual model sits RideHeight below it
	Probes = {
		FL = Vector3.new(-3.2, 0, -4.8),
		FR = Vector3.new(3.2, 0, -4.8),
		RL = Vector3.new(-3.2, 0, 5.0),
		RR = Vector3.new(3.2, 0, 5.0),
	},
	ProbeLength = 9, -- probes see this far below the ride height (landing cushion)
	ContactSlack = 1.4, -- within this much of the ride height the wheels count as on the road
	Density = 0.9,

	-- Longitudinal
	TopSpeed = 120, -- fallback; Config.stats().topSpeed for players
	Accel = 38, -- fallback; Config.stats().accel
	AccelScale = 1.3, -- punchier launch than the raw stat (0-120 in about 3.5 s)
	AccelFalloff = 0.5, -- acceleration fades by this share approaching top speed
	Brake = 120,
	ReverseSpeed = 36,
	Coast = 9,
	OverSpeedDecel = 50, -- above the speed cap (after a rocket, spikes) speed bleeds at this rate
	AirDrag = 0.08, -- per second, share of speed lost in the air

	-- Steering and grip
	TurnRate = 2.25, -- rad/s at low and medium speed
	TurnRateAtMax = 1.3, -- rad/s at top speed
	TurnFullAt = 10, -- studs/s needed for full turn rate
	SteerResponse = 8,
	AirSteer = 0.3, -- share of the turn rate available in the air
	Grip = 210, -- LinearVelocity force per unit mass on the road (lateral grip)
	AirGrip = 10,
	MaxHeadingSlip = math.rad(28),

	-- Suspension
	HoverK = 110, -- spring 1/s^2
	HoverC = 18, -- damping 1/s
	MaxSupportG = 5,
	Lean = 0.003, -- body roll per (rad/s * stud/s)
	Squat = 0.0012, -- body pitch per stud/s^2

	-- Ground following
	MinGroundNormalY = 0.55, -- steeper than this is a wall unless it is a Stick surface
	UpRateGround = 12,
	UpRateStick = 26,
	UpRateAir = 2.5,
	AirPitch = 0.35, -- share of the flight path angle the nose follows in the air
	AlignResponsiveness = 32,
	AlignMaxAngular = 12,

	-- Stick surfaces (CollectionService tag "Stick"): gravity follows the surface normal
	StickGravity = 1.15, -- x workspace.Gravity, pulling into the surface
	StickGrace = 0.35, -- seconds after the last Stick contact that gravity still follows it
	StickBlockAfterRocket = 0.45,
	StickMaxSupportG = 9, -- loops need the curve's centripetal push on top of gravity
	StickAssist = 2.5, -- 1/s: heading eases onto the Stick part's own axis when within StickAssistAngle
	StickAssistAngle = math.rad(25),
	AirGravity = 0.85, -- x gravity in the air (a touch floaty for jumps)

	-- Rocket boost jump (Space / A / ROCKET): off the current surface, then a sustained
	-- lift and forward push for Config.stats().rocketSeconds.
	Rocket = {
		LaunchSpeed = 52, -- studs/s added along the surface normal
		Lift = 0.6, -- x gravity, upward, while the rocket burns (peak about 25 studs, ~2 s of air)
		SpeedBonus = 18, -- instant forward kick
		Accel = 70, -- extra forward acceleration while burning
		SpeedCap = 1.3, -- x top speed while burning
		Coyote = 0.25, -- may still fire this long after leaving the ground
		Seconds = 1.6, -- fallbacks
		Recharge = 8,
	},

	-- Legacy CarPhysics.roll (police API only; the Roadster has air tilt instead, AChassis.AirControl)
	Roll = {
		Time = 0.6,
		SideSpeed = 26,
		MinHeight = 2.5,
	},

	-- Road spikes (car attribute SpikedUntil = workspace:GetServerTimeNow() deadline)
	Spike = { TopSpeed = 0.55, Grip = 0.4, Wobble = 0.22 },

	-- Crashes (CarPhysics.crash / wreck). Closing speed below WreckSpeed = a bump; above it the
	-- car "almost ragdolls": a free rigid-body tumble, then back on its wheels.
	Crash = {
		WreckSpeed = 60, -- studs/s (~75 mph) of closing speed, or of speed lost hitting a wall
		ViolentAbove = 70, -- WreckSpeed + this = the most violent tumble
		BumpSpeedKeep = 0.7, -- share of speed kept by a bump
		BumpKick = 0.6, -- share of the impulse applied as a sideways bounce
		BumpGrip = 0.35, -- grip while the bump plays out, so the bounce reads
		BumpLooseTime = 0.25,
		BodyHeight = 4.4, -- collider height while tumbling (the car's body, not the hover slab)
		Friction = 0.7,
		Elasticity = 0.15,
		KeepVelocity = 0.7, -- share of the car's velocity carried into the tumble
		PopUp = { 10, 26 }, -- upward kick, gentle .. violent (studs/s)
		Spin = { 4, 10 }, -- tumble rate, gentle .. violent (rad/s)
		SettleSpeed = 4, -- at rest below this...
		SettleSpin = 1.2, -- ...and this angular speed...
		MinSeconds = 1.2, -- ...after at least this long: back on the wheels
		MaxSeconds = 4,
	},

	-- Server sanity checks (VehicleService)
	Sanity = {
		Window = 1, -- seconds per check
		SpeedSlack = 1.45, -- x the car's speed cap
		SpeedExtra = 70, -- plus this (rockets, ramps, lag)
		MaxRise = 170, -- studs/s upward
		TeleportStep = 160, -- studs in one 0.25 s sample is a teleport
		Strikes = 2,
		Grace = 2, -- seconds after a server move with no checks
	},

	AiSpeed = 60, -- autopilot default

	-- Player Roadster on the A-Chassis rig (Shared/AChassis; drivetrain numbers are in
	-- AChassis/Tune). These are the arcade extras AChassis/Arcade adds on top of real
	-- wheel physics. Gravity here is AChassis Tune.GravComp (90), not workspace.Gravity.
	-- Rocket.Seconds/Recharge/Coyote, Spike and Crash.WreckSpeed above still apply.
	AChassis = {
		-- (no ROCKET jump any more, 2026-10-20: "it should just be fly and boost - > fly is space")
		-- How each meter refills, by device and by where the car is (Ground = wheels down: 2+ touching, a wall ride counts; on foot too; Air = the rest).
		-- A number = seconds after its button is let go or it runs out. In the air a finger still on the button keeps it waiting until let go; on the ground
		-- it doesn't (user, 2026-11-04: "holding the boost button or fly button , it never recharges in ground that should not happen"): it refills under the
		-- finger and fires again at MinStart. 0 = at once, finger or not. false = not there. A full meter takes each one's Recharge.
		-- Touch = a phone or tablet (SettingsController.touchDevice), Other = PC, console.
		-- (2026-11-04, user: "make it so the fly/boost recharges not just on ground the delay starts from when you let go of the button. for mobile/tablet
		-- the boost should recharge when on ground", then "fly should be like boost on ground for refill, but also fly in air can be refilled timer right
		-- after letting go". The 10:34Z publish had Ground 0, Air false for all four: "Yes, start on landing"; before that 0.6 and 0.8 everywhere. FLY's Air 0
		-- for part of the same day: "theres still no delay when the fly refereshes and its too fast".)
		Refill = {
			Touch = {
				Boost = { Ground = 0, Air = false },
				Fly = { Ground = 0, Air = 0.8 },
			},
			Other = {
				Boost = { Ground = 0.6, Air = 0.6 },
				Fly = { Ground = 0.6, Air = 0.8 },
			},
		},
		-- A car standing still with its driver in it never sleeps in the physics engine: the smallest velocity change each frame, up
		-- then down (2026-11-04, user: "on the ground too the car is just randomly twitching when not moving at all fix that", "Lot or
		-- grass"). Asleep it read exactly still, then every few seconds a one-frame jolt from nothing: motors, inputs and contacts
		-- unchanged, up to 5 degrees a frame and a tyre shoved a couple of studs. Nudge 0 turns this off
		Awake = { Below = 1, Nudge = 0.002 }, -- under Below studs/s; Nudge studs/s
		-- A car standing still with no pedal keeps its brakes on (2026-11-06, user: "Car is randomly rolling back and fourth not
		-- touching it now in road fix that"). With no pedal there was no brake at all at a standstill (road drag 0, regen grows with
		-- speed: the brake motors read 0.0003-0.007), so a stopped car rolled down any slope by itself (the Skyway's 1.7 degrees: 70+
		-- studs at up to 9 studs/s, Awake on or off alike) and, after a shove (a cop pulling away beside it), rolled back and forth on
		-- its free wheels for about 2 s. Wheels down, no pedal, no BOOST / FLY, not flipping or stuck to a wall, slower than Below
		-- studs/s: all four wheels brake as a parked car's do (AChassis/Drive ParkBrakeF / R, Drive.release's torques). Any pedal or
		-- jet lets go at once; so does being moved faster than Off studs/s (a real hit rolls on as before). Below 0 turns it off
		StandHold = { Below = 0.5, Off = 3 },
		-- BOOST (hold Left Shift / B / touch BOOST): thrust along the car's nose, ground or air
		Boost = {
			Seconds = 3, -- full meter burn time
			Recharge = 5.4, -- empty to full (6 until 2026-11-04, user: "boost and fly should recharg slightly faster too": both x 0.9)
			MinStart = 0.12, -- meter needed to start a burn
			Accel = 70, -- studs/s^2 along the nose
			TopSpeedBonus = 0.35, -- pushes up to top speed x (1 + this)
			-- A phone or tablet's FLY burns BOOST too (DriveController freeBoost): x this on Accel and TopSpeedBonus. 1 = as strong as
			-- real BOOST (2026-11-04, user: "lets try using a weaker boost for mobile/tablet fly")
			FlyPower = 0.5,
		},
		-- FLY (hold Space / gamepad A / touch FLY): hover on the 4 under-wheel jets, gentle lift
		Fly = {
			Seconds = 4,
			-- empty to full (x the car's JetRecharge: JETS upgrade -6 % a level); 2026-10-31 (user: "make it so fly
			-- regenerates faster", "a little faster": 8 -> 6.5, then "it can regenerate even faster": 5). VehicleService's server mirror
			-- reads it too. 4, then 4.5 for a few hours on 2026-11-04, back the same day: "make it so boost and fly reset when you touch
			-- ground 1:1 as before" (as before: these two numbers, in the air or on the road; nothing has ever waited for the ground)
			-- 5 -> 4.5 later that day, with BOOST: "boost and fly should recharg slightly faster too"
			Recharge = 4.5,
			MinStart = 0.12,
			Lift = 1.25, -- x Tune gravity along the car's up (tilt it to fly that way)
			MaxRise = 22, -- studs/s climb cap
			MaxHeight = 60, -- over the ground; above it the jets only hover
			Damping = 0.8, -- 1/s on vertical speed while hovering (steadier)
		},
		-- JUMP (2026-10-30, user: "make it so that tapping fly boost every time has a jump up like how it is
		-- next to cars, make it every time. If player is not touching a control and just presses fly make
		-- them like have a small burst up kind of like rocket league. this makes it more consistent"):
		-- every FLY press with the wheels on the ground or a Stick surface (Arcade's grounded: 2+ tyres
		-- touching) pops the car Speed studs/s up off it at once (~6.5 studs at the car's gravity 90;
		-- Arcade.jump), its own speed kept; held, the jets fly on from there. Never in the air: driving off a
		-- ledge or platform and pressing FLY just lights the jets (user, same day: "if a player lets say
		-- drives off a platform and boosts they shouldnt get this jump"; within 3 studs of the ground counted
		-- for an hour). A quick second press still flips (Flip.DoubleTap: the flip counts as a ground flip and
		-- tops the hop up to its own). A press next to another car jumps the same (its flip up and over the
		-- car, Flip.HopOver, is gone: user, same day: "remove the thing where if you are close to a car it
		-- flips automatically and jumps. should just be like default fly is now").
		Jump = {
			Speed = 30,
		},
		-- FLIP (2026-10-26, user: "make the car flip when the player presses fly button in a direction
		-- ... or double tap fly button. When on ground it should flip and go on ground, and then in air
		-- it should flip too. Think rocket league but not with a double flip cooldown"): double-tap FLY
		-- (Space / gamepad A / touch FLY) = one full turn of the car toward the direction held at the
		-- second tap (W / stick up / GAS = front flip, S / stick down / BRAKE = back flip, A / D /
		-- stick / steering pad = side flip, both = diagonal; nothing held = front flip), about the
		-- car's own axes like Rocket League's dodge. On the ground it hops first and lands back on its
		-- wheels; in the air it just turns over (a little floaty). No limit on flips: a new one can
		-- start as soon as the last has ended. Turning over earns no AirMulti (StuntService).
		Flip = {
			DoubleTap = 0.32, -- s between the two FLY presses
			DeadZone = 0.35, -- input under this counts as no direction on that axis
			HopFront = 42, -- studs/s up for a ground front / back flip: the 17-stud car needs ~8.5 studs of room
			HopSide = 34, -- ... for a ground side flip (half the car's width; 30 came down mid-roll)
			FinishShare = 0.75, -- past this share of the turn, touching ground no longer ends it (it lands)
			LandGrace = 0.6, -- s after a flip in which its touchdown is a landing: no crash sound under WreckSpeed
			GroundShare = 0.85, -- the turn takes this share of the hop's air time (level again for the landing)
			MinTime = 0.6, -- s, the quickest turn
			GroundHeight = 3, -- this close over the ground it is a ground flip (hops first)
			AirTime = 0.75, -- s for a flip in the air
			Push = 16, -- studs/s added along the flip's direction (never past BOOST's top speed)
			-- OVER A CAR (UNUSED since 2026-10-30: a FLY press next to a car just jumps; DriveController
			-- carToFlipOver is kept for a revert. Was:) (user: "pressing fly near a car should flip up over it, and lets say a player
			-- holds fly it flips over the car but also higher up where they can fly up too after
			-- rotating"): one FLY press with another car (traffic, a cop, a player) ahead of or beside
			-- mine, at my level, flips toward it with a higher hop: clear of its roof (Traffic.overlap
			-- ignores cars 8+ studs apart in height) and over. Holding FLY through any flip lifts it
			-- the whole turn (it climbs on, flying, after).
			HopOver = 55, -- studs/s up (~17 studs high)
			-- AIMED (2026-10-26, user: "If im directly behind the car it works, but at an angle or car on
			-- other side of street it doesnt"; a fixed push along the flip came down beside an oncoming
			-- car): DriveController works out from both cars' velocities when the other car comes
			-- closest (T: OverTimeMin..OverTimeMax s; one that isn't closing, OverTimeDefault = about the
			-- hop's top) and pushes my car (flat) by where that car will be then / T, so it is over it as
			-- it passes; the car needing the least push wins
			-- reach (2026-10-26, user: "sometimes especially when going slow, from far away the car
			-- flips", then "its just when boosting specifically when the hitboxes its better to be bigger
			-- like they are now"): a car counts only within OverReach + my speed x OverReachTime studs NOW
			-- (slow = only the cars right by mine); while BOOST is on, or let go under OverBoostGrace s
			-- ago, there is no limit (as far as the timing below reaches)
			OverReach = 24,
			OverReachTime = 0.6, -- s
			OverBoostGrace = 0.6, -- s
			-- which car, which way (2026-10-26, user: "behind car too pressing fly it does a sideways flip
			-- sometimes", "its doing lots of side flips when sometimes it should do front"): a car's push
			-- counts x (1 + OverSideBias x (1 - cos of its angle off my heading)), so the car in front
			-- beats one beside; a car within OverFrontCone degrees of my heading = a FRONT flip, within
			-- OverBackCone of straight behind = a BACK flip, else a side flip toward it (no diagonals)
			OverSideBias = 2, -- (beside x3: a car ahead at nearly my speed needs ~2x the push of one beside)
			OverFrontCone = 55,
			OverBackCone = 45,
			-- steering left / right (held, or let go under AimMemory s ago: a tap on A / D or the touch
			-- pad) makes the flip over a car a SIDE flip that way, back (S / stick down / BRAKE) a BACK
			-- flip, both a diagonal one, still aimed over it (2026-10-27, user: "if you are moving left or
			-- right by tapping it and press fly for the auto flip, you should be able to flip sideways",
			-- then "make it same way player can flip sideways on car also do it for back flip")
			AimMemory = 0.3,
			OverTimeMin = 0.3, -- s: my car isn't up yet before this (a car passing sooner is skipped)
			OverTimeMax = 1.0, -- s: still ~10 studs up; a car passing later counts only if it is within
			OverNear = 45, -- studs now (a slower car just ahead; not an oncoming car 200 studs away)
			OverTimeDefault = 0.6,
			-- ... and past it before its underside comes down to a car roof (OverClearTime s after the
			-- press): T shortens until both cars' half extents along the way are crossed by then
			-- (otherwise a car just ahead at nearly my speed needs next to no push and gets landed on)
			OverClearTime = 1.1,
			OverSelfHalf = Vector2.new(3.6, 8.5), -- studs: my car's half width / length
			PushOverMax = 48, -- studs/s at most (never past BOOST's top speed that way)
			OverPushSlack = 1.25, -- a car needing more than PushOverMax x this is out of reach
			OverRange = 42, -- studs: where it will be at T, from where my car would be by then (flat)
			OverBackPush = 15, -- studs/s of the push backward at most (a car dropping behind isn't one)
			OverHeight = 6, -- studs of height difference at most (not a car on a bridge above)
			-- share of gravity the jets carry while FLY is held through a flip: it goes ~2x as high and
			-- leaves the turn climbing about FLY's own MaxRise, so the flight carries on smoothly (full
			-- FLY lift on top of the hop shot an over-flip to 108 studs)
			HoldLift = 0.6,
			AirGravity = 0.5, -- share of gravity while flipping in the air (Rocket League's floaty dodge)
			Correction = 12, -- 1/s: the turn follows its timed angle; wobble about other axes is damped
		},
		-- AIR TILT whenever airborne (any jump, rocket, fly, boost off a ramp), Rocket League style:
		-- A/D (left stick X, touch steering) roll the car left/right and the flight path banks
		-- into a turn; W/S (left stick Y, touch GAS/BRAKE) tilt the nose down/up. While a jet
		-- burns (rocket, boost, fly) the flight path follows the nose. Near the ground it eases
		-- level so landings come down on the wheels.
		AirControl = {
			RollRate = 2.6, -- rad/s of tilt at full steer
			PitchRate = 2.0, -- rad/s at full W/S
			MaxRoll = math.rad(70),
			MaxPitch = math.rad(65), -- never past these (no accidental flips)
			FlyMaxRoll = math.rad(40), -- while flying: a hover, the tilt steers it like a helicopter
			FlyMaxPitch = math.rad(35),
			RollReturn = 1.6, -- 1/s: the tilt eases back when steer is released
			TurnRate = 2.2, -- rad/s of heading change at full tilt
			Carve = 0.75, -- share of that turn that bends the horizontal velocity too
			Follow = 1.6, -- 1/s: with a jet burning the velocity swings toward the nose
			Responsiveness = 14,
			MaxTorque = 160000,
			AutoLevelHeight = 9, -- falling below this height: tilt and nose ease level ...
			AutoLevelRate = 3.5, -- ... at this rate (1/s), and within half of it they are clamped small
			LandTilt = 0.35, -- rad: that small; between the two heights the nose's limit shrinks from MaxPitch to it
			AutoLevelClimb = 8, -- studs/s: those limits apply unless rising faster (a car off a ramp keeps its tilt)
			Delay = 0.12, -- seconds airborne before tilt control takes over
		},
		-- TOUCH in the air (2026-10-31, user: "in mobile/tablet too, make it so when the player holds foward
		-- they dont tilt car foward they just move foward in air same with sides and back when its the
		-- joystick"), with the touch controls on (phones, tablets). Flying, since the user's later "it tilts too
		-- slow side to side and backwards it should be normal like pc/console for those just not for the foward
		-- joystick", "back ... can tilt back more", "foward can even tilt foward a little more": back and the
		-- sides fly exactly as on a keyboard / gamepad (AirControl: nose up while held, bank and turn); forward
		-- (the flight joystick up, GAS) leans the nose down a fixed Lean x the stick (eased in at LeanRate,
		-- never more while held; level again at Level when let go) and pushes the car along its heading up to
		-- its top speed. A ramp jump without the jets: the controls never tilt it (it eases level) and the
		-- sides turn it flat (TurnRate). (Earlier that day, for ~1.5 h: level flight with forward / back pushes
		-- and a sideways slide, no turn; then ~15 min of a fixed 8-degree lean every way.)
		TouchAir = {
			Accel = 60, -- studs/s^2 along the heading at full forward, flying
			Soft = 10, -- the push fades over the last this many studs/s before the top speed
			TurnRate = 2.0, -- rad/s of heading change at full side on a ramp jump (flying banks and turns like a keyboard)
			TurnEase = 7, -- 1/s: the turn rate eases to the stick (no snap)
			Lead = 0.1, -- s: the level-keeping target leads the car's heading by the turn x this
			Level = 4, -- 1/s: tilt eases level (a ramp jump; the forward lean let go)
			Lean = math.rad(12), -- flying forward: the nose-down lean at full stick (8 for ~15 min: "tilt foward a little more")
			LeanRate = 6, -- 1/s: the forward lean eases to the stick
			-- (unused since the back / sides went keyboard-like: the backward / sideways pushes' caps and the
			-- sideways drift damping; kept for a revert)
			Back = 0.5,
			Side = 0.5,
			SideDamp = 1.6,
		},
		-- ramp jumps with no input: a gentle level-the-car help (air control does the rest)
		Air = {
			Responsiveness = 5,
			MaxTorque = 9000, -- per 77 mass: gentle, the car still tumbles after a hard hit
			Pitch = 0.35, -- share of the flight-path angle the nose follows
		},
		Stick = {
			Gravity = 1.25, -- x Tune gravity, into the Stick surface
			Grace = 0.35,
			BlockAfterRocket = 0.45,
			Reach = 1.6, -- studs below the tyre that still count as touching
			-- loop guide (Arcade): on LoopSegment / StickGuide parts, with no steering, the heading
			-- yaws onto the part's axis at Assist x the angle (1/s) when within AssistAngle
			Assist = 6,
			AssistAngle = math.rad(25),
			Center = 2.5, -- 1/s: on guided parts the car also slides back to the part's centre line
			-- wall guide (Arcade): on the steep part of wall-ride bands (|normal.Y| < WallSteepY), with
			-- no steering, the heading eases back along the wall (a car steered up levels out)
			WallAssist = 2.5,
			WallAssistAngle = math.rad(85),
			WallSteepY = 0.5,
			WallDescent = math.rad(10), -- the wall guide aims this far below level
			AirLevelAfter = 0.6, -- air tilt starts level this soon after leaving a Stick surface
			MinGravity = 0.3, -- the pull never drops below this while the curve presses the car in
			SurfaceGravity = 0.35, -- x Tune gravity along the surface, downhill (walls pull the car down)
			GraceReach = 3, -- the grace holds only while a Stick surface is this far under the tyres
			-- stalled on an overhang (surface normal Y below OverhangY: walls, ceilings, loop tops)
			-- slower than MinSpeed for SlowFor seconds: let go, no Stick for DropFor seconds
			OverhangY = 0.2,
			MinSpeed = 16,
			SlowFor = 0.8,
			DropFor = 1,
		},
		-- LEDGES (AChassis/Ledge, 2026-10-23, user: "the streets are a little high up, make it so
		-- the car can easily drive up and on those ledges"). Measured on the map: kerbs onto the
		-- sidewalks 0.4-0.5, the Home lot kerbs 0.7, road / sidewalk slab edges above the verge
		-- 0.8-1.5 (most 1.1-1.43), a few up to ~1.9; highway barriers 2.7-3.2 and sound walls 5.4
		-- are walls. A step in the car's path gets a short invisible ramp that only this car
		-- touches (AChassis/Assist), laid before the tyres reach it; a tyre already pressed
		-- against a step (no room for a ramp) gets a small lift onto it instead.
		Ledge = {
			Enabled = true,
			MinStep = 0.3, -- lower steps the tyres just roll over
			MaxStep = 2.2, -- the tallest step it climbs (the map's ledges top out ~1.9)
			CurbMax = 0.95, -- (only the stall lift's reach: over this the body's nose meets the step first)
			TopDepth = 3, -- EVERY step must have this much flat top behind its edge (a ledge, a sidewalk,
			-- a road slab: not a barrier (2 wide), the median (1.6) or a wall's coping). Until 2026-11-07
			-- only steps over CurbMax were checked: kerb-low barrier tops got ramps
			-- (2026-11-07, user: "invisible barriers in road during turns", "get rid of all of them") the
			-- step's height is measured from the ground at its face: FootOut in front of it, which must be
			-- within FootTolerance of the tyres' own ground (a barrier seen from a road falling toward it
			-- read as a kerb from the higher tyre: a ramp 3.26 tall up the East Viaduct's barrier)
			FootOut = 0.6,
			FootTolerance = 1.5,
			RiseSlack = 0.3, -- a laid ramp is never taller than MaxStep + this (its foot found lower ground)
			-- met at a shallow angle (sin of the angle off the face under GuardSin, 30 degrees) while the car
			-- steers away (SteerAway) or turns away (YawAway rad/s) from it: no ramp (a kerb along a bend)
			GuardSin = 0.5,
			SteerAway = 0.2,
			YawAway = 0.25,
			TopTolerance = 0.35,
			TopMinY = 0.8, -- the top must be walkable (normal.Y)
			ClearAbove = 0.4, -- free space above MaxStep over the edge: a step, not a wall
			EdgeIn = 0.6, -- the top is read this far behind the edge
			ProbeHeights = { 0.35, 0.8 }, -- above the tyre's ground: where the step's face is looked for
			LookTime = 0.4, -- s of travel looked ahead...
			LookMin = 10, -- ...but at least / at most this far (studs, from the tyre): a crawling
			-- car sees a MaxStep step in time for a SlopeMax ramp
			LookMax = 42,
			MinMove = 1.5, -- studs/s: slower than this the travel direction comes from the pedals
			FaceMaxY = 0.3, -- |normal.Y| of a step's face
			FaceMinFacing = 0.17, -- the car heads into the face at 10+ degrees
			-- ramp angle: gentle at speed (rises at RiseSpeed studs/s at most), steeper when slow
			RiseSpeed = 7,
			SlopeMin = math.rad(5),
			SlopeMax = math.rad(15), -- the nose (2.9 ahead of the axle, 0.9 up) clears 15 degrees
			SlopeTight = math.rad(28), -- the car already close: a steeper ramp, or none
			SpanMargin = 2.5, -- studs either side of where the wheels cross the edge
			SpanMax = 46,
			Life = 8, -- s: a ramp nobody drives on is cleared after this
			-- a tyre already against the step (stalled, gas on): lift that end up onto it
			StallSpeed = 1.5,
			StallTime = 0.25,
			PopClear = 0.35, -- the lifted tyres clear the top by this much
			PopPush = 4, -- studs/s forward with the lift
			PopCooldown = 0.8,
		},
		-- BUILDING WALL RIDES (AChassis/WallRide, 2026-10-23, user: "make it so the car can drive
		-- sideways on buildings too"). Building faces meet the street at a hard 90 degree corner,
		-- so a car heading into a rideable face at speed gets an invisible quarter-pipe (Radius)
		-- and a flat wall on the face's outer plane, only for itself (AChassis/Assist): it drives
		-- up them on its own wheels with the Stick handling above (camera, grace, letting go).
		-- Which faces: CollectionService "RideWall" buildings, analysed by AChassis/WallFaces
		-- (build/map/ridewalls.lua stores the result on each building).
		BuildingRide = {
			Enabled = true,
			Tag = "RideWall",
			-- (round 2, 2026-10-23, user: "make it so you can climb them driving from an angle too
			-- not just directly": EntrySpeed 50 -> 42, MinIn 14 -> 9, RadiusSide 9 -> 7, MinRadiusSide
			-- 7 -> 5, the radius blend linear -> c^2, the pipe may reach past the face's end, the
			-- parallel-cruise guard; head-on pipes are the same as before)
			-- (2026-11-03, user: "make it so you need less speed to climb up buildings": 42 until then)
			EntrySpeed = 20, -- studs/s (18 MPH on the speedometer); slower, hitting a building is a normal bump / crash
			MinIn = 9, -- studs/s of the speed heading into the face
			MaxAngle = math.rad(78), -- from head-on: glancing down to 12 degrees off the wall
			-- slower than SlowBelow only within SlowAngle of head-on (nosing along a street of buildings stays
			-- on the street), and never reversing
			SlowBelow = 42,
			SlowAngle = math.rad(55),
			-- the quarter-pipe's radius by approach: Radius head-on (the highway walls use 22; a
			-- tighter one would put the nose into the wall as the front wheels reach it) x c^2
			-- (c = cos of the angle from head-on): along the car's own path the pipe then curves
			-- as gently as head-on's (Radius / c^2 >= Radius), while a glancing car rolls onto the
			-- wall within a few car lengths; never under RadiusSide. The same for MinRadius.
			Radius = 20,
			RadiusSide = 7,
			MinRadius = 15, -- (the face analysis' pipe; a ride may be tighter, RideMinRadius)
			RideMinRadius = 8, -- tighter than this (the car already close to the wall): no ride... (15 until
			-- 2026-11-03: RollTime makes a slow car's pipe tight, it was refused under 53 studs/s head-on)
			MinRadiusSide = 5, -- ...glancing
			SolidTolerance = 1, -- the pipe's top may sit this far below where the facade is solid
			RollTime = 0.7, -- s: the pipe is never so big that rolling over it takes longer (R at
			-- most RollTime x the speed into the face x 2/pi; head-on at 60+ mph that is the full Radius)
			-- a glancing car meets the pipe well before the face: the pipe reaches back past the
			-- face's end on that side to where the first wheels run onto it (+ ExtendMargin), at
			-- most Extend studs; the first wheels must meet the wall WheelMargin inside the face
			Extend = 45,
			ExtendMargin = 3,
			WheelMargin = 0.5,
			-- parallel-cruise guard: approaching at less than GuardAngle off the wall, no pipe while
			-- the player steers away from it (more than SteerAway) or the car turns away from it
			-- (faster than YawAway rad/s); below 90 - MaxAngle (12 degrees) never
			GuardAngle = math.rad(30),
			SteerAway = 0.2,
			YawAway = 0.25,
			-- climb guide on the face (Arcade, no steering only): a car heading within ClimbAngle
			-- of straight up turns on up at ClimbAssist (1/s x the angle left), so an angled entry
			-- climbs, if the face has room for the turn (it still runs speed / ClimbAssist x
			-- Si(angle from up) + ClimbMargin along the face); else, or riding along level, it
			-- levels out and arcs back down DescendAngle below level at DescendAssist (a car
			-- already heading down more steeply, steered down, is left alone)
			ClimbAngle = math.rad(80),
			ClimbAssist = 3,
			ClimbMargin = 4,
			DescendAngle = math.rad(15),
			DescendAssist = 2.5,
			ClimbRun = 6, -- studs of face (x cos of the angle off it) an angled car needs after it is
			-- up on the wall; less than that left: no pipe (it would roll on and straight off the end)
			TopRoom = 6, -- at least this much flat wall above the quarter-pipe
			Segments = 16,
			Thickness = 1.2,
			Overlap = 0.08,
			LeadTime = 0.3, -- s before the car reaches the quarter-pipe that it is laid
			Clearance = 0.3, -- a tyre stays this far outside it when laid (else a tighter pipe)
			SeeAhead = 140, -- studs: faces further away are not considered
			EdgeMargin = 4, -- the car must cross the face this far inside its ends
			BaseTolerance = 4, -- the car's ground and the face's base differ by at most this much
			FilletSurfaceGravity = 0.15, -- x Stick.SurfaceGravity on the quarter-pipe (a glancing car
			-- carries on up it; on the wall itself the full share applies)
			-- over the top: a car leaving the top of the wall going up (LipMinUp+ studs/s) keeps at
			-- most LipUp of its climb and gets LipIn towards the building, so it arcs a few studs
			-- up and lands on the roof instead of flying ~50 studs up and slamming down
			LipMinUp = 25,
			LipUp = 30,
			LipIn = 18,
			LipClear = 2.5, -- studs above the wall's ride top the whole car must be first
			-- (round 2) its speed along the face is trimmed (by at most LipAlongMax) so that LipTime
			-- later it is still LipEdge inside the face's ends (a climb near a corner landed off the roof)
			LipEdge = 8,
			LipTime = 0.75,
			LipAlongMax = 20,
			LipSpan = 6, -- studs past the face's ends a car going over the top still gets the lip (was 2)
			KeepAfter = 1.2, -- s after the car last touched it before it is cleared (one never
			-- reached goes once the car turns away, at most 4 s after it was laid)
			MaxLife = 90,
			-- face analysis (AChassis/WallFaces)
			MinFaceHeight = 18,
			MinFaceWidth = 18,
			MaxGap = 6.5, -- nothing stands proud of the ride plane: the facade's bulk may sit at most this far
			-- behind it (else the car would ride in the air in front of it; 2.5 until 2026-11-02, user: "some
			-- buildings in cities cant be climbed too which they should all be able to be")
			MinCover = 0.6, -- share of the face within MaxGap of the plane
			RowCover = 0.5, -- a row above the quarter-pipe with less than this ends the ride height
			ScanStep = 3.5,
			StandOff = 1, -- the wall the car rides stands this far in front of the plane (room for its nose)
			ProudSlack = 0.6, -- this little proud of the plane is under the car's body
			PlinthHeight = 3.5, -- anything lower than this over the ground is rolled over (AChassis/Ledge)
			RecessMax = 40, -- studs over the ground: the facade may stand back up to here (a ground floor under balconies)
			LowHeight = 9, -- a face this tall at least (a house's lower storey, a garden wall)...
			LowRadius = 8, -- ...up to MinFaceHeight gets a pipe this tight (as a terrain bank's)...
			LowTopRoom = 1, -- ...reaching nearly to its top
			LowGap = 2.75, -- (only wall this close to the plane counts for it)
			MaxSideFaces = 4, -- faces per side of a building
			MaxHole = 8, -- studs across: a wider gap in a wall (nothing near the plane all the way up) ends a face
			DoorHeight = 10, -- (RideDoors) no wall this low down is a door, whatever is over it
			MaxPlanes = 10, -- planes tried per stretch (the depths the side has the biggest share of)
			PlaneBin = 0.5, -- studs: depths this close are one plane
			ScoreHeight = 150, -- a stretch's size counts its height up to this
			GapPenalty = 0.08, -- x the gap off the score: a flush plane beats a wider one in the air
			GroundSamples = 5, -- rays for the ground in front of a stretch (the middle one counts)
			GroundFrom = 12, -- they start this far over the building's base (else, finding nothing, 40)
			CeilingLook = 10, -- studs above the ride top looked at: a ride must not end under...
			CeilingProud = 0.6, -- ...something this far proud of the plane...
			CeilingShare = 0.15, -- ...across this share of it
			SweepFrom = 9, -- studs over the ground the box swept up the plane starts (the pipe's clear of things up to here)...
			SweepDepth = 3, -- ...this deep in front of the plane (the car's body on the wall)...
			SweepInset = 3, -- ...this far in from the face's ends
			SweepMaxMove = 3, -- trim up to this far in front of the plane moves the plane out to it, further cuts the stretch there...
			SweepWide = 0.35, -- ...unless it is at least this share of the stretch wide (an eave): then it moves it too (up to MaxGap)
			SweepTries = 5, -- how many times a stretch is chosen again that way
			LowBuilding = 30, -- only a building up to this tall gets a low face (a tower's first floors don't make one)
			FrontClear = 10, -- something within this in front of it...
			FrontHeights = { 5, 11 }, -- (rays this high over its ground)...
			FrontBlocked = 0.7, -- ...on this share of the rays: no car gets there
			-- AIRBORNE (round 2, user: "make it so you can climb buildings not only when you drive
			-- into them - > but also flying into them"): a jump or FLY heading into a rideable face
			-- rolls onto it (AChassis/WallRide + Arcade; the flight ends there)
			Air = {
				Enabled = true,
				MinIn = 12, -- studs/s into the face
				MinSpeed = 25, -- studs/s overall
				MaxAngle = math.rad(80), -- from head-on (10 degrees off the wall)
				-- ...with FLY burning: closer to head-on, or a slanting pass lost the flight, the nose and about a second of control to a wall
				-- it would only have scraped (2026-11-04, user: "sometimes when flying the car like auto turns to the left with its nose and
				-- you cant do anything for a second"). Under 30 degrees off the wall it scrapes (a hit of about 40 studs/s at 150, not a
				-- wreck, FLY stays); steeper would be a wreck (Crash.WreckSpeed 60), so that still rolls on
				FlyMaxAngle = math.rad(60),
				MinAir = 0.15, -- s in the air first (a kerb hop is not a flight)
				SeeAhead = 90,
				Lead = 0.6, -- s before the touch that the roll starts (at the latest)...
				Clear = 2, -- ...or earlier: the body's reach towards the face + this (studs) must fit
				StartWindow = 2, -- studs: the roll starts within this of that distance
				SoftIn = 5, -- studs/s into the face at the touch (the rest turns uphill, same speed)
				MinSlope = math.rad(40), -- lower on the pipe than this: no roll, it comes down on it
				TopRoom = 3, -- studs of wall above the touch
				MaxTurn = math.rad(135), -- a bigger turn to wheels-on-the-wall: no roll
				Timeout = 0.5, -- s after the expected touch: give up
				Responsiveness = 40,
				MaxTorque = 900000, -- per 77 mass (AirAssist)
			},
			-- TERRAIN BANKS (2026-10-24, user, against a steep grass bank: "the object im against
			-- make sure i can climb up it with car" / "make sure i dont start climbing like
			-- sidwalks just these weird structures"). Steep Terrain gets the same pipe + wall +
			-- lip as a building (ground and air entries, every number above applies), its face
			-- measured on the spot by rays against Terrain only (AChassis/WallFaces.terrainFace),
			-- only while the car heads into a steep terrain hit at entry speed: one ray a frame,
			-- the face scan (~40-150 rays) at most every Rescan s. Sidewalks / kerbs / ramps are
			-- parts (never Terrain), and a face must be MinHeight tall within MaxGap of one plane
			-- (on average ~60+ degrees), so kerbs (<= 2.2, Ledge.MaxStep), ditch edges and gentle
			-- hills never get one.
			Terrain = {
				Enabled = true,
				ProbeHeight = 3, -- the trigger ray, above the car's ground (over every kerb)
				MaxNormalY = 0.5, -- the trigger hit's normal: at least 60 degrees steep
				LookTime = 0.6, -- s of travel ahead the trigger ray reaches (+ Radius)...
				LookMin = 30,
				LookMax = 90, -- ...within these studs
				MinHeight = 9, -- studs of steep face above the car's ground (curbs top out at 2.2)
				MaxHeight = 60,
				Rows = { 2, 4, 6.5, 9, 12, 15, 19, 24, 30, 37, 45, 53, 60 }, -- ray heights above the ground
				MaxGap = 4.5, -- a row's hit at most this far behind the outermost one (steepness)
				Front = 8, -- each ray starts this far in front of the trigger hit...
				Depth = 14, -- ...and reaches this far behind it
				ColumnStep = 5,
				MaxHalfWidth = 35, -- studs along the bank from the crossing, each way
				MinWidth = 14,
				StandOff = 1, -- the helper wall stands this far in front of the bank's outermost
				-- point (a lumpy bank: room for the nose as the car rolls up a low bank's tight pipe)
				TopRoom = 1, -- (buildings 6) a low bank's pipe may reach nearly to its top...
				MinRadius = 8, -- ...and be this tight head-on (buildings 15), so a 9-stud bank works
				Rescan = 0.3, -- s before a refused bank is measured again
				Reuse = 2, -- s a measured bank is reused while the trigger hits within ReuseDist of it
				ReuseDist = 6,
				FootOut = 3, -- flying in: the bank's foot = the ground this far in front of the hit
				FootDrop = 90,
			},
			-- ANY WALL (2026-11-03, user, the third wall named in a day: "this wall the player should be able to climb
			-- too", and "make it so car can climb up buildings even with things sticking out. So buildings that arent
			-- flat you need to make it so it can climb them regardless"). A wall with no stored face under the car's
			-- path (no face there, its end, the next storey of a stepped tower) is measured on the spot like a terrain
			-- bank (AChassis/WallFaces.wallFace; the same trigger ray, cache and entries). Never: props, stunt pieces,
			-- a place cars drive into (RideDoors), the wrong side of RideOnly.
			Walls = {
				Enabled = true,
				MaxNormalY = 0.5, -- the trigger hit's normal
				MinHeight = 9, -- studs of wall above the car's ground: a house's lower storey, not a container or a low wall
				Rows = { 3, 5, 7, 9, 11, 13, 16, 20, 25, 30, 36, 43, 51, 60, 70, 81, 93, 106, 120, 135, 151, 168, 186, 205, 225, 246, 268, 291, 315, 340, 366, 393, 421 },
				Columns = { -3, 0, 3 }, -- a row's depth = the middle of these (a pole doesn't decide it)
				MissRows = 1, -- rows in a row with nothing there end the wall
				Front = 22, -- each ray starts this far in front of the trigger hit (past whatever sticks out)...
				Depth = 30, -- ...and reaches this far behind it
				MaxGap = 6, -- a row's wall at most this far behind the plane (further: the wall stands back there)
				Proud = 18, -- at most this far in front of it, and the car passes through it (Phase); further: no wall
				RecessMax = 20, -- under this height the wall may stand further back still (an arcade, a shopfront)
				ColumnStep = 5,
				MaxHalfWidth = 100,
				MinWidth = 14,
				EndPad = 4, -- the helper wall reaches this far past the wall's ends
				StandOff = 1,
				TopRoom = 1,
				MinRadius = 8,
				TopSteps = 3, -- the top is refined with this many rays
				CeilingLook = 12, -- something over the ride, reaching further out than Proud: no wall (the car would run into it)...
				ThinDeck = 8, -- ...unless it is no thicker than this: passed through (Phase.Deck), and landed on
			},
			-- WHAT STICKS OUT (2026-11-03, same request): riding a wall, anything standing in front of it near the car
			-- stops colliding, on this client only, while it is near (AChassis/WallRide phaseStep). What the car is above
			-- stays solid, so it still lands on a roof; the wall itself goes only low down, on the curve (Nose).
			Phase = {
				Every = 0.03, -- s between looks
				Box = 26, -- studs: the box looked in round the car...
				Ahead = 0.22, -- ...stretched this many seconds along its travel
				Proud = -0.6, -- it reaches this far from the helper wall (a stud in front of the real one: -1 is the wall)...
				-- the wall itself (out to Nose): only while the car's centre is under the pipe's top + NoseRoom. On a slow
				-- car's tight pipe the nose reaches the real wall: 32 -> 0 studs/s at y 6, jammed there with the gas held
				-- (2 houses of 14 at 20 studs/s). Higher up it stays solid: the lip pushes the car at a wall going on above
				-- the ride's top, and it must not go inside
				Nose = -1.6,
				NoseRoom = 8,
				MaxOut = 19, -- ...and no further out than this (a neighbour's whole block is not "sticking out")...
				Deck = 8, -- ...unless it is a slab this thin (a roof over a light well; it is solid again once the car is above it)
				Over = 2.2, -- it stands this far over the car's lowest tyre (the street and the kerbs stay solid)
				SpanMargin = 2, -- it is along the face, to this far past its ends (not the building next door)
			},
		},
		Downforce = { PerSpeed2 = 0.0016, MaxG = 0.7 }, -- x Tune gravity, along the car's down
		-- The car's body held steady on the road (2026-11-03, user: "make the car not shaky at all when moving";
		-- Arcade `stepSteady`): the springs ring at about 5 Hz from tyre and road-joint noise, 0.07 degrees of pitch
		-- and roll, peaks 0.3, with BOOST more, which is 3 px at the tail on a 1080p screen. A weak AlignOrientation
		-- on the chassis (pitch and roll only, never yaw) holds it at its own up, eased at Rate /s. Torque is small
		-- beside the suspension's (0.1 stud of spring difference front to rear pushes about this hard), so kerbs,
		-- ramps, landings and cornering lean all go through. 0 turns it off. Only with the wheels down at MinSpeed+,
		-- and it lets go for a moment when the car has turned Release (radians, about 1.7 degrees) from the held up.
		-- MinSpeed 3 -> 0 (2026-11-06, user: "make it so on slow speed the car is smoother riding its shaking on slower
		-- speed"): under 3 studs/s the springs rang freely, crawling, pulling away and stopping (StandHold) included
		Steady = { Torque = 12000, Rate = 6, Responsiveness = 60, MinSpeed = 0, Release = 0.03 },
		Crash = {
			BumpSpeedKeep = 0.75,
			BumpKick = 0.5,
			Hold = 2.2, -- seconds after a wreck with no air assist (a real tumble)
			PopUp = { 8, 20 },
			Spin = { 3, 8 },
			ImpactMin = 22, -- studs/s of sudden velocity change that plays a crash sound
			-- very high speed: hits are softened (user 2026-10-27: "when a you hit a car, poliece hits
			-- you, the knockback isnt there or its verry minimal at very high speeds", then, as that
			-- version all but removed them: "it should slow your momentum ... it should hit you back a
			-- little just not a ton", "if you get hit by a car, or head on it should have been minimized
			-- slightly"). From SoftFrom studs/s of my own flat speed (fully at SoftFull) a hit
			-- (Arcade.crash): I ran into it (it isn't coming at me) = never a wreck, SoftKeep of the
			-- speed kept, SoftKick of the shove; it ran into me / head-on (it comes at me at RamTheirs+)
			-- = the severity and shove x (1 - SoftHit). Every hit cuts BOOST for HitBoostCut s. Cops
			-- pass through my car physically from GhostOn studs/s (until I'm under SoftFrom again);
			-- their rams on me are such synthetic hits then (PoliceController copHitCheck).
			SoftFrom = 80,
			SoftFull = 110,
			SoftKeep = 0.72,
			SoftKick = 0.35,
			SoftHit = 0.35,
			RamTheirs = 25,
			HitBoostCut = 0.6,
			GhostOn = 95,
			-- traffic only (TrafficController; cops are unchanged. User 2026-10-27: "when you crash into
			-- a car it was like before, but if someone crashes into you, you dont get knocked back ...
			-- even if you get knocked back by the cars coming in other direction, they fly over you
			-- but you dont go back too far"): a traffic car that ran into me = Arcade.crash mode
			-- "struck" (heard and felt, my car neither pushed nor slowed); oncoming traffic head-on =
			-- "headon" (never a wreck: TrafficHeadOnKeep of my forward speed kept and a shove of at
			-- most TrafficHeadOnPush studs/s, then the car's own wheel / gearbox drag: a short stop the
			-- user liked: "oh wait it does thats perfect"; the traffic car flies over me). A car I ran
			-- into = "mine" (2026-10-29, user: "coming out of lot first car i hit the camera went back"):
			-- never a wreck at any speed of mine, SoftKeep kept and SoftKick of the shove, as from SoftFull
			-- up (under SoftFrom a 60+ studs/s hit was a wreck that spun the car round).
			TrafficHeadOnKeep = 0.55,
			TrafficHeadOnPush = 12,
			-- me ramming a cop (Arcade.crash mode "ramcop", PoliceController ramCheck; 2026-10-29, user:
			-- "hitting a police car shouldnt hit you so hard your camera turns behind you", then "Yes,
			-- soften it": a ram at 60-80 studs/s, under SoftFrom, was a WreckSpeed wreck that tumbled and
			-- spun the car round): never a wreck or a spin, RamCopKeep of my forward speed kept, a shove of
			-- at most RamCopPush studs/s away from the cop. A cop chasing me still flies (PoliceService
			-- knockCop); a roaming one only from a full-speed BOOST ram (ChaseConfig.Police.KnockTopShare),
			-- otherwise it jolts and carries on.
			RamCopKeep = 0.6,
			RamCopPush = 10,
			-- a cop chasing me blocked my car (Arcade.crash mode "block", ChaseConfig.Police.BlockAngle):
			-- for BlockGrace s after, no impact wrecks it (the contact with the cop that follows)
			BlockGrace = 0.6,
		},
		Recover = {
			UpY = 0.4, -- car up . world up below this = on its side or roof
			MaxSpeed = 12,
			After = 1.4, -- seconds like that before the flip gyro rights it
			Hold = 1.1,
			Lift = 16, -- studs/s upward so it does not grind the roof
		},
	},
}

return DriveConfig
