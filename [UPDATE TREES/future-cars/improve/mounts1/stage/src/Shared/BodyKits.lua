--!strict
-- BodyKits (2026-11-21, the future cars; user: "for the futuristic car, we need to do a combination of making new ones in roblox referencing images,
-- using toolbox ones i give you ... and then also i have 1 meshy one that I want you to setup"): how each body is BUILT, keyed by the same id as its
-- shop row (Config.Cosmetics.Body). A new car = one row here + one Config row + its template model (ReplicatedStorage.RoadsterAssets.Bodies).
-- Read by Visuals' dispatcher (which module builds it), CosmeticTiers.kitFor (underglow / trail), PaintStars (paint stars), the camera's first-person
-- eye, the traffic and police hit boxes, TireFx (hover) and ExhaustFx (side jets). Server and client; requires nothing.
-- Row fields (all optional but `module`):
--   module      "Visuals" | "VisualsV2" | "KitCar": the module that builds it
--   template    the model's name under RoadsterAssets.Bodies (KitCar)
--   folder      the folder under RoadsterAssets the template is in (nil = "Bodies"; round 2's local previews: "BodiesPreview")
--   size        Vector3 (W, H, L) of the visual
--   wheels      { { corner = "FL" | "FR" | "RL" | "RR", at = Vector3 axle centre, radius = number, steer = bool } }; with `hover` only flat ones (below);
--               a corner with no hub in the template (KitWheel) wears the Roadster's wheel scaled to `radius` (KitCar)
--   hover       no wheels on the road: no tyre marks / smoke / sounds, nothing paired with the physics wheels. Its `wheels`, if any, are
--               FLAT ones (2026-11-23; user: "remember each car even floating ones need to have the same tieres"): the Roadster's wheel lying
--               on its side as a hover unit, { corner, at = Vector3 the wheel's centre, radius = number, flat = true, tilt = number? }:
--               its axle vertical, the rim's outer face down toward the road (left and right mirrored as upright wheels are), tilted
--               `tilt` degrees outward from straight down (nil = 0); scaled to `radius` (the tyre is 2 x radius across and 0.69 x radius
--               thick in front, 0.85 x radius at the rear, the Roadster's proportions); a fixed part of the body (KitCar: never steered,
--               moved or paired), wearing the shop's RIMS items as every wheel does
--   hoverSpin   turns a second the flat wheels spin about their axles while the car is drawn near the camera (nil = 0.2; 0 = still)
--   arch        the highest a visual axle may rise (knuckle attribute ArchMax); false = no limit; nil = the Roadster's arches
--   jets        FLY nozzle exits, FL FR RL RR; thrusters = BOOST outlets
--   sideJets    the right FLY side jet (the left one mirrored); false = none; nil = CarFeelConfig.Fly.Side
--   eye, eyePassenger   first-person eyes in the visual's frame (wheels on y = 0, -Z = the nose); no eyePassenger = the row's eye
--   hit         { half width, half length } of my car's box against traffic and the police
--   glow        the underglow / trail numbers of CosmeticTiers' kitOf, or `geometry` = the geometry module they are worked out from
--   stars       { visuals = module, geometry = module } the paint stars are picked on (Visuals.paintSurface); false / nil = none
--   accent, trim   { r, g, b } of the template's KitRole "Accent" / "Trim" parts
--   pops        true = its exhaust pops at pretend up-shifts (ExhaustFxController, CarFeelConfig.Exhaust.PopShifts) at its Exhaust<i>
--               anchors (the thrusters)
--   rider       an open body (a bike): its driver is shown on it, centred, in this pose (DriverPose.riderPose, DriverPoseController):
--               { hip = the hips' midpoint, lean = the torso's forward lean from upright in degrees, grip = the right hand's grip point,
--               foot = the right ankle (over its peg) }, the left ones mirrored; none = a car: the driver is hidden in the cabin
-- The Roadster's own pieces on a template car (2026-11-22; user: "make sure it uses the same things like can have a wing, be first person ,
-- and has the proper wheels etc."). KitCar builds each with Visuals' own code (Visuals.Kit); a row without the field has none, as before.
-- Every point is in the visual's frame (wheels on y = 0, -Z = the nose, +X = the car's right), studs:
--   wing        { at = Vector3, normal = Vector3?, width = number? }: where the game's deck wing stands (every shop WING item and an event's
--               fixed wing: the Roadster's parts, shape and finish). at = the deck's surface at the middle of where the stowed blade lies
--               (the modellers' `wingMount` point); normal = that surface's outward normal (nil = straight up); width = the blade's span
--               tip to tip (nil = the Roadster's 6.9; the endplates stand 0.2 further out each side). Its lift and tip stay the Roadster's.
--   yoke        { at = Vector3, tilt = number? }: the steering yoke's hub centre (the modellers' yoke mount; the Roadster's is (-1.3, 2.6,
--               -0.36)), tilted back `tilt` degrees from upright (nil = the Roadster's 20). Gives the car the Roadster's yoke (its turn, the
--               first-person shake and arms: Visuals.yoke), the camera-in-cabin test (CABIN_BOX, the seats being every body's) and the
--               Roadster cabin's far-away rule (attribute Detail) on its KitRole "Interior" parts. Its column is the template's.
--   plate       { at = Vector3, normal = Vector3? }: the licence plate's centre on the tail's surface (1.5 wide, 0.44 tall), facing
--               `normal` (nil = straight back, +Z): the owner's name and the VIP gold plate, as the Roadster's (Visuals.setPlate)
--   screen      SCREEN 2026-11-24 (user: "wheres the screen in all the cars", "Yes, add screens"). { at = Vector3, yaw = number?,
--               tilt = number?, width = number?, stalk = Vector3? }: the Roadster's centre screen (Visuals' own bezel and part
--               "CenterScreen", the display = its Back face; CockpitScreenController mounts the live 800 x 387 display on that name
--               for the car's driver in first person, everybody else sees Visuals' static picture). at = the display's centre;
--               yaw = degrees it is turned about the car's up axis toward the left (driver's) seat (nil = the Roadster's 22; 0 =
--               facing straight back; negative = toward the right seat); tilt = degrees its top leans away from the seats, so the
--               display looks up at the eye (nil = the Roadster's 12); width = the display's width in studs (nil = 1.3; held to
--               0.6 .. 1.5, the Roadster's; its height = width x 387 / 800, the canvas's shape, and it is 0.04 thick; the bezel
--               stands 0.04 out all round and 0.054 behind the display's centre plane); stalk = the point the Roadster's stalk
--               runs to from behind the display (a floating screen: a point inside the dash or console); nil = no stalk (a
--               screen seated on the dash). Every number of the rows below was found and proved by rays on the real meshes from
--               the row's `eye`: [UPDATE TREES\future-cars\improve\systems3\tools\kit_systems_check.lua section 8.
--   seat        SEATS 2026-11-24 (user: "Let each car set its own seat spot in code, so avatars sit inside these cabins?": "Yes, per-car
--               seats"). { hip = Vector3?, passenger = Vector3?, headTop = number, recline = number? }: where this body's occupants sit
--               and how tall they may be. hip = the driver's hip joint (the Roadster's DriverPose / Visuals SEAT point (-1.3, 1.35,
--               0.75)); the whole seat moves with it by hip - that point (VehicleService's seat part, the cushion, MinButt); nil = the
--               Roadster's. passenger = the passenger's hip joint (nil = the driver's mirrored); SEATS2 2026-11-24: false = a ONE-SEAT
--               car: no passenger seat at all (VehicleService takes the PassengerSeat off the car on that body and puts back the
--               Roadster's on any other, a passenger seated at the change is put out by their door; nobody can ride along:
--               BodyKits.hasPassenger(id) is false). headTop = the highest any point of a seated head may reach, the head as the seated pose draws it
--               (its box through the joints, the neck turned level): an EXACT cap (the Roadster's MaxHead caps the reclined body's axis,
--               so a real head stands up to ~0.05 over it, and its numbers stay as they are). A taller avatar is scaled down to fit
--               (CharacterService in game, DriverPose.fitScale in the menu chase and the films), never under x0.6
--               (BodyKits.Seat.MinScale); accessories over
--               headTop are hidden while seated. recline = degrees the seat leans back (nil = DriverPose.RECLINE, 18).
--               elbow = Vector3? (car axes, the right elbow; the left mirrored): the driver, as everyone else sees them (another
--               player, the passenger seat, the menu chase), holds the yoke with the game's first-person arm solver
--               (DriverPose.armRig / armPose, the yoke's own turn) with the elbows pointing this way, instead of the fixed arm
--               pose (whose arms stand out through a narrow cabin's sides); nil = the fixed pose. Needs the row's `yoke`.
--               Read only through BodyKits.seat(id, passenger?); a row without `seat` gets exactly the Roadster's numbers.
local BodyKits = {}

BodyKits.Rows = {
	-- the Roadster (Visuals); its seat's eyes are in front of the headrest, back and low enough that the yoke (centre -1.3, 2.6, -0.36) shows at the
	-- bottom of the screen even on a phone (user: "cant see wheel on 1st person view"; 3.8 / 0.2 put it 47-74 deg down); the passenger's mirror them
	-- (VehicleService SEATS.PassengerSeat mirrors the driver's). Its box = ChaseConfig.Traffic.PlayerHalfWidth / PlayerHalfLength.
	Roadster = {
		module = "Visuals",
		geometry = "RoadsterGeometry",
		stars = { visuals = "Visuals", geometry = "RoadsterGeometry" },
		hit = { 3.5, 7.3 },
		eye = Vector3.new(-1.3, 3.45, 1.05),
		eyePassenger = Vector3.new(1.3, 3.45, 1.05),
	},
	-- the Roadster V2 (VisualsV2, on its own geometry); the Roadster's seat and box
	V2 = {
		module = "VisualsV2",
		geometry = "RoadsterGeometryV2",
		stars = { visuals = "VisualsV2", geometry = "RoadsterGeometryV2" },
	},
	-- Devlo X (2026-11-21; Creator Store 15681295144 stripped to its visible parts; user: "is a cool model just change the colors around and
	-- make sure no harmful scripts", "dont use actual names"). Template RoadsterAssets.Bodies.Devlo (tools\kit_from_meshes.lua: its reduced
	-- meshes); how each number was measured: [UPDATE TREES\future-cars\rows\Devlo.lua. The arch is an estimate (rest axle + the Roadster's
	-- 0.09 of rise), not a measurement.
	Devlo = {
		module = "KitCar",
		template = "Devlo",
		size = Vector3.new(7.2, 4.05, 16.0),
		wheels = {
			{ corner = "FL", at = Vector3.new(-2.7867, 1.2625, -5.1743), radius = 1.2625, steer = true },
			{ corner = "FR", at = Vector3.new(2.7986, 1.2625, -5.1743), radius = 1.2625, steer = true },
			{ corner = "RL", at = Vector3.new(-2.9196, 1.2625, 5.0582), radius = 1.2625, steer = false },
			{ corner = "RR", at = Vector3.new(2.9094, 1.2625, 5.0582), radius = 1.2625, steer = false },
		},
		arch = 1.35,
		jets = { Vector3.new(-2.73, 0.26, -3.47), Vector3.new(2.73, 0.26, -3.47), Vector3.new(-3.07, 0.33, 3.37), Vector3.new(3.07, 0.33, 3.37) },
		thrusters = { Vector3.new(-0.88, 2.09, 7.1), Vector3.new(0.88, 2.09, 7.1) },
		-- CABIN2 2026-11-24 (user: "1st person for some cars -> not the ones you made but other cars need work", "Yes, per-car seats", "go"):
		-- the template's Trim is the modeller's Devlo2/Trim (its own seat shells 0.50 lower, the yoke column on x -1.0; the Toolbox
		-- model's lumpy wheel, its `Interior` part, deleted: improve\cabins2\tools\cabins2_template.lua); the numbers below are the
		-- modeller's (improve\Devlo\export_seat\row.json, box estimates on the meshes) measured again on the real seated R15 and the real
		-- meshes in cars2 (improve\cabins2\tools\measure_cabins2.lua). The eyes 0.09 over the seated head's face (road share 0.093 at
		-- pitch -8). Was (-0.02, 3.45, -1.44), one eye on the centre line for both seats.
		eye = Vector3.new(-1, 3.35, -1.4), -- CABIN2 2026-11-24
		eyePassenger = Vector3.new(1, 3.35, -1.4), -- CABIN2 2026-11-24
		-- CABIN2 2026-11-24: the Roadster's yoke on the new column (the hands on the grips)
		yoke = { at = Vector3.new(-1, 2.5, -2.5), tilt = 20 }, -- CABIN2 2026-11-24
		hit = { 3.32, 7.3 },
		glow = { halfX = 3.55, front = -8.5, back = 7.5, corner = 2, sillX = 2.7, sillY = 0.43, noseW = 3.4, tailW = 6.1, tailZ = 7.35,
			sideZ0 = -3.75, sideZ1 = 3.65, trailX = 2.92, trailZ = 5.61 },
		accent = { 60, 220, 255 },
		-- CABIN2 2026-11-24: the screen moved for the driver's eye at x -1.0 (from it the old dash screen was partly hidden by the yoke and stood up
		-- into the road): low on the console, turned 20 degrees toward the driver, on a stalk into the dash. Was at (0.4, 2.465, -3.553),
		-- yaw 0, tilt 21.8, width 1.2, stalk (0.4, 2.22, -3.86).
		screen = { at = Vector3.new(0.45, 2.34, -3.3), yaw = 20, tilt = 18, width = 1.1, stalk = Vector3.new(0.45, 2.72, -3.98) }, -- CABIN2 2026-11-24
		-- CABIN2 2026-11-24: the seat on the template's own lowered shell (hip z -1.5: the back on the backrest), heads capped at 3.55 under the
		-- glass; elbows down and a little in so the driver's outer arm clears the door trim. The passenger = the driver's hips mirrored.
		seat = { hip = Vector3.new(-1, 1.35, -1.5), headTop = 3.55, elbow = Vector3.new(-1, -1, 0) }, -- CABIN2 2026-11-24 (elbow: the modeller's (-0.4, -1, 0) put the real arm 0.047 into the door trim; this one is 0.001 clear, measured in cars2)
		-- MOUNTS 2026-11-24 (user: "make sure it uses the same things like can have a wing ..."; "Yes, add mounts"): the licence plate OFF the
		-- centre line, on the flat right-hand tail panel (Trim), square to it (it faces 9.5 degrees outward). On the centre line no
		-- 1.5 x 0.44 spot exists: the flat band between the lower lip and the grille's fins is 0.22 tall, and any plate there has the
		-- fins standing up to 0.36 through its top (improve\mounts1\tools\mounts_search.lua). Here, measured on the real meshes
		-- (mounts_try.lua): the plate's back 0.002 off .. 0.013 into the panel, nothing in front of it from straight behind.
		plate = { at = Vector3.new(2.3, 1.65, 6.5765), normal = Vector3.new(-0.1645, 0.0013, 0.9864) }, -- MOUNTS 2026-11-24
		-- MOUNTS 2026-11-24: NO `wing`: the template's Trim carries the car's own fixed rear wing (a full-width blade at y 3.33 .. 3.70 over
		-- z 6.05 .. 7.25 on a centre fin). Under it only 0.65 .. 0.90 of room and the fin splits it; on it the game's wing would stand
		-- on top of the car's own; the best try ahead of it (at (0, 2.63, 4.5), width 3.4: it clears the body stowed and raised, its
		-- posts 0.10 into the deck) raises its blade to y 3.31 .. 3.50, level with the own wing 1.1 ahead of its leading edge: a
		-- second wing (improve\mounts1\stills\Devlo_rejected_*.jpg). The shop's wing items do nothing on this body, as before.
	},
	-- Lambro Cyclone (2026-11-21; Creator Store 2298103194; user: "dont use actual names, so use names like Lambro"). Template
	-- RoadsterAssets.Bodies.Cyclone (tools\kit_from_meshes.lua); how each number was measured: [UPDATE TREES\future-cars\rows\Cyclone.lua.
	-- The arch is an estimate as the Devlo's. No accent: it has no Accent mesh.
	-- CABIN 2026-11-24 (user: "1st person for some cars -> not the ones you made but other cars need work", "lambo especially",
	-- "wrong screen , should all have autopilot"; shown the painted roof against the glass roof: "Yes, glass roof"): a two-seat cabin
	-- under a glass roof (variant B, improve\Cyclone\REPORT_B.md). The template (improve\cyclone1\tools\cyclone_template.lua) has the
	-- uploads Cyclone2/Paint (the roof panel cut out), Glass (0.3, no inner sheet), GlassRoof (0.2), Interior (KitRole Interior: the
	-- cabin colour) and CabinTrim (dark, Detail); its glass is no longer opaque (the old `opaqueGlass` build of tools\kit_from_meshes.lua,
	-- Transparency 0, is gone), and KitCar.setInteriorView hides both glass parts in first person. The eyes and yoke below are the
	-- modeller's numbers (improve\Cyclone\export_B\row.json, proved by rays on the meshes there); the screen is the modeller's moved
	-- 0.05 down and made 1.1 wide (see its entry); all proved again on the built car in cars2 (improve\cyclone1\tools\kit_systems_check.lua
	-- sections 8 and 9). Wheels, size, hit, glow, jets, thrusters, pops unchanged.
	Cyclone = {
		module = "KitCar",
		template = "Cyclone",
		size = Vector3.new(7.71, 3.88, 15.62),
		wheels = {
			{ corner = "FL", at = Vector3.new(-2.8945, 1.0482, -4.4933), radius = 1.0482, steer = true },
			{ corner = "FR", at = Vector3.new(2.973, 1.0482, -4.51), radius = 1.0482, steer = true },
			{ corner = "RL", at = Vector3.new(-3.0631, 1.0482, 4.4652), radius = 1.0482, steer = false },
			{ corner = "RR", at = Vector3.new(3.086, 1.0482, 4.5454), radius = 1.0482, steer = false },
		},
		arch = 1.14,
		jets = { Vector3.new(-2.91, 0.07, -2.97), Vector3.new(2.99, 0.07, -2.97), Vector3.new(-3.18, 0.06, 2.91), Vector3.new(3.23, 0.06, 2.91) },
		thrusters = { Vector3.new(-2.58, 1.1, 6.78), Vector3.new(-2.15, 1.14, 6.95), Vector3.new(2.2, 1.15, 6.95), Vector3.new(2.61, 1.1, 6.78) },
		-- CABIN 2026-11-24: the eyes at the seated head's face (z 0.85), 3.30 up: the highest eye that keeps the body's own Trim strip at
		-- the windscreen's top 2.5 degrees over the horizon (2.5 .. 5.8 degrees up); 0.43 under the glass roof (hidden in first person);
		-- road share 0.114 at pitch -8, 0.165 at the rest pitch -5 (REPORT_B.md section 2). Was (0, 3.02, -5.47), over the bonnet (user:
		-- "the lambo the first person view the sides are clipping and the top covers all view": the old shell had no cabin, an opaque roof
		-- 0.2 over that eye and opaque glass).
		eye = Vector3.new(-1.3, 3.3, 0.85),
		eyePassenger = Vector3.new(1.3, 3.3, 0.85),
		-- CABIN 2026-11-24: the Roadster's yoke on the cabin's column stub; eye to hub (0, -0.85, -1.41) = the Roadster's own, so it frames
		-- the same; its full-turn sweep clears the car by 0.065 (the modeller's check), the dash top before the driver 2.40 (limit 2.75)
		yoke = { at = Vector3.new(-1.3, 2.45, -0.56), tilt = 20 },
		hit = { 3.55, 7.13 },
		glow = { halfX = 3.72, front = -8.45, back = 7.17, corner = 2.5, sillX = 3.03, sillY = 0.23, noseW = 4.55, tailW = 3.55, tailZ = 7.02,
			sideZ0 = -3.25, sideZ1 = 3.19, trailX = 3.07, trailZ = 5.06 },
		pops = true, -- (user: "For the lambo ... can you add it to the lambo": the old gear-shift pops)
		-- CABIN 2026-11-24 (user: "wrong screen , should all have autopilot"): the Roadster's centre screen, floating over the console
		-- on a stalk into the dash. The modeller's proposal (REPORT_B.md section 4: at (0.1, 2.42, -0.957), width 1.3) failed one rule
		-- of the game-side check on the built car (cyclone1\tools\kit_systems_check.lua section 8): its bezel's top stood only 2.6 deg
		-- under the car's own dash / cowl line from the eye (the limit is the Roadster's own 4.2), and lowering it alone pushed its corners
		-- out of a 19.5:9 phone's picture and toward the passenger's legs. Here: 0.05 lower and 1.1 wide (same yaw, tilt, stalk end):
		-- all 50 display points seen past the unturned yoke, 2.4 away, about 18 deg off its normal, corners 0.96 / 1.16 of the 16:9 /
		-- 19.5:9 rest picture (the Roadster's own 1.20), the rim 5.0 deg under the car's line, 0.607 clear of the yoke's swept solid, 0.125
		-- clear of the stand-in seated bodies (passenger shin), the bezel 0.024 off the dash behind it.
		screen = { at = Vector3.new(0.1, 2.37, -0.957), yaw = 22, tilt = 12, width = 1.1, stalk = Vector3.new(0.05, 2.3, -1.62) },
		-- SEATS 2026-11-24 (user: "Yes, per-car seats"): the Roadster's seat place (the column stub in the uploaded dash is at x -1.30);
		-- headTop 3.6 under the glass roof (its outside 3.70 over the heads; measured on the real seated R15 with the real meshes,
		-- seats1\tools\restand_dummies.lua + cyclone1\tools\measure_heads.lua: the crown 0.10 under it, the head's box 0.05; the default
		-- R15 at x0.759). elbow: the driver holds the yoke with the elbows down, which keeps the upper arms inside the narrow cabin
		-- (the fixed pose's outer upper arm stood 0.13 out through the side skin at this size, 0.47 before the cap).
		seat = { headTop = 3.6, elbow = Vector3.new(0, -1, 0) },
		-- MOUNTS 2026-11-24 (the coordinator's addition under the user's "make sure it uses the same things like can have a wing": these two
		-- lines may be dropped alone). The game's deck wing on the solid rear deck behind the engine louvres, 3.0 wide: the widest whose
		-- stowed blade clears the deck's raised outer ridges AND whose posts still reach the deck (0.03 into it; 3.2: they stand off).
		-- The Admin wing's necks land 1.0 further forward, on the louvres (0.18 .. 0.20 into them). The plate on the tail panel (Paint)
		-- under the deck lip, on the centre line, square to it (it leans 23 degrees): flat to 0.002, nothing in front of it.
		wing = { at = Vector3.new(0, 2.96, 6.45), normal = Vector3.new(0, 1, 0), width = 3.0 }, -- MOUNTS 2026-11-24
		plate = { at = Vector3.new(0, 1.96, 6.8978), normal = Vector3.new(0, -0.3891, 0.9212) }, -- MOUNTS 2026-11-24
	},
	-- Lambro Solo (2026-11-21; Creator Store 4701421488, the white wedge; "use names like Lambro"). Template RoadsterAssets.Bodies.Solo
	-- (tools\kit_from_meshes.lua); how each number was measured: [UPDATE TREES\future-cars\rows\Solo.lua. The arch is an estimate as the
	-- Devlo's.
	Solo = {
		module = "KitCar",
		template = "Solo",
		size = Vector3.new(6.72, 4.25, 16.0),
		wheels = {
			{ corner = "FL", at = Vector3.new(-2.8335, 1.2365, -4.455), radius = 1.2365, steer = true },
			{ corner = "FR", at = Vector3.new(2.7234, 1.2365, -4.4633), radius = 1.2365, steer = true },
			{ corner = "RL", at = Vector3.new(-2.8348, 1.2365, 4.4789), radius = 1.2365, steer = false },
			{ corner = "RR", at = Vector3.new(2.7545, 1.2365, 4.4797), radius = 1.2365, steer = false },
		},
		arch = 1.33,
		jets = { Vector3.new(-2.9, 0.39, -2.87), Vector3.new(2.85, 0.39, -2.87), Vector3.new(-2.87, 0.39, 2.79), Vector3.new(2.82, 0.39, 2.79) },
		thrusters = { Vector3.new(-0.65, 1.8, 7.3), Vector3.new(0.65, 1.8, 7.3) },
		-- CABIN2 2026-11-24 (user: "1st person for some cars -> not the ones you made but other cars need work", "Yes, per-car seats", "go"): a
		-- ONE-SEAT car on the centre line. The template's Interior is the modeller's Solo2/Interior (the tub widened to 1.9 between the
		-- ledges, a seat with bolsters and a headrest, a binnacle with the column and the screen; improve\cabins2\tools\cabins2_template.lua);
		-- the numbers below are the modeller's (improve\Solo\export_solo\row.json) measured again on the real seated R15 and the real
		-- meshes in cars2 (improve\cabins2\tools\measure_cabins2.lua). The eye at the seated head's face. No eyePassenger: no passenger
		-- can sit (seat.passenger = false). Was (-0.06, 3.45, -1.77).
		eye = Vector3.new(0, 3.759, -0.9), -- CABIN2 2026-11-24
		-- CABIN2 2026-11-24: the Roadster's yoke on the binnacle's column, on the centre line
		yoke = { at = Vector3.new(0, 3, -1.95), tilt = 20 }, -- CABIN2 2026-11-24
		hit = { 3.09, 7.3 },
		glow = { halfX = 3.38, front = -8.46, back = 7.53, corner = 3, sillX = 2.87, sillY = 0.55, noseW = 4.4, tailW = 2.2, tailZ = 7.38,
			sideZ0 = -3.15, sideZ1 = 3.07, trailX = 2.79, trailZ = 5.03 },
		accent = { 60, 220, 255 },
		-- CABIN2 2026-11-24: the centre screen just over the yoke's hub on the binnacle (0.8 wide), facing straight back. (Before: NO `screen`:
		-- the old cockpit's own wheel stood dead ahead of the eye; that wheel is gone from the new Interior.)
		screen = { at = Vector3.new(0, 3.02, -2.78), yaw = 0, tilt = 36, width = 0.8, stalk = Vector3.new(0, 2.68, -2.88) }, -- CABIN2 2026-11-24
		-- CABIN2 2026-11-24: the one seat (passenger = false: VehicleService takes the PassengerSeat off this body; a ride request is refused),
		-- heads capped at 4.05 under the canopy; elbows down and in at 45 degrees so the upper arms clear the tub's ledges.
		seat = { hip = Vector3.new(0, 1.85, -1), passenger = false, headTop = 4.05, elbow = Vector3.new(-1.5, -1, 0) }, -- CABIN2 2026-11-24 (elbow: the modeller's (-1, -1, 0) put the real upper arms 0.081 / 0.025 into the tub's ledge; this one clears it, measured in cars2)
		-- MOUNTS 2026-11-24 (user: "make sure it uses the same things like can have a wing ..."; "Yes, add mounts"): the game's deck wing on
		-- the engine cover's rear, 2.6 wide: the widest whose stowed blade clears the ribbed, crowned cover (its spine and side panels)
		-- AND whose posts still reach the solid deck in the louvre channels (0.04 into it); wider, the posts stand off the deck (2.8:
		-- 0.007, 3.0: 0.05). Stowed and raised, every shop wing item and the Admin wing clear the body (improve\mounts1\tools\mounts_try.lua).
		wing = { at = Vector3.new(0, 3.335, 6.75), normal = Vector3.new(0, 1, 0), width = 2.6 }, -- MOUNTS 2026-11-24
		-- MOUNTS 2026-11-24: the licence plate in the recessed rear valance face (Trim, z 5.44), on the centre line, under the light strip.
		-- NOT fully within the rule (no spot on this tail is): the slot there is 0.38 tall for a 0.44 plate: its bottom edge stands
		-- 0.034 into the slot's lower lip (the rule: 0.03), and 2 of 45 points of its top edge are behind the light strip's lower edge
		-- from straight behind.
		plate = { at = Vector3.new(0, 1.265, 5.4389), normal = Vector3.new(0, 0, 1) }, -- MOUNTS 2026-11-24
	},
	-- Orbit, REMODELLED (2026-11-23, improve rounds 1-5; user: "the monster truck has no interior, and should not be a monster truck it should
	-- be a car that hovers over ground", "remember each car even floating ones need to have the same tieres"): a small closed hover coupe in
	-- the Roadsters' language, Orbit Yellow with a violet halo, a sharp wedge with one dark vent panel under the windscreen (round 8: "fix
	-- radiator on this car looks strange"); it hovers on the game's wheels LAID FLAT in side housings (flat = true, radius 1.25, no tilt).
	-- Template RoadsterAssets.Bodies.Orbit = the uploaded meshes, Paint + Trim NC_TRC_Car_Orbit3_<Role>, the other five NC_TRC_Car_Orbit2_<Role>
	-- (upload\records.json; the MIX in improve\round8\tools\orbit_swap_meshes.lua), Glass 0.4. KEPT OVER THE RESTYLE (2026-11-23): the user
	-- saw the teardrop restyle with its wheels tilted 37 degrees under turbine pods (round 11, uploaded as Orbit4) and preferred this sharper
	-- wedge ("the right car looks strange the old model was better since it was sharper and made more sense"); the restyle is kept as the
	-- template ServerStorage.CarTemplateBackups.Orbit_restyle_tilted_2026_11_23 in cars2 and as improve\Orbit\export\ (its Orbit4 uploads,
	-- unused). The old truck's template is CarTemplateBackups.Orbit_old_2026_11_23. size / hit are over the treads (the body alone is
	-- 6.80 / 3.40 wide). The row below is round 9b's (improve\round9b\stage\src\Shared\BodyKits.lua), put back unchanged in round 12.
	Orbit = {
		module = "KitCar",
		template = "Orbit",
		hover = true,
		size = Vector3.new(7.4, 4.3, 13.45),
		wheels = {
			{ corner = "FL", at = Vector3.new(-2.45, 1.255, -4.75), radius = 1.25, flat = true, tilt = 0, steer = false },
			{ corner = "FR", at = Vector3.new(2.45, 1.255, -4.75), radius = 1.25, flat = true, tilt = 0, steer = false },
			{ corner = "RL", at = Vector3.new(-2.45, 1.35, 4.5), radius = 1.25, flat = true, tilt = 0, steer = false },
			{ corner = "RR", at = Vector3.new(2.45, 1.35, 4.5), radius = 1.25, flat = true, tilt = 0, steer = false },
		},
		jets = { Vector3.new(-2.45, 1.255, -4.75), Vector3.new(2.45, 1.255, -4.75), Vector3.new(-2.45, 1.35, 4.5), Vector3.new(2.45, 1.35, 4.5) },
		thrusters = { Vector3.new(-0.72, 1.459, 6.159), Vector3.new(0.72, 1.459, 6.159) },
		eye = Vector3.new(-1.3, 3.5, 1.1),
		eyePassenger = Vector3.new(1.3, 3.5, 1.1),
		hit = { 3.7, 6.8 },
		glow = { halfX = 3.4, front = -6.8, back = 6.65, corner = 1.25, sillX = 3.04, sillY = 0.86, endY = 0.89, noseW = 4.96, tailW = 5.1, tailZ = 6.05,
			sideZ0 = -3.38, sideZ1 = 3.13, trailX = 2.45, trailZ = 6.05 },
		accent = { 176, 72, 255 },
		trim = { 30, 31, 35 },
		wing = { at = Vector3.new(0, 3.32, 5.66), normal = Vector3.new(0, 1, 0), width = 4.44 },
		yoke = { at = Vector3.new(-1.3, 2.6, -0.36), tilt = 20 },
		plate = { at = Vector3.new(0, 2.15, 6.394), normal = Vector3.new(0, -0.243, 0.97) },
		-- SCREEN 2026-11-24: the Roadster's way: floating in front of the dash's rear face (z -1.02 at its lip, top 2.64), turned 18 degrees
		-- to the driver, on a stalk out of the dash's own screen recess (x +-0.55, y 2.18 .. 2.48, 0.04 deep: 1.1 x 0.3, too small and too
		-- low to hold a readable display itself, and the face leans away from the eye). From the eye: 2.60 away, 23.6 deg off its normal, all 50
		-- points seen past the yoke, the corners reach 1.07 / 1.14 (16:9 / phone; the Roadster's own 1.20), the rim 4.7 deg under the car's
		-- own line (the Roadster's 4.2); 0.012 off the dash's lip, 0.66 clear of the yoke's swept solid, 0.20 of the passenger's thigh.
		screen = { at = Vector3.new(0.3, 2.58, -0.76), yaw = 18, tilt = 12, width = 1.25, stalk = Vector3.new(0.15, 2.33, -1.16) },
	},
	-- Nightfall, REMODELLED (2026-11-23, improve rounds 1-5; user: "Nightfall needs to not be floating"), then RESTYLED (round 9; user:
	-- "make sure models look like modern futuristic cars", shown the preview: "Yes, upload both"): the low, wide hypercar ON THE GAME'S
	-- WHEELS (radius 1.30 in four real arches; no `hover`), flying buttresses, the thrusters inside the diffuser. Template
	-- RoadsterAssets.Bodies.Nightfall = the uploaded meshes NC_TRC_Car_Nightfall3_<Role> (upload\records.json, keys Nightfall3/<Role>;
	-- improve\round6\tools\kit_from_meshes2.lua), two glass meshes (Glass 0.14, GlassRoof 0.10: the coordinator's darker visor, round 9b);
	-- the round-4 template is ServerStorage.CarTemplateBackups.Nightfall_round4_2026_11_23. Every number: improve\Nightfall\REPORT.md.
	Nightfall = {
		module = "KitCar",
		template = "Nightfall",
		size = Vector3.new(7.1, 4.191, 16.248),
		wheels = {
			{ corner = "FL", at = Vector3.new(-2.8, 1.3, -4.85), radius = 1.3, steer = true },
			{ corner = "FR", at = Vector3.new(2.8, 1.3, -4.85), radius = 1.3, steer = true },
			{ corner = "RL", at = Vector3.new(-2.8, 1.3, 4.95), radius = 1.3, steer = false },
			{ corner = "RR", at = Vector3.new(2.8, 1.3, 4.95), radius = 1.3, steer = false },
		},
		arch = 1.41,
		jets = { Vector3.new(-1.29, 0.44, -4.85), Vector3.new(1.29, 0.44, -4.85), Vector3.new(-1.86, 0.46, 4.95), Vector3.new(1.86, 0.46, 4.95) },
		thrusters = { Vector3.new(-1.68, 0.9, 7.09), Vector3.new(-0.56, 0.9, 7.09), Vector3.new(0.56, 0.9, 7.09), Vector3.new(1.68, 0.9, 7.09) },
		eye = Vector3.new(-1.3, 3.45, 1.05),
		eyePassenger = Vector3.new(1.3, 3.45, 1.05),
		hit = { 3.25, 7.35 },
		glow = { halfX = 3.52, front = -8.2, back = 8.05, corner = 2.4, sillX = 2.7, sillY = 0.39, endY = 0.37, noseW = 4.39, tailW = 5.95,
			tailZ = 7.65, sideZ0 = -3.12, sideZ1 = 3.25, trailX = 2.8, trailZ = 5.5 },
		accent = { 108, 108, 255 },
		trim = { 24, 25, 28 },
		wing = { at = Vector3.new(0, 2.66, 7.4), normal = Vector3.new(0, 1, 0), width = 6.9 },
		yoke = { at = Vector3.new(-1.3, 2.6, -0.36), tilt = 20 },
		plate = { at = Vector3.new(0, 1.96, 8.05), normal = Vector3.new(0, 0, 1) },
		-- SCREEN 2026-11-24: as the Orbit's, in front of the dash's upright rear face (z -0.72, top 2.62: only 0.36 ahead of the yoke's hub,
		-- so the display is the narrowest of the cars' and turned least: 1.15 wide, 12 degrees), its stalk out of the dash's recess (x +-0.45,
		-- y 2.18 .. 2.43, 0.07 deep). From the eye: 2.30 away, 31.7 deg off its normal, all 50 points seen past the yoke, the corners reach
		-- 1.17 / 1.17 (the Roadster's own 1.20), the rim 6.5 deg under the car's own line (the Roadster's 4.2); 0.049 off the dash's face,
		-- 0.41 clear of the yoke's swept solid, 0.095 of the stand-in driver's forearm (a 0.9-thick capsule to the right grip).
		screen = { at = Vector3.new(0.21, 2.68, -0.527), yaw = 12, tilt = 12, width = 1.15, stalk = Vector3.new(0.05, 2.3, -0.8) },
	},
	-- Solara (2026-11-21, working name; the second car after [ new models\refs\, tools\model_cars.py). REMODELLED 2026-11-23 (user: "remember
	-- to use the wheels, make models similar to roadster v1,v2, colors need more variety"), then RESTYLED (round 9; user: "make sure models
	-- look like modern futuristic cars", shown the preview: "Yes, upload both"): the long champagne streamliner on the Roadster's wheels
	-- (radius 1.35), amber light, tan cabin. Template RoadsterAssets.Bodies.Solara = the uploaded meshes Solara3 (10,958 triangles,
	-- upload\records.json; improve\round6\tools\kit_from_meshes2.lua), Glass 0.10 (round 9b); its numbers: improve\Solara\REPORT.md.
	-- The round-4 template: ServerStorage.CarTemplateBackups.Solara_round4_2026_11_23.
	-- (2026-11-23, round 15: THE WEDGE PROW. User, of the restyled Solara: "left is okay, not a big fan of the front"; picked "A: pointed
	-- prow"; its first build read lumpy in Roblox ("Yes, redo it"); shown the second's Roblox stills: "Yes, upload". Paint, Trim, Accent,
	-- HeadLamp = the Solara4 uploads, the other three Solara3's. Five numbers changed with it (improve\Solara\REPORT.md): size
	-- 6.824 x 16.77 -> 6.823 x 16.95 (the point stands at z -8.60), hit's half length 7.65 -> 7.73, glow front -8.3 -> -8.55,
	-- endY 0.32 -> 0.26, noseW 4.72 -> 2.0.)
	Solara = {
		module = "KitCar",
		template = "Solara",
		size = Vector3.new(6.823, 4.31, 16.95),
		wheels = {
			{ corner = "FL", at = Vector3.new(-2.83, 1.35, -4.9), radius = 1.35, steer = true },
			{ corner = "FR", at = Vector3.new(2.83, 1.35, -4.9), radius = 1.35, steer = true },
			{ corner = "RL", at = Vector3.new(-2.83, 1.35, 5.0), radius = 1.35, steer = false },
			{ corner = "RR", at = Vector3.new(2.83, 1.35, 5.0), radius = 1.35, steer = false },
		},
		arch = 1.59,
		jets = { Vector3.new(-1.3, 0.36, -4.9), Vector3.new(1.3, 0.36, -4.9), Vector3.new(-1.85, 0.36, 5.0), Vector3.new(1.85, 0.36, 5.0) },
		thrusters = { Vector3.new(-0.416, 0.827, 7.97), Vector3.new(-1.21, 0.827, 7.924), Vector3.new(0.416, 0.827, 7.97), Vector3.new(1.21, 0.827, 7.924) },
		eye = Vector3.new(-1.3, 3.45, 1.05),
		eyePassenger = Vector3.new(1.3, 3.45, 1.05),
		hit = { 3.14, 7.73 },
		glow = { halfX = 3.46, front = -8.55, back = 8.35, corner = 0.5, sillX = 2.26, sillY = 0.38, endY = 0.26, noseW = 2.0, tailW = 4.29, tailZ = 7.95,
			sideZ0 = -3.19, sideZ1 = 3.37, trailX = 2.83, trailZ = 5.55 },
		accent = { 255, 128, 24 },
		trim = { 30, 31, 35 },
		wing = { at = Vector3.new(0, 2.68, 7.0), normal = Vector3.new(0, 1, 0), width = 4.6 },
		yoke = { at = Vector3.new(-1.3, 2.6, -0.36), tilt = 20 },
		plate = { at = Vector3.new(0, 1.5, 8.214), normal = Vector3.new(0, 0, 1) },
		-- SCREEN 2026-11-24: as the Orbit's, in front of the dash's upright rear face (z -0.95, top 2.55), turned 16 degrees to the driver,
		-- its stalk out of the dash's recess (x +-0.45, y 1.98 .. 2.43, 0.07 deep: 0.84 x 0.44 at y 2.2, 45 degrees off the eye's line).
		-- From the eye: 2.42 away, 23.8 deg off its normal, all 50 points seen past the yoke, the corners reach 1.04 / 1.09 (the Roadster's
		-- own 1.20), the rim 5.3 deg under the car's own line (the Roadster's 4.2); 0.021 off the dash's face, 0.52 clear of the yoke's swept
		-- solid, 0.20 of the stand-in driver's forearm.
		screen = { at = Vector3.new(0.15, 2.62, -0.73), yaw = 16, tilt = 12, width = 1.25, stalk = Vector3.new(0, 2.25, -1.03) },
	},
	-- Neon Rider (2026-11-21; Creator Store 182563380, the bike; user: "use 182563380 too as a bike ... make parts of it glow. this should be
	-- a robux item only", "Show the rider"). Template RoadsterAssets.Bodies.NeonRider (tools\bike_intake.lua, tools\kit_template.lua); how
	-- each number was measured: [UPDATE TREES\future-cars\rows\NeonRider.lua. Two wheels drawn on the four physics ones: both knuckles at
	-- x -0.01, so CarVisualController pairs them with the left physics wheels (FL / RL) and their WheelOffset (+3.19) puts them back on the
	-- centre line. The arch is an estimate as the Devlo's. Its wheels are drawn x0.85 across (tools\kit_template.lua `wheelScale`; user:
	-- "make the wheel not clip into the parts above it": the rings reached 0.30 into the fenders).
	-- TURNED ROUND (2026-11-21, later; user, having driven it live: "the bike though the handel and the player faces the wrong way", asked
	-- what they see: "drives backwards and rider is backwards on the bike"): the Creator Store model's own front is its low end with the
	-- bar behind the wheel (a lie-forward light cycle), which reads in play as a motorbike driving tail first. The template is turned 180
	-- degrees about its root (the tall fin end leads now), its bar moved up in front of the rider (centre (0, 4.0, -1.85), 3.4 long, on the
	-- console's top) and the rider sits in the dip behind the console, leaning 45 degrees to it. Every number below is in the turned frame;
	-- the bar's place, the pose, the eye and the thruster are the coordinator's, measured on the turned template (top profile by rays, the
	-- pose by the joints' own frames), seen by nobody. Before: backups\2026-11-21-bike-turn\ (the old template: ServerStorage.CarTemplateBackups).
	NeonRider = {
		module = "KitCar",
		template = "NeonRider",
		size = Vector3.new(4.8, 3.97, 11.06),
		wheels = {
			{ corner = "FL", at = Vector3.new(-0.01, 1.532, -4.0), radius = 1.528, steer = true },
			{ corner = "RL", at = Vector3.new(-0.01, 1.529, 3.999), radius = 1.528, steer = false },
		},
		arch = 1.62,
		jets = { Vector3.new(-0.7, 0.95, -1.8), Vector3.new(0.7, 0.95, -1.8), Vector3.new(-0.7, 0.9, 1.8), Vector3.new(0.7, 0.9, 1.8) },
		thrusters = { Vector3.new(0, 3.3, 4.7) },
		sideJets = Vector3.new(0.95, 1.9, -1.8),
		eye = Vector3.new(0, 5.77, -0.91),
		hit = { 2.4, 5.53 },
		glow = { halfX = 0.96, front = -5.53, back = 5.53, corner = 0.96, sillX = 0.7, sillY = 0.9, endY = 1.0, noseW = 0.6, tailW = 0.6, tailZ = 4.78,
			sideZ0 = -2.2, sideZ1 = 2.2, trailX = 0.5, trailZ = 4.55 },
		accent = { 60, 220, 255 },
		rider = { hip = Vector3.new(0, 3.6, 0.9), lean = 45, grip = Vector3.new(1.3, 4.0, -1.85), foot = Vector3.new(1.25, 2.4, 0.8) },
		-- (SCREEN 2026-11-24: NO `screen`: an open bike with no dash.)
	},
}

-- A body's row; nil or an id with no row = the Roadster's.
function BodyKits.get(id: string?): any
	return BodyKits.Rows[id :: any] or BodyKits.Rows.Roadster
end

-- My car's box against traffic and the police (half width, half length).
function BodyKits.hit(id: string?): (number, number)
	local h = BodyKits.get(id).hit or BodyKits.Rows.Roadster.hit
	return h[1], h[2]
end

-- The row's wing mount as Visuals' WING.place takes it: { cf = the deck frame (Y = the normal, X = the car's right kept square to it),
-- half = the blade's half span or nil }; nil without a `wing`.
function BodyKits.wingMount(row: any): any
	local w = row and row.wing
	if not w then
		return nil
	end
	local up = if typeof(w.normal) == "Vector3" and w.normal.Magnitude > 1e-6 then w.normal.Unit else Vector3.yAxis
	local right = (Vector3.xAxis - up * up.X).Unit
	return { cf = CFrame.fromMatrix(w.at, right, up), half = if type(w.width) == "number" then w.width / 2 else nil }
end

-- The row's yoke frame (x right, y up, +z toward the driver: Visuals' YOKE_CF on the Roadster); nil without a `yoke`.
function BodyKits.yokeFrame(row: any): CFrame?
	local y = row and row.yoke
	if not y then
		return nil
	end
	return CFrame.new(y.at) * CFrame.Angles(math.rad(-(if type(y.tilt) == "number" then y.tilt else 20)), 0, 0)
end

-- SCREEN 2026-11-24: the row's centre screen as Visuals' buildCenterScreen takes it: { cf = the display part's frame (its +Z = the
-- display's face, toward the cabin; Visuals' SCREEN_CF on the Roadster: yaw 22, tilt 12), size = Vector3 (width, width x 387 / 800,
-- 0.04), stalk = the stalk's far end or nil }; nil without a `screen`.
BodyKits.Screen = { yaw = 22, tilt = 12, width = 1.3, min = 0.6, max = 1.5, ratio = 387 / 800, thick = 0.04 }
function BodyKits.screenFrame(row: any): any
	local s = row and row.screen
	if not s then
		return nil
	end
	local S = BodyKits.Screen
	local yaw = if type(s.yaw) == "number" then s.yaw else S.yaw
	local tilt = if type(s.tilt) == "number" then s.tilt else S.tilt
	local w = math.clamp(if type(s.width) == "number" then s.width else S.width, S.min, S.max)
	return {
		cf = CFrame.new(s.at) * CFrame.Angles(0, math.rad(-yaw), 0) * CFrame.Angles(math.rad(-tilt), 0, 0),
		size = Vector3.new(w, w * S.ratio, S.thick),
		stalk = if typeof(s.stalk) == "Vector3" then s.stalk else nil,
	}
end

-- A flat (hover) wheel's knuckle frame: at its centre, its X axis = the wheel's axle turned so the rim's outer face looks down (a right
-- wheel's outer face is its knuckle's +X, a left wheel's its -X: Visuals' wheel turns the left tyre half round, by the sign of its x as
-- here), `tilt` degrees outward.
function BodyKits.flatFrame(w: any): CFrame
	local side = if w.at.X < 0 then -1 else 1
	local tilt = math.rad(if type(w.tilt) == "number" then w.tilt else 0)
	return CFrame.new(w.at) * CFrame.Angles(0, 0, side * (tilt - math.pi / 2))
end
-- The default turns a second of a hover car's flat wheels (row `hoverSpin`).
BodyKits.HoverSpin = 0.2

-- The row's licence plate frame for Visuals' REAR.plate (+X = out of its face, Y = up, Z = across), the plate standing proud of the
-- surface by its own half thickness and a hair; nil without a `plate`.
function BodyKits.plateFrame(row: any): CFrame?
	local p = row and row.plate
	if not p then
		return nil
	end
	local out = if typeof(p.normal) == "Vector3" and p.normal.Magnitude > 1e-6 then p.normal.Unit else Vector3.zAxis
	local up = (Vector3.yAxis - out * out.Y).Unit
	return CFrame.fromMatrix(p.at + out * 0.012, out, up)
end

-- The first-person eye in the visual's frame (the driver's, or the passenger's).
function BodyKits.eye(id: string?, passenger: boolean?): Vector3
	local row, R = BodyKits.get(id), BodyKits.Rows.Roadster
	return if passenger then row.eyePassenger or row.eye or R.eyePassenger else row.eye or R.eye
end

-- SEATS 2026-11-24: the seats of a body without `seat` (every car before this date: the Roadster's seat), ONE place for these numbers
-- (moved here from VehicleService SEATS and DriverPose HIP / CUSHION_Y / ROOF_Y / RECLINE, which read them from here, unchanged):
--   hip      the hip joint of a standard R15 occupant (car frame; DriverPose.HIP, Visuals SEAT)
--   cushion  the cushion's top under the hips (car frame; DriverPose.CUSHION_Y)
--   roof     the highest head top allowed (car frame; DriverPose.ROOF_Y: the reclined body's axis, see the `seat` entry above)
--   recline  degrees (VehicleService's seat attribute Recline, DriverPose.RECLINE, Visuals SEAT)
--   at       VehicleService's invisible Seat part, chassis space (the chassis rides 1.85 over the road)
--   maxHead  the seat's attribute MaxHead, chassis space (= roof - 1.85)
--   minButt  the seat's attribute MinButt, chassis space: where the seat of the pants rests (~0.88 - 1.85, a little into the cushion)
-- custom = false: every reader keeps its own code of before 2026-11-24 for these seats.
BodyKits.Seat = {
	Driver = { custom = false, passenger = false, hip = Vector3.new(-1.3, 1.35, 0.75), cushion = 0.85, roof = 3.83, recline = 18,
		at = Vector3.new(-1.3, -1.25, 0.6), maxHead = 1.98, minButt = -1.02 },
	Passenger = { custom = false, passenger = true, hip = Vector3.new(1.3, 1.35, 0.75), cushion = 0.85, roof = 3.83, recline = 18,
		at = Vector3.new(1.3, -1.25, 0.6), maxHead = 1.98, minButt = -1.02 },
	-- the least an avatar is scaled to on a seat of a body WITH `seat` (x its own size; the Roadster's seat keeps its own floors: x0.78 in
	-- CharacterService, x0.7 in DriverPose.fitScale). Checked in cars2 (seats1\tools\seats_check.lua): the default R15 needs x0.759 under
	-- the Cyclone's headTop, so x0.6 holds avatars up to ~1.26 x its height; at 0.7 everything over ~1.08 x stood through the roof.
	MinScale = 0.6,
}
-- SEATS 2026-11-24: one seat of a body (the driver's, or the passenger's with `passenger`), as above. A row with `seat`: custom = true,
-- the seat moved by its hip - the Roadster's (at, cushion, minButt follow), headTop = the row's exact cap, roof = headTop (the cap the
-- menu chase / films fit to), maxHead = the same cap in chassis space (VehicleService puts it in the seat's attribute HeadTop too,
-- which tells CharacterService to fit exactly), recline = the row's or 18. A malformed entry is ignored (the Roadster's, with a warning).
-- Cached: the same table for the same body and seat; never write into it.
local seatCache: { [string]: any } = {}
function BodyKits.seat(id: string?, passenger: boolean?): any
	local row = BodyKits.get(id)
	local def = if passenger then BodyKits.Seat.Passenger else BodyKits.Seat.Driver
	local e = row.seat
	if e == nil then
		return def
	end
	local key = tostring(id) .. (if passenger then "|p" else "|d")
	local got = seatCache[key]
	if got then
		return got
	end
	local hip = if passenger then e.passenger else e.hip
	-- SEATS2 2026-11-24: a one-seat car's passenger seat: the driver's numbers mirrored (nothing that asks indexes nil), `none` = true
	local none = passenger == true and e.passenger == false
	if none then
		hip = nil
	end
	if passenger and hip == nil then
		hip = if typeof(e.hip) == "Vector3" then Vector3.new(-e.hip.X, e.hip.Y, e.hip.Z) else nil
	end
	hip = hip or def.hip
	if typeof(hip) ~= "Vector3" or type(e.headTop) ~= "number" or (e.recline ~= nil and type(e.recline) ~= "number")
		or (e.elbow ~= nil and typeof(e.elbow) ~= "Vector3")
		or (e.passenger ~= nil and e.passenger ~= false and typeof(e.passenger) ~= "Vector3") then -- SEATS2 2026-11-24: + passenger's type
		warn("[BodyKits] row " .. tostring(id) .. ": a malformed `seat` (the Roadster's seat used)")
		seatCache[key] = def
		return def
	end
	local d = hip - def.hip
	got = {
		custom = true,
		passenger = passenger == true,
		hip = hip,
		cushion = def.cushion + d.Y,
		headTop = e.headTop,
		roof = e.headTop,
		recline = e.recline or def.recline,
		at = def.at + d,
		maxHead = def.maxHead + (e.headTop - def.roof),
		minButt = def.minButt + d.Y,
		minScale = BodyKits.Seat.MinScale,
		elbow = if passenger or row.yoke == nil then nil else e.elbow, -- the driver's held yoke (see `seat` above)
		none = if none then true else nil, -- SEATS2 2026-11-24: a one-seat car's passenger seat (there is none)
	}
	seatCache[key] = got
	return got
end

-- SEATS2 2026-11-24: whether a body offers a passenger seat (false only for a row whose `seat` says passenger = false; a malformed
-- entry is the Roadster's: true). VehicleService (the seat part), CharacterService (RideCar), DriverPoseController, the films.
function BodyKits.hasPassenger(id: string?): boolean
	return not BodyKits.seat(id, true).none
end

return BodyKits
