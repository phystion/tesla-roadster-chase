-- The fourth kit car, Orbit (the monster-truck shell; user: "Monster truck"; then 2026-11-21 after playing: "make the \"monster truck\" lower
-- to the ground why are the wheels so big"): its rows (the rows in use are stage/src/Shared/BodyKits.lua's). Template:
-- ReplicatedStorage.RoadsterAssets.Bodies.Orbit, made by tools\kit_from_meshes.lua with
--   _G.KIT_MESHES = { name = "Orbit", doubleSided = true, wheels = { radius = 1.7 }, lift = -1.609, mode = "apply" }
-- (the shell is one sheet: its report's notes; no wheels in the template: KitCar puts the Roadster's wheel at each corner below).
-- 9,232 shell triangles. Every number is in the template's frame (nose -Z, the tyres' lowest point y = 0), measured on 2026-11-21 (Run F1)
-- on the reduced meshes (upload\Orbit\*.obj placed at their records' centres + the lift, surfaces sampled every 0.03) against each wheel's
-- cylinder (radius 1.7, the Roadster's widths x 1.7 / 1.3: front 1.177, rear 1.438):
--   wheels    radius 1.7 (asked: about 1.7, at most 1.75 in arches of radius ~2.5; at 1.75 the body could only drop 1.518, the front well
--             tops 0.15 over the tyre); x from reduced\Orbit\report.json's orbit.wheels, z the middle of each arch (its arch_y_span:
--             -7.419 .. -3.119 and 3.381 .. 7.981)
--   lift      -1.609: the most the body may drop with the underbody (the Trim floor, lowest 2.509) still 0.90 over the road; every mesh
--             clears each wheel by >= 0.15 there: front 0.160 (the Trim well's top), rear 0.426 (the Trim well wall); the fronts steered
--             17 degrees 0.085. Was: wheels 2.509, the underbody 2.509 over the road
--   arch      1.85: a front axle touches its well's top at a rise of 0.159 (the rears 0.655)
--   jets, thrusters, eye, glow (sillY, endY)   the old numbers 1.609 lower; trailZ: behind the rear axle where the tyre's underside has
--             risen 0.13 (5.681 + 0.652)
--   size      the whole box: x +-2.94, the canopy's top 5.88, z -7.968 .. 8.032
--   hit       the Roadster's shares (0.92 / 0.91 of its Width / Length) of this size
--   eye       over its two modelled seats (cushions x -1.7..-0.3 and 0.3..1.7, top 2.80 after the drop) + 0.45 forward as the Roadster's,
--             2.54 over them; in first person the canopy (its Glass) is hidden (KitCar.setInteriorView): from both eyes no ray above the
--             horizon meets the car, the nearest hit 2.0+ (Run F1's first-person test)
--   accent    the Devlo's cyan (its green Neon outline strips)
return {
	BodyKits = {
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
	},
	Config = { id = "Orbit", name = "Orbit", color = { 60, 220, 255 }, rarity = "Legendary", cost = 250000, stat = { topMul = 1.05, accelMul = 1.3 } },
}
