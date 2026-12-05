--!strict
-- BodyKits (2026-11-21, the future cars; user: "for the futuristic car, we need to do a combination of making new ones in roblox referencing images,
-- using toolbox ones i give you ... and then also i have 1 meshy one that I want you to setup"): how each body is BUILT, keyed by the same id as its
-- shop row (Config.Cosmetics.Body). A new car = one row here + one Config row + its template model (ReplicatedStorage.RoadsterAssets.Bodies).
-- Read by Visuals' dispatcher (which module builds it), CosmeticTiers.kitFor (underglow / trail), PaintStars (paint stars), the camera's first-person
-- eye, the traffic and police hit boxes, TireFx (hover) and ExhaustFx (side jets). Server and client; requires nothing.
-- Row fields (all optional but `module`):
--   module      "Visuals" | "VisualsV2" | "KitCar": the module that builds it
--   template    the model's name under RoadsterAssets.Bodies (KitCar)
--   size        Vector3 (W, H, L) of the visual
--   wheels      { { corner = "FL" | "FR" | "RL" | "RR", at = Vector3 axle centre, radius = number, steer = bool } }; none with `hover`;
--               a corner with no hub in the template (KitWheel) wears the Roadster's wheel scaled to `radius` (KitCar)
--   hover       no wheels drawn, no tyre marks / smoke / sounds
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
	-- Orbit (2026-11-21; the monster-truck shell, user: "Monster truck", then "make the \"monster truck\" lower to the ground why are the
	-- wheels so big"). Template RoadsterAssets.Bodies.Orbit (tools\kit_from_meshes.lua: a double-sided shell, `lift = -1.609`: the
	-- underbody 0.90 over the road); the Roadster's wheels at radius 1.7, each in the middle of its arch; how each number was measured:
	-- [UPDATE TREES\future-cars\rows\Orbit.lua. The thrusters are an estimate (no exhaust is modelled).
	Orbit = {
		module = "KitCar",
		template = "Orbit",
		size = Vector3.new(5.88, 5.88, 16.0),
		wheels = {
			{ corner = "FL", at = Vector3.new(-1.9452, 1.7, -5.269), radius = 1.7, steer = true },
			{ corner = "FR", at = Vector3.new(1.9452, 1.7, -5.269), radius = 1.7, steer = true },
			{ corner = "RL", at = Vector3.new(-1.9452, 1.7, 5.681), radius = 1.7, steer = false },
			{ corner = "RR", at = Vector3.new(1.9452, 1.7, 5.681), radius = 1.7, steer = false },
		},
		arch = 1.85,
		jets = { Vector3.new(-2.33, 0.68, -2.24), Vector3.new(2.33, 0.68, -2.24), Vector3.new(-2.52, 0.68, 2.24), Vector3.new(2.52, 0.68, 2.24) },
		thrusters = { Vector3.new(-0.55, 3.39, 7.75), Vector3.new(0.55, 3.39, 7.75) },
		eye = Vector3.new(-1.0, 5.34, -0.02),
		eyePassenger = Vector3.new(1.0, 5.34, -0.02),
		hit = { 2.71, 7.3 },
		glow = { halfX = 2.94, front = -7.97, back = 8.03, corner = 2, sillX = 2.44, sillY = 0.85, endY = 0.98, noseW = 4.55, tailW = 2.2, tailZ = 7.88,
			sideZ0 = -2.52, sideZ1 = 2.52, trailX = 1.95, trailZ = 6.33 },
		accent = { 60, 220, 255 },
	},
	-- Nightfall (2026-11-21, working name; the user: "then make car images referencing the following images provided": the first car after
	-- [ new models\refs\, modelled in Blender, tools\model_cars.py): a hover coupe on four pods, no wheels. Template
	-- RoadsterAssets.Bodies.Nightfall (tools\kit_from_meshes.lua); how each number was measured: [UPDATE TREES\future-cars\rows\Nightfall.lua.
	Nightfall = {
		module = "KitCar",
		template = "Nightfall",
		hover = true,
		size = Vector3.new(7.05, 4.35, 16.11),
		jets = { Vector3.new(-2.55, 0.6, -4.9), Vector3.new(2.55, 0.6, -4.9), Vector3.new(-2.55, 0.6, 4.85), Vector3.new(2.55, 0.6, 4.85) },
		thrusters = { Vector3.new(-1.05, 1.95, 8.065), Vector3.new(1.05, 1.95, 8.065) },
		eye = Vector3.new(-1.05, 3.414, 1.791),
		eyePassenger = Vector3.new(1.05, 3.414, 1.791),
		hit = { 3.25, 7.35 },
		glow = { halfX = 3.52, front = -8.04, back = 8.07, corner = 0.8, sillX = 2.98, sillY = 0.85, endY = 0.89, noseW = 5.63, tailW = 5.49, tailZ = 7.92,
			sideZ0 = -3.83, sideZ1 = 3.78, trailX = 2.55, trailZ = 5.77 },
		accent = { 40, 230, 255 },
	},
	-- Solara (2026-11-21, working name; the second car after [ new models\refs\, tools\model_cars.py): a teardrop on the Roadster's wheels.
	-- Template RoadsterAssets.Bodies.Solara (tools\kit_from_meshes.lua); how each number was measured: [UPDATE TREES\future-cars\rows\Solara.lua.
	Solara = {
		module = "KitCar",
		template = "Solara",
		size = Vector3.new(6.85, 3.79, 16.67),
		wheels = {
			{ corner = "FL", at = Vector3.new(-2.83, 1.35, -4.9), radius = 1.35, steer = true },
			{ corner = "FR", at = Vector3.new(2.83, 1.35, -4.9), radius = 1.35, steer = true },
			{ corner = "RL", at = Vector3.new(-2.83, 1.35, 5.1), radius = 1.35, steer = false },
			{ corner = "RR", at = Vector3.new(2.83, 1.35, 5.1), radius = 1.35, steer = false },
		},
		arch = 1.48,
		jets = { Vector3.new(-1.8, 0.44, -4.9), Vector3.new(1.8, 0.44, -4.9), Vector3.new(-1.8, 0.44, 5.1), Vector3.new(1.8, 0.44, 5.1) },
		thrusters = { Vector3.new(-0.85, 1.12, 8.291), Vector3.new(0.85, 1.12, 8.291) },
		eye = Vector3.new(-0.98, 2.623, 1.656),
		eyePassenger = Vector3.new(0.98, 2.623, 1.656),
		hit = { 3.16, 7.61 },
		glow = { halfX = 3.43, front = -8.37, back = 8.3, corner = 2.4, sillX = 2.86, sillY = 0.4, endY = 0.47, noseW = 3.61, tailW = 2.0, tailZ = 8.15,
			sideZ0 = -3.45, sideZ1 = 3.79, trailX = 2.83, trailZ = 5.65 },
		accent = { 255, 100, 10 },
	},
	-- Neon Rider (2026-11-21; Creator Store 182563380, the bike; user: "use 182563380 too as a bike ... make parts of it glow. this should be
	-- a robux item only", "Show the rider"). Template RoadsterAssets.Bodies.NeonRider (tools\bike_intake.lua, tools\kit_template.lua); how
	-- each number was measured: [UPDATE TREES\future-cars\rows\NeonRider.lua. Two wheels drawn on the four physics ones: both knuckles at
	-- x -0.01, so CarVisualController pairs them with the left physics wheels (FL / RL) and their WheelOffset (+3.19) puts them back on the
	-- centre line. The arch is an estimate as the Devlo's. Its wheels are drawn x0.85 across (tools\kit_template.lua `wheelScale`; user:
	-- "make the wheel not clip into the parts above it": the rings reached 0.30 into the fenders).
	NeonRider = {
		module = "KitCar",
		template = "NeonRider",
		size = Vector3.new(4.8, 3.97, 11.06),
		wheels = {
			{ corner = "FL", at = Vector3.new(-0.01, 1.529, -3.999), radius = 1.528, steer = true },
			{ corner = "RL", at = Vector3.new(-0.01, 1.532, 4.0), radius = 1.528, steer = false },
		},
		arch = 1.62,
		jets = { Vector3.new(-0.7, 0.9, -1.8), Vector3.new(0.7, 0.9, -1.8), Vector3.new(-0.7, 0.95, 1.8), Vector3.new(0.7, 0.95, 1.8) },
		thrusters = { Vector3.new(0, 3.4, 4.4) },
		sideJets = Vector3.new(0.95, 1.9, -1.8),
		eye = Vector3.new(0, 4.9, -2.9),
		hit = { 2.4, 5.53 },
		glow = { halfX = 0.96, front = -5.53, back = 5.53, corner = 0.96, sillX = 0.7, sillY = 0.9, endY = 1.0, noseW = 0.6, tailW = 0.6, tailZ = 4.78,
			sideZ0 = -2.2, sideZ1 = 2.2, trailX = 0.5, trailZ = 4.55 },
		accent = { 60, 220, 255 },
		rider = { hip = Vector3.new(0, 3.5, -0.6), lean = 70, grip = Vector3.new(1.3, 2.5, -2.2), foot = Vector3.new(1.35, 2.2, 0.2) },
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

-- The first-person eye in the visual's frame (the driver's, or the passenger's).
function BodyKits.eye(id: string?, passenger: boolean?): Vector3
	local row, R = BodyKits.get(id), BodyKits.Rows.Roadster
	return if passenger then row.eyePassenger or row.eye or R.eyePassenger else row.eye or R.eye
end

return BodyKits
