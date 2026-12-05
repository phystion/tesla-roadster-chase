-- The fifth kit car, Hover Pod (the user's Meshy jet ski, "i have 1 meshy one that I want you to setup": a closed pod that hovers on the
-- roads, no wheels): its two rows, for the session to merge. Template: ReplicatedStorage.RoadsterAssets.Bodies.Pod, made by
-- tools\kit_from_meshes.lua with `hover = true, lift = 0.6` from ONE textured mesh (upload\Pod\Body.obj = meshy\jetski\jetski_6k.fbx,
-- 6,000 triangles, records Pod/Body + Pod/Texture). It is not paintable (no KitRole: the texture is its look), so no accent / trim.
-- Every number is in the template's frame (nose -Z, the road y = 0), measured on 2026-11-21 on upload\Pod\Body.obj placed at its
-- centre (the hull's lowest point y = 0) by vertical rays through the triangles (plan widths every 0.005 across), then + the lift:
--   lift      0.6: the hull's lowest point (the keel, z -1.0) floats 0.6 over the road
--   size      the whole box: x +-2.248, z +-5.752; H = the top's height over the road (as every row's: their boxes start at y = 0),
--             the canopy's top 3.783 + 0.6
--   jets      under the hull at the Roadster's jets' share of the length (its arches: 0.6 of the half length, z +-3.45), the Devlo's
--             rule: 0.42 inside the plan's edge there (front 1.350 / 1.360: the nose is pointed; rear 1.930 / 1.935), 0.22 under the
--             underside there (front 0.958 / 0.961, rear 0.889 / 0.887)
--   thrusters the recessed outlet: the back-facing wall where the deck ends between the two tail fins (69 faces, x -0.20..0.27,
--             y 0.70..3.11, z 2.97..3.39; behind it the slot between the fins is open from the top to the bottom), at its area centroid
--             (0, 1.871, 3.101)
--   eye       no seat is modelled (the canopy is part of one closed textured shell, about +-0.75 wide): at the canopy's highest point
--             (z 0), the driver left and the passenger right at x -+0.4, 0.51 under the canopy's top there (3.770; Orbit's 0.51)
--   hit       the Roadster's shares (0.92 / 0.91 of its Width / Length) of this size
--   glow      outline: widest half 2.248, the plan's ends, corner 2.2 (the tail's ends fit a round of 2.25: 1.68 half wide 0.75 in, the
--             hull 1.62; the pointed nose cannot be fitted, the glow there is wider than the hull); side strips where the underside
--             at the strip's x stays within 0.25 of its lowest (z -1.0 .. 3.0), 0.3 inside the narrowest plan there (2.025), 0.05 under
--             that underside's lowest (0.635); nose strip 0.75 in from the tip (plan +-0.425 there, 0.3 inside each side), tail strip
--             0.15 in (plan 1.510 / 1.525, across the open slot between the fins); both at endY = 0.05 under the nose's underside there
--             (1.229: the fins' undersides at the tail are 1.70, so the tail strip hangs 0.47 under them); the trail from the middle of
--             each fin's end (fin x 1.15..1.52 at z 5.6)
return {
	BodyKits = {
		Pod = {
			module = "KitCar",
			template = "Pod",
			hover = true,
			size = Vector3.new(4.5, 4.38, 11.5),
			jets = { Vector3.new(-0.93, 1.34, -3.45), Vector3.new(0.94, 1.34, -3.45), Vector3.new(-1.51, 1.27, 3.45), Vector3.new(1.52, 1.27, 3.45) },
			thrusters = { Vector3.new(0, 2.47, 3.1) },
			eye = Vector3.new(-0.4, 3.86, 0),
			eyePassenger = Vector3.new(0.4, 3.86, 0),
			hit = { 2.07, 5.25 },
			glow = { halfX = 2.25, front = -5.75, back = 5.75, corner = 2.2, sillX = 1.73, sillY = 1.19, endY = 1.78, noseW = 0.25, tailW = 2.44,
				tailZ = 5.6, sideZ0 = -1.0, sideZ1 = 3.0, trailX = 1.34, trailZ = 5.6 },
		},
	},
	Config = { id = "Pod", name = "Hover Pod", color = { 84, 122, 144 }, rarity = "Legendary", cost = 250000, stat = { topMul = 1.05, accelMul = 1.3 } },
}
