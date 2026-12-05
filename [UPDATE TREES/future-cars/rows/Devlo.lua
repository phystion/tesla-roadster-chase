-- NOTE (Run F1, 2026-11-21): in use now (BodyKits): the template has no wheels of its own (tools\kit_from_meshes.lua: KitCar puts the
-- Roadster's wheel at these corners, the same radius); eye = (0, 3.15, -5.17), over the bonnet 0.3 ahead of the windscreen and 0.5 over
-- its top: from the seat eye below, 50-73 % of the view above the horizon was the car's roof / pillars (Run F1's first-person test).
-- NOTE (review, 2026-11-21): the rows in use are stage/src/Shared/BodyKits.lua's. There each wheel's height and radius are the
-- reduced tyre's own radius (its mesh's height / 2: the tyre meets y = 0) and the arch is that + 0.09; the copy below is as first measured.
-- The first kit car, Devlo X (Creator Store 15681295144, "is a cool model just change the colors around and make sure no harmful scripts";
-- "dont use actual names"): its two rows, for the session to merge. Template: ReplicatedStorage.RoadsterAssets.Bodies.Devlo, made by
-- tools\kit_from_meshes.lua from its reduced meshes (11,985 triangles; it was tools\kit_template.lua's 48,962 of the Toolbox parts).
-- Every number is in the template's frame (nose -Z, the drawn tyres' lowest point y = 0), measured in the local copy on 2026-11-21 and
-- again on the reduced meshes (upload\Devlo\*.obj + their records' centres); a number is re-measured only where the meshes differ from
-- it by more than 0.05:
--   wheels    reduced\Devlo\report.json's wheels (centre, radius 1.2797: the drawn tyre, not the kit's 1.116 physics wheel)
--   arch      the rest axle + 0.09, the Roadster's own room above its rest (RA - 0.03 - RW): the body's meshes reach into the tyres'
--             space over the axles (the trim 0.28 inside the front tyres' radius, 0.01 at the rear), so the real arch cannot be measured
--   jets      the Roadster's: 0.43 behind the front arch / ahead of the rear one (arches z -6.2..-3.9 and 3.8..6.4 along the sill),
--             0.42 inside the body's edge, 0.22 under its floor (the reduced meshes: within 0.04 of these)
--   thrusters the centres of the two round outlets' rims (r 0.4), at their exit plane (the reduced meshes: (+-0.88, 2.09), exit z 7.095)
--   size      the plan (x +-3.55 at most, z -8.5 .. 7.5) and the roof spine's top 4.05 (the reduced meshes: x -3.588 .. 3.576, top 4.02)
--   hit       the Roadster's box (3.5, 7.3) is 0.92 / 0.91 of its Width / Length (7.6, 16): the same share of this size
--   eye       over the seat (SeatHip -0.02, 0.93, -1.89; + 0.45 forward as the Roadster's eye sits ahead of its seat) at the Roadster's
--             eye height 3.45 (the physics seat is the Roadster's for every body), 0.41 under the roof (3.86)
--   glow      the plan's outline: widest half 3.55, nose / tail ends, corner 2 (a pointed nose, a square tail); the strips 0.3 inside
--             it (the Roadster's 3.12 under its 3.42) at the sill (floor 0.48-0.56 between the arches), under the nose 0.75 in from its
--             tip (plan +-2.03 there) and the tail 0.15 in (+-3.37); the trail behind the rear tyres' contact (z 5.058 + 0.55)
--   trim      none: the Trim mesh carries its own tones (vertex colours)
return {
	BodyKits = {
		Devlo = {
			module = "KitCar",
			template = "Devlo",
			size = Vector3.new(7.2, 4.05, 16.0),
			wheels = {
				{ corner = "FL", at = Vector3.new(-2.7867, 1.2445, -5.1743), radius = 1.2797, steer = true },
				{ corner = "FR", at = Vector3.new(2.7986, 1.2445, -5.1743), radius = 1.2797, steer = true },
				{ corner = "RL", at = Vector3.new(-2.9196, 1.2445, 5.0582), radius = 1.2797, steer = false },
				{ corner = "RR", at = Vector3.new(2.9094, 1.2445, 5.0582), radius = 1.2797, steer = false },
			},
			arch = 1.33,
			jets = { Vector3.new(-2.73, 0.26, -3.47), Vector3.new(2.73, 0.26, -3.47), Vector3.new(-3.07, 0.33, 3.37), Vector3.new(3.07, 0.33, 3.37) },
			thrusters = { Vector3.new(-0.88, 2.09, 7.1), Vector3.new(0.88, 2.09, 7.1) },
			eye = Vector3.new(-0.02, 3.45, -1.44),
			hit = { 3.32, 7.3 },
			glow = { halfX = 3.55, front = -8.5, back = 7.5, corner = 2, sillX = 2.7, sillY = 0.43, noseW = 3.4, tailW = 6.1, tailZ = 7.35,
				sideZ0 = -3.75, sideZ1 = 3.65, trailX = 2.92, trailZ = 5.61 },
			accent = { 60, 220, 255 },
		},
	},
	Config = { id = "Devlo", name = "Devlo X", color = { 60, 220, 255 }, rarity = "Legendary", cost = 250000, stat = { topMul = 1.05, accelMul = 1.3 } },
}
