-- NOTE (Run F1, 2026-11-21): in use now (BodyKits): the template has no wheels of its own (tools\kit_from_meshes.lua: KitCar puts the
-- Roadster's wheel at these corners, the same radius); eye = (0, 3.42, -5.42), over the bonnet 0.3 ahead of the windscreen and 0.5 over
-- its top: from the seat eye below, 36-50 % of the view above the horizon was the canopy frame (Run F1's first-person test).
-- The third kit car, Lambro Solo (Creator Store 4701421488, the white wedge; "use names like Lambro"): its two rows, for the session to
-- merge (the rows in use are stage/src/Shared/BodyKits.lua's). Template: ReplicatedStorage.RoadsterAssets.Bodies.Solo, made by
-- tools\kit_from_meshes.lua (see-through glass) from its reduced meshes (11,995 triangles).
-- Every number is in the template's frame (nose -Z, the drawn tyres' lowest point y = 0), measured on 2026-11-21 on the reduced meshes
-- (upload\Solo\*.obj placed at their records' centres, surfaces sampled every 0.04; the source is 0.05 wider on the left, so the sides
-- are measured each):
--   wheels    x and z from reduced\Solo\report.json's wheels; height and radius the reduced tyre's own radius (its mesh's height / 2)
--   arch      that + 0.09, the Devlo's estimate: the trim reaches into the tyres' space, so the real arch cannot be measured
--   jets      the Devlo's rule: 0.43 behind the front arch / ahead of the rear one (the openings over each tyre's band along the sill:
--             z -5.58..-3.29 and 3.22..5.66), 0.42 inside the body's edge there (3.32 / 3.27 front, 3.29 / 3.24 rear), 0.22 under the
--             floor (0.61)
--   thrusters the centres of the two square outlets in the orange exhaust frame (x -0.95..-0.35 and 0.35..0.95, y 1.62..1.98, recessed
--             to z 7.0) at the frame's lip (z 7.2-7.4)
--   size      the whole box: x -3.389 .. 3.331, the canopy's top 4.25, z -8.464 .. 7.531
--   hit       the Roadster's shares (0.92 / 0.91 of its Width / Length) of this size
--   eye       over its one central seat (the intake's SeatHip -0.06, 1.10, -1.32, on the Interior's cushion at 1.35-1.4; + 0.45
--             forward as the Roadster's) at the Roadster's eye height 3.45, 0.65 under the canopy frame (4.10)
--   glow      the plan's outline: widest half 3.38, nose / tail ends, corner 3 (nose and tail both fit a round of about 3); the strips
--             0.3 inside the narrower side: at the sill (edge 3.17 at its narrowest between the arches, floor 0.60 there, 0.05 under it),
--             under the nose 0.75 in from its tip (plan 2.51 / 2.56), the tail 0.15 in (1.42 / 1.46); their ends 0.15 inside the
--             arches; the trail behind the rear tyres' contact (z 4.479 + 0.55)
--   accent    the Devlo's cyan (its orange Accent mesh: nose bar, lamp surrounds, side panels, exhaust frames, wing fins)
return {
	BodyKits = {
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
	},
	Config = { id = "Solo", name = "Lambro Solo", color = { 205, 205, 205 }, rarity = "Legendary", cost = 250000, stat = { topMul = 1.05, accelMul = 1.3 } },
}
