-- Neon Rider, the bike (Creator Store 182563380; user 2026-11-21: "use 182563380 too as a bike you may need to make a new wheel spin
-- animation, etc for this bike and make parts of it glow. this should be a robux item only. 1250 and better than aurora", "Show the rider",
-- the name theirs). Its rows as merged into stage\src (BodyKits.Rows.NeonRider, Config.Cosmetics.Body, ProgressConfig.Passes.NeonRider).
-- Template: ReplicatedStorage.RoadsterAssets.Bodies.NeonRider (rows\NeonRider.intake.lua). Every number is in the template's frame (nose
-- -Z, the glowing rings' lowest point y = 0, centred), measured in the local copy on 2026-11-21 from the template (part boxes = what each
-- part draws: tools\bike_intake.lua sizes them by their meshes) and by rays down / along it at x = 0:
-- (Run F1, 2026-11-21, after the user's "make the wheel not clip into the parts above it, also dont make the parts have that classic part
-- texture": the wheels are drawn x0.85 across (rows\NeonRider.intake.lua `wheelScale`), every part SmoothPlastic / Neon with smooth faces;
-- the numbers below that changed: size, wheels, arch, hit, glow front / back / tailZ. The rider, eye and jets are unchanged: no body part moved.)
--   size      the template's bounds: 4.80 wide (the handlebar, x +-2.40), 3.97 tall (the tail plate's top), 11.06 long (the rings z -5.53 .. 5.53)
--   wheels    the hubs' centres (x -0.000 moved to -0.01: see BodyKits), radius 1.528 = the cyan ring (torus mesh 3270017, outer radius 0.58
--             x 3.1 x 0.85), the part that meets the road (the black tyre is 1.479); the front one steers (only the wheel turns: the fork and
--             bars are body parts)
--   arch      the rest axle + 0.09 (the Devlo's estimate). Gaps from each wheel's drawn solid (the ring, the tyre's tube: centre 1.275,
--             0.204 x 0.96) to the parts above it, at rest / front steered 17 / risen to the arch: front fender 0.241 / 0.241 / 0.150,
--             rear fender 0.222 / - / 0.131, handlebar 0.076 / 0.051 / 0.046, the frame's top wedges 0.137+ / 0.137 / 0.073 (before: the
--             fenders -0.24, the handlebar -0.21, the wedges -0.23 / -0.18). The frame's plates and blocks at the axles' height still
--             reach into the inner rings (-0.05 .. -0.14): they meet the hub there, as in the source
--   jets      0.18 inside the side plates (x +-0.88), 0.1 under the belly (its bottom 0.97 .. 1.10 at z -1.8 / 1.8), 1.8 ahead of / behind the middle
--   thrusters the rear fender's tip (top 3.34 at z 4.4; the body ends at z 4.19 at y 3.4)
--   sideJets  0.07 outside the right side plate (x 0.88 from y 1.5 to 2.5), level with the front jets
--   hit       the drawn half width (the bar's ends, 2.40) and half length (5.53): 0.69 / 0.76 of the Roadster's 3.5 / 7.3
--   glow      the plan: half width 0.96 (the tyres, 1.92 wide), ends at the rings' tips, round ends (corner = the half width); the side strips
--             under the belly's edges (x +-0.7, y 0.9, z -2.2 .. 2.2, where the belly is); the nose / tail strips (kitOf always makes them) sit
--             inside the tyres at y 1.0, 0.75 in from each end; the trails +-0.5 (inside the one rear tyre) behind its contact (z 4.0 + 0.55)
--   rider     hip = over the seat's low point (top 2.93 .. 3.04 at z -0.2 .. -0.6, the tail plate rising behind it at z 0), the default R15's
--             thigh half 0.49 above it; the grips on the bar's axis (y 2.50, z -2.20) at x +-1.3, 0.5 outside the body; the ankles beside the
--             side plates (no pegs are modelled), 0.26 over a sole at y 1.94; lean 70: the bars sit 1.0 under the hips, so a default R15's
--             shoulders reach them with the elbows a little bent only that far forward (0.89 of the arm at 70, 1.04 at 60)
--   eye       the posed default R15's head centre (0, 4.79, -2.57) + 0.1 up, 0.33 ahead
-- Config: the user's 1,250 Robux and "better than aurora" as asked ("the police chases should be easier than the aurora. acceleration
-- should be a little slower than v2"): topMul 1.10 (above the Aurora Roadster at equal upgrades), accelMul 2.2 (the V2 2.5), grip / traction
-- near the V2's, ease 0.04 (ChaseService:bodyEase); placeholders the user tunes.
return {
	BodyKits = {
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
	},
	Config = { id = "NeonRider", name = "Neon Rider", color = { 60, 220, 255 }, rarity = "Exclusive", pass = "NeonRider", ownedOnly = true,
		stat = { topMul = 1.10, accelMul = 2.2, grip = 0.45, traction = 6, ease = 0.04 } },
	Pass = { NeonRider = { id = 0, robux = 1250, name = "Neon Rider", hidden = true } },
}
