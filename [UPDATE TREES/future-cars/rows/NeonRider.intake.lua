-- Neon Rider: how its template is made from Creator Store 182563380 (the bike; 0 scripts, 27 plain parts, no seat, no A-Chassis), in the
-- LOCAL COPY (edit mode). Two steps, each a tool run with its _G config set first; both can be re-run (each replaces what it made).
--   1. tools\bike_intake.lua   (_G.MODEL_INTAKE)  -> ServerStorage.CarIntake.NeonRider   (visible parts only, the car frame, 0 scripts)
--   2. tools\kit_template.lua  (_G.KIT_TEMPLATE)  -> ReplicatedStorage.RoadsterAssets.Bodies.NeonRider
-- The frame: the model's length runs along its pivot's X; +X is the front (the HandleBars at x +2.2 sit over the +X wheel, and the body
-- climbs from the -X wheel's fender to the bars). So the car's -Z (the nose) = the pivot's +X, the car's +X = the pivot's +Z, scale 1
-- (11.6 long with the glowing rings, 8.0 between the axles). The axles are the scan's (the -X wheel's parts are named "BackWheel" ...,
-- the +X wheel's "FrontWheel" ..., but one "BackWheel" disc sits on the front axle: the wheels are grouped by where they are, not by name).
return {
	intake = {
		id = 182563380,
		name = "NeonRider",
		frame = CFrame.new(0, -2.134, 0) * CFrame.Angles(0, -math.pi / 2, 0),
		wheels = { FL = Vector3.new(3.9992, -0.336, -0.0003), RL = Vector3.new(-3.9998, -0.3328, 0.0003) },
		glow = "00ffff", -- the see-through cyan rings and the cyan centre block
		mode = "apply",
	},
	template = {
		name = "NeonRider",
		wheelPart = "Hub",
		-- the black body takes the player's paint; the bars and the tyres stay black; the glow parts take the row's accent
		roles = { Part = "Paint", Wedge = "Paint", Glow = "Accent" },
		-- (Run F1, 2026-11-21; user: "make the wheel not clip into the parts above it") the wheels x0.85 across on the same road point: the
		-- rings (r 1.798 drawn) reached 0.30 into both fenders, the handlebar 0.21 and the frame's top wedges 0.23 / 0.18 into the tyres
		wheelScale = 0.85,
		mode = "apply",
	},
}
