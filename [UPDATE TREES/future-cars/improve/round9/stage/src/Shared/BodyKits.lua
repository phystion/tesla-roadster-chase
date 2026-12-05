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
		eye = Vector3.new(-0.02, 3.45, -1.44),
		hit = { 3.32, 7.3 },
		glow = { halfX = 3.55, front = -8.5, back = 7.5, corner = 2, sillX = 2.7, sillY = 0.43, noseW = 3.4, tailW = 6.1, tailZ = 7.35,
			sideZ0 = -3.75, sideZ1 = 3.65, trailX = 2.92, trailZ = 5.61 },
		accent = { 60, 220, 255 },
	},
	-- Lambro Cyclone (2026-11-21; Creator Store 2298103194; user: "dont use actual names, so use names like Lambro"). Template
	-- RoadsterAssets.Bodies.Cyclone (tools\kit_from_meshes.lua); how each number was measured: [UPDATE TREES\future-cars\rows\Cyclone.lua.
	-- The arch is an estimate as the Devlo's. No accent: it has no Accent mesh.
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
		eye = Vector3.new(0, 3.02, -5.47), -- (over the bonnet: user, "the lambo the first person view the sides are clipping and the top covers all view")
		hit = { 3.55, 7.13 },
		glow = { halfX = 3.72, front = -8.45, back = 7.17, corner = 2.5, sillX = 3.03, sillY = 0.23, noseW = 4.55, tailW = 3.55, tailZ = 7.02,
			sideZ0 = -3.25, sideZ1 = 3.19, trailX = 3.07, trailZ = 5.06 },
		pops = true, -- (user: "For the lambo ... can you add it to the lambo": the old gear-shift pops)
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
		eye = Vector3.new(-0.06, 3.45, -1.77),
		hit = { 3.09, 7.3 },
		glow = { halfX = 3.38, front = -8.46, back = 7.53, corner = 3, sillX = 2.87, sillY = 0.55, noseW = 4.4, tailW = 2.2, tailZ = 7.38,
			sideZ0 = -3.15, sideZ1 = 3.07, trailX = 2.79, trailZ = 5.03 },
		accent = { 60, 220, 255 },
	},
	-- Orbit, REMODELLED (2026-11-23, improve rounds 1-5; user: "the monster truck has no interior, and should not be a monster truck it should
	-- be a car that hovers over ground", "remember each car even floating ones need to have the same tieres"): a small closed hover coupe in
	-- the Roadsters' language, Orbit Yellow with a violet halo; it hovers on the game's wheels LAID FLAT in side housings (flat = true,
	-- radius 1.25, no tilt). Template RoadsterAssets.Bodies.Orbit = the uploaded meshes NC_TRC_Car_Orbit2_<Role> (upload\records.json, keys
	-- Orbit2/<Role>; improve\round6\tools\kit_from_meshes2.lua); the old truck's template is ServerStorage.CarTemplateBackups.Orbit_old_2026_11_23.
	-- size / hit are over the treads (the body alone is 6.80 / 3.40 wide). Every number: improve\Orbit\REPORT.md.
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
	},
	-- Nightfall, REMODELLED (2026-11-23, improve rounds 1-5; user: "Nightfall needs to not be floating"): a low midnight-violet coupe in the
	-- Roadsters' language ON THE GAME'S WHEELS (radius 1.30 in four real arches; no `hover`). Template RoadsterAssets.Bodies.Nightfall = the
	-- uploaded meshes NC_TRC_Car_Nightfall2_<Role>, two glass meshes (Glass 0.28, GlassRoof 0.20); the old hover coupe's template is
	-- ServerStorage.CarTemplateBackups.Nightfall_old_2026_11_23. Every number: improve\Nightfall\REPORT.md.
	Nightfall = {
		module = "KitCar",
		template = "Nightfall",
		size = Vector3.new(7.04, 4.18, 16.325),
		wheels = {
			{ corner = "FL", at = Vector3.new(-2.8, 1.3, -4.85), radius = 1.3, steer = true },
			{ corner = "FR", at = Vector3.new(2.8, 1.3, -4.85), radius = 1.3, steer = true },
			{ corner = "RL", at = Vector3.new(-2.8, 1.3, 4.95), radius = 1.3, steer = false },
			{ corner = "RR", at = Vector3.new(2.8, 1.3, 4.95), radius = 1.3, steer = false },
		},
		arch = 1.41,
		jets = { Vector3.new(-1.29, 0.44, -4.85), Vector3.new(1.29, 0.44, -4.85), Vector3.new(-1.86, 0.46, 4.95), Vector3.new(1.86, 0.46, 4.95) },
		thrusters = { Vector3.new(-1.68, 1.28, 7.84), Vector3.new(-0.56, 1.28, 7.84), Vector3.new(0.56, 1.28, 7.84), Vector3.new(1.68, 1.28, 7.84) },
		eye = Vector3.new(-1.3, 3.45, 1.05),
		eyePassenger = Vector3.new(1.3, 3.45, 1.05),
		hit = { 3.25, 7.35 },
		glow = { halfX = 3.51, front = -8.28, back = 8.05, corner = 2.4, sillX = 2.58, sillY = 0.39, endY = 0.35, noseW = 2.21, tailW = 5.6,
			tailZ = 7.65, sideZ0 = -3.12, sideZ1 = 3.25, trailX = 2.8, trailZ = 5.5 },
		accent = { 128, 96, 255 },
		trim = { 24, 25, 28 },
		wing = { at = Vector3.new(0, 2.96, 7.4), normal = Vector3.new(0, 1, 0), width = 6.4 },
		yoke = { at = Vector3.new(-1.3, 2.6, -0.36), tilt = 20 },
		plate = { at = Vector3.new(0, 2.22, 8.05), normal = Vector3.new(0, 0, 1) },
	},
	-- Solara (2026-11-21, working name; the second car after [ new models\refs\, tools\model_cars.py). REMODELLED 2026-11-23 (user: "remember
	-- to use the wheels, make models similar to roadster v1,v2, colors need more variety"): a closed champagne grand tourer on the Roadster's
	-- wheels (radius 1.35), amber light, tan cabin. Template RoadsterAssets.Bodies.Solara from the uploaded meshes Solara2 (11,814 triangles,
	-- upload\records.json; improve\round6\tools\kit_from_meshes2.lua); its numbers measured on that template (improve\Solara\REPORT.md).
	-- The old template: ServerStorage.CarTemplateBackups.Solara_old_2026_11_23.
	Solara = {
		module = "KitCar",
		template = "Solara",
		size = Vector3.new(6.824, 4.257, 16.77),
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
		hit = { 3.14, 7.65 },
		glow = { halfX = 3.46, front = -8.3, back = 8.35, corner = 0.5, sillX = 2.26, sillY = 0.38, endY = 0.32, noseW = 4.72, tailW = 4.29, tailZ = 7.95,
			sideZ0 = -3.19, sideZ1 = 3.37, trailX = 2.83, trailZ = 5.55 },
		accent = { 255, 128, 24 },
		trim = { 30, 31, 35 },
		wing = { at = Vector3.new(0, 2.45, 7.05), normal = Vector3.new(0, 1, 0), width = 4.6 },
		yoke = { at = Vector3.new(-1.3, 2.6, -0.36), tilt = 20 },
		plate = { at = Vector3.new(0, 1.5, 8.214), normal = Vector3.new(0, 0, 1) },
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
	},
	-- THE MODERN RESTYLE, PREVIEW ONLY (2026-11-23, round 9a; user: "make sure models look like modern futuristic cars"; the brief
	-- improve\BRIEF_Round6_modern.md): three rows for the local copy cars2 only, each with its template in RoadsterAssets.BodiesPreview built
	-- from the modeller's new OBJs (improve\<Car>\export\) as EditableMeshes (improve\round2\tools\build_preview_templates.lua): NOT
	-- uploaded, NOT SAVE-SAFE. Every number from that car's REPORT.md / export\report.json. No Config.Cosmetics.Body rows: not in the shop.
	-- The real rows `Orbit` / `Nightfall` / `Solara` above stay as they are.
	-- Orbit (round 6 restyle): a one-volume teardrop hover coupe; the four flat wheels in round turbine nacelles at x +-2.10.
	OrbitNew = {
		module = "KitCar",
		template = "Orbit",
		folder = "BodiesPreview",
		hover = true,
		size = Vector3.new(7.43, 4.3, 13.8),
		wheels = {
			{ corner = "FL", at = Vector3.new(-2.1, 1.255, -4.95), radius = 1.25, flat = true, tilt = 0, steer = false },
			{ corner = "FR", at = Vector3.new(2.1, 1.255, -4.95), radius = 1.25, flat = true, tilt = 0, steer = false },
			{ corner = "RL", at = Vector3.new(-2.1, 1.35, 4.6), radius = 1.25, flat = true, tilt = 0, steer = false },
			{ corner = "RR", at = Vector3.new(2.1, 1.35, 4.6), radius = 1.25, flat = true, tilt = 0, steer = false },
		},
		jets = { Vector3.new(-2.1, 1.255, -4.95), Vector3.new(2.1, 1.255, -4.95), Vector3.new(-2.1, 1.35, 4.6), Vector3.new(2.1, 1.35, 4.6) },
		thrusters = { Vector3.new(-0.82, 1.467, 6.144), Vector3.new(0.82, 1.467, 6.144) },
		eye = Vector3.new(-1.3, 3.5, 1.1),
		eyePassenger = Vector3.new(1.3, 3.5, 1.1),
		hit = { 3.71, 6.95 },
		glow = { halfX = 3.72, front = -6.85, back = 6.95, corner = 2.02, sillX = 3.1, sillY = 0.86, endY = 0.8, noseW = 1.6, tailW = 3.6, tailZ = 6.35,
			sideZ0 = -3.48, sideZ1 = 3.13, trailX = 2.1, trailZ = 6.15 },
		accent = { 176, 72, 255 },
		trim = { 30, 31, 35 },
		wing = { at = Vector3.new(0, 3.0492, 5.66), normal = Vector3.new(0, 1, 0), width = 4.44 },
		yoke = { at = Vector3.new(-1.3, 2.6, -0.36), tilt = 20 },
		plate = { at = Vector3.new(0, 2.3, 6.751), normal = Vector3.new(0, -0.287, 0.958) },
	},
	-- Nightfall (round 5 restyle): the low, wide hypercar on the game's wheels (radius 1.30), thrusters inside the diffuser, a wider wing.
	NightfallNew = {
		module = "KitCar",
		template = "Nightfall",
		folder = "BodiesPreview",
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
	},
	-- Solara (round 6 restyle): the long streamliner on the Roadster's wheels (radius 1.35); size height 4.31, wing pad at y 2.68, z 7.00.
	SolaraNew = {
		module = "KitCar",
		template = "Solara",
		folder = "BodiesPreview",
		size = Vector3.new(6.824, 4.31, 16.77),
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
		hit = { 3.14, 7.65 },
		glow = { halfX = 3.46, front = -8.3, back = 8.35, corner = 0.5, sillX = 2.26, sillY = 0.38, endY = 0.32, noseW = 4.72, tailW = 4.29, tailZ = 7.95,
			sideZ0 = -3.19, sideZ1 = 3.37, trailX = 2.83, trailZ = 5.55 },
		accent = { 255, 128, 24 },
		trim = { 30, 31, 35 },
		wing = { at = Vector3.new(0, 2.68, 7.0), normal = Vector3.new(0, 1, 0), width = 4.6 },
		yoke = { at = Vector3.new(-1.3, 2.6, -0.36), tilt = 20 },
		plate = { at = Vector3.new(0, 1.5, 8.214), normal = Vector3.new(0, 0, 1) },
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

return BodyKits
