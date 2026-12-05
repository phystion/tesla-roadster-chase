-- NOTE (Run F1, 2026-11-21): in use now (BodyKits): the template has no wheels of its own (tools\kit_from_meshes.lua with
-- opaqueGlass: KitCar puts the Roadster's wheel at these corners, the same radius); eye = (0, 3.02, -5.47), over the bonnet 0.3 ahead of
-- the windscreen and 0.5 over its top (user: "the lambo the first person view the sides are clipping and the top covers all view": the
-- seat eye below was 0.19 under the roof, 99 % of the upper view blocked, the nearest surface 0.46); `pops = true` (ExhaustFxController).
-- NOTE (review, 2026-11-21): the rows in use are stage/src/Shared/BodyKits.lua's. There each wheel's height and radius are the
-- reduced tyre's own radius (its mesh's height / 2: the tyre meets y = 0) and the arch is that + 0.09; the copy below is as first measured.
-- The second kit car, Lambro Cyclone (Creator Store 2298103194; "dont use actual names, so use names like Lambro"): its two rows, for the
-- session to merge. Template: ReplicatedStorage.RoadsterAssets.Bodies.Cyclone, made by tools\kit_from_meshes.lua (`opaqueGlass = true`:
-- its windows are opaque black in the source and there is no cabin behind them) from its reduced meshes (11,966 triangles).
-- Every number is in the template's frame (nose -Z, the drawn tyres' lowest point y = 0), measured on 2026-11-21 on the reduced meshes
-- (upload\Cyclone\*.obj placed at their records' centres, surfaces sampled every 0.04; the source is up to 0.09 wider on the right, so
-- the sides are measured each):
--   wheels    reduced\Cyclone\report.json's wheels (centre, radius 1.0629; its own physics wheel is the Roadster's 1.3)
--   arch      the rest axle 1.08 + 0.09, the Devlo's estimate: the trim reaches 0.05-0.12 into the tyres' space over the axles, so the
--             real arch cannot be measured
--   jets      the Devlo's rule: 0.43 behind the front arch / ahead of the rear one (the arch openings along the sill, over each tyre's
--             band: z -5.70..-3.40 and 3.34..5.72), 0.42 inside the body's edge there (3.33 / 3.41 at the front, 3.60 / 3.65 at the rear),
--             0.22 under its floor there (0.29 front, 0.28 rear: a low floor, so the jets are 0.06-0.07 over the road)
--   thrusters the centres of the four round outlets (the burnt-titanium tips of the Trim mesh, r 0.2, two a side) at their exit planes
--             (the inner pair z 6.95, the outer z 6.78)
--   size      the whole box: x -3.844 .. 3.867 (the mirrors), the roof's top 3.88, z -8.451 .. 7.172
--   hit       the Roadster's shares (0.92 / 0.91 of its Width / Length) of this size
--   eye       over the seat (the intake's SeatHip -0.26, 0.92, 0.77; + 0.45 forward as the Roadster's) at the Roadster's eye height 3.45,
--             0.19 under the roof (3.64)
--   glow      the plan's outline without the mirrors: widest half 3.72 (the rear haunch), nose / tail ends, corner 2.5 (its nose fits a
--             round of about 3, its tail about 2); the strips 0.3 inside the narrower side: at the sill (edge 3.33 between the arches,
--             floor 0.28-0.29 there, 0.05 under it as the Devlo's), under the nose 0.75 in from its tip (plan 2.58 / 2.73 there), the tail
--             0.15 in (2.07 / 2.14); the strips' ends 0.15 inside the arches; the trail behind the rear tyres' contact (z 4.505 + 0.55)
--   accent    none: it has no Accent mesh; trim none: the Trim mesh carries its own tones (vertex colours)
return {
	BodyKits = {
		Cyclone = {
			module = "KitCar",
			template = "Cyclone",
			size = Vector3.new(7.71, 3.88, 15.62),
			wheels = {
				{ corner = "FL", at = Vector3.new(-2.8945, 1.08, -4.4933), radius = 1.0629, steer = true },
				{ corner = "FR", at = Vector3.new(2.973, 1.08, -4.51), radius = 1.0629, steer = true },
				{ corner = "RL", at = Vector3.new(-3.0631, 1.08, 4.4652), radius = 1.0629, steer = false },
				{ corner = "RR", at = Vector3.new(3.086, 1.08, 4.5454), radius = 1.0629, steer = false },
			},
			arch = 1.17,
			jets = { Vector3.new(-2.91, 0.07, -2.97), Vector3.new(2.99, 0.07, -2.97), Vector3.new(-3.18, 0.06, 2.91), Vector3.new(3.23, 0.06, 2.91) },
			thrusters = { Vector3.new(-2.58, 1.1, 6.78), Vector3.new(-2.15, 1.14, 6.95), Vector3.new(2.2, 1.15, 6.95), Vector3.new(2.61, 1.1, 6.78) },
			eye = Vector3.new(-0.26, 3.45, 0.32),
			hit = { 3.55, 7.13 },
			glow = { halfX = 3.72, front = -8.45, back = 7.17, corner = 2.5, sillX = 3.03, sillY = 0.23, noseW = 4.55, tailW = 3.55, tailZ = 7.02,
				sideZ0 = -3.25, sideZ1 = 3.19, trailX = 3.07, trailZ = 5.06 },
		},
	},
	Config = { id = "Cyclone", name = "Lambro Cyclone", color = { 4, 175, 236 }, rarity = "Legendary", cost = 250000, stat = { topMul = 1.05, accelMul = 1.3 } },
}
