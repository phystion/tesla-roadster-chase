-- Nightfall (working name; 2026-11-21, the user: "then make car images referencing the following images provided": the hover coupe after
-- [ new models\refs\, modelled in Blender by tools\model_cars.py, its meshes uploaded on "Upload them" / "Upload the rest"): its rows (the
-- rows in use are stage/src/Shared/BodyKits.lua's and stage/src/Shared/Config.lua's). Template: ReplicatedStorage.RoadsterAssets.Bodies.Nightfall,
-- made by tools\kit_from_meshes.lua with
--   _G.KIT_MESHES = { name = "Nightfall", glass = 0.2, mode = "apply" }
-- (no wheels: its report's `hover`; 7 meshes, 10,536 triangles). Every number is in the template's frame (nose -Z, the road y = 0: the
-- pods' undersides float 0.6 over it), measured on 2026-11-21 (Run G) from reduced\Nightfall\report.json and from the uploaded meshes
-- (upload\Nightfall\*.obj at their records' centres) cut every 0.02 along z (handover\scratch_G\measure.py):
--   hover     no wheels: four hover pods (radius 0.92, undersides y 0.6) at (+-2.55, z -4.9 / 4.85)
--   size      the whole box: x +-3.523, the canopy's apex 4.354, z -8.040 .. 8.065 (the BOOST bezels' lips)
--   jets      the report's points.fly_jets: the pods' nozzle centres at their undersides, FL FR RL RR, pointing down
--   thrusters the report's points.boost_outlets (exit plane = the bezels' lips, radius 0.27)
--   eye       the report's points.eye / eye_passenger (1.75 from the hip (+-1.05, 1.75, 1.25) along the 18-degree seat back); kept: from both,
--             with the canopy (Glass) hidden, at phone 57.6 / PC 67.7 / tablet 83.6 degrees and +36, pitch -5: above the horizon 0.0 %
--             blocked (0.1 % = 1 ray at phone +36), the nearest hit 1.465 (the dash), the nearest surface any way 0.283 (the seat back)
--             (handover\scratch_G\fp.py)
--   hit       the Roadster's shares (0.4605 / 0.45625 of its Width / Length) of this size
--   glow      outline: widest half 3.523, the plan's ends; corner 0.8 = the largest round that still holds the plan at the tail (the nose
--             holds 1.3); side strips between the pods (z -4.9 + 0.92 + 0.15 .. 4.85 - 0.92 - 0.15), 0.3 inside the narrowest plan there
--             (3.280), 0.05 under the underside there (0.900); nose strip 0.75 in from the tip (plan +-3.116 there, 0.3 inside each side),
--             tail strip 0.15 in from the bezels' lips (plan +-3.045), both at endY = 0.05 under the nose's underside (0.943; the tail's
--             underside there is 0.97 .. 1.35); the trail from each rear pod's back edge (x 2.55, z 4.85 + 0.92)
--   accent    the report's accent colour (cyan)
--   trim      none: the Trim and Interior meshes carry their own tones (vertex colours)
return {
	BodyKits = {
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
	},
	Config = { id = "Nightfall", name = "Nightfall", color = { 28, 30, 36 }, rarity = "Legendary", cost = 800000,
		stat = { topMul = 1.14, accelMul = 2.0, grip = 0.4, traction = 5.5 } },
}
