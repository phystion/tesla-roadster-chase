-- Solara (working name; 2026-11-21, the user: "then make car images referencing the following images provided": the teardrop after
-- [ new models\refs\, modelled in Blender by tools\model_cars.py, its body meshes uploaded on "Upload them" / "Upload the rest"; its own
-- Tyre / Rim NOT uploaded: it wears the Roadster's wheel, the user's rule for the kit cars): its rows (the rows in use are
-- stage/src/Shared/BodyKits.lua's and stage/src/Shared/Config.lua's). Template: ReplicatedStorage.RoadsterAssets.Bodies.Solara, made by
-- tools\kit_from_meshes.lua with
--   _G.KIT_MESHES = { name = "Solara", glass = 0.3, wheels = { radius = 1.35 }, mode = "apply" }
-- (7 meshes, 9,288 triangles; no wheels in the template: KitCar puts the Roadster's wheel at each corner below). Every number is in the
-- template's frame (nose -Z, the tyres' lowest point y = 0), measured on 2026-11-21 (Run G) from reduced\Solara\report.json and from the
-- uploaded meshes (upload\Solara\*.obj at their records' centres) cut every 0.02 along z (handover\scratch_G\measure.py):
--   wheels    the report's wheels (centres, radius 1.35); the Roadster's wheel scaled to 1.35 is 0.9346 wide at the front, 1.1423 at the rear
--             (the wells were cut for a 1.02 tyre). Gaps from the tyre's solid cylinder to every mesh (handover\scratch_G\wheel_gap.py, 0.02
--             sampling): front 0.1347 at rest, 0.1346 steered +-17.2 degrees; rear 0.0738 at rest (the well's inner wall low down)
--   arch      1.48: the axle rises 0.13 before a rear tyre touches its well (the fronts 0.135, also steered)
--   size      the whole box: x +-3.426, the top 3.788, z -8.370 .. 8.300
--   jets      the report's points.fly_jets: under the floor inboard of each well, pointing down
--   thrusters the report's points.boost_outlets (exit plane, radius 0.26)
--   eye       the report's points.eye / eye_passenger (-+0.98, 2.873, 1.656) LOWERED 0.25 to y 2.623: from the report's eye, with the canopy
--             (Glass) hidden, the painted spine down the canopy's middle (x +-0.2, y 3.08 .. 3.79) blocked 11.3 % / 11.8 % of the view above
--             the horizon on a tablet (83.6 degrees / +36); raising, moving out (-1.08 .. -1.28) or forward (to z 0.856) did not bring it
--             under 10 %; 0.25 lower: phone 8.6 / 6.0 %, PC 9.8 / 7.3 %, tablet 9.9 / 9.4 % (the front pods and the spine), the nearest hit
--             1.195 (the dash), the nearest surface any way 0.151 (handover\scratch_G\fp.py)
--   hit       the Roadster's shares (0.4605 / 0.45625 of its Width / Length) of this size
--   glow      outline: widest half 3.426, the plan's ends; corner 2.4 = the largest round that still holds the plan at the tail (the nose
--             holds 2.65); side strips between the wells (sill-level well openings z -6.22 .. -3.60 and 3.94 .. 6.32, + / - 0.15), 0.3 inside
--             the narrowest plan there (3.155), 0.05 under the underside there (0.450); nose strip 0.75 in from the tip (plan +-2.107),
--             tail strip 0.15 in (plan +-1.300), both at endY = 0.05 under the nose's underside (0.520); the trail behind the rear tyres'
--             contact (z 5.1 + 0.55)
--   accent    the report's accent colour (deep orange)
--   trim      none: the Trim and Interior meshes carry their own tones (vertex colours)
return {
	BodyKits = {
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
	},
	Config = { id = "Solara", name = "Solara", color = { 238, 240, 244 }, rarity = "Legendary", cost = 800000,
		stat = { topMul = 1.10, accelMul = 2.1, grip = 0.4, traction = 6 } },
}
