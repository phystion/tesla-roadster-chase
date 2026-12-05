--!strict
-- Race/Tracks/SkyForge (sky agent): FORGE, a circuit 560 studs over the Industrial yard and the north ring: two
-- long wall rides (the city's highway profile) on the outside of the straights, the second with no road floor in
-- its middle (ride the wall across), and a narrow kink chicane between them.
return {
	id = "SkyForge",
	name = "FORGE",
	kind = "Sky",
	order = 7,
	laps = 1, -- every race is 1 lap (user, 2026-11-06: "Make races 1 lap")
	allowFly = true,
	road = {
		closed = true, -- a circuit (it was one by its laps before): the start / finish line is where the grid starts
		start = CFrame.lookAt(Vector3.new(-740, 560, -860), Vector3.new(2000, 560, -860)),
		width = 36,
		-- catch pads, baked by tools/sky_bake.lua from this road (TrackKit/Catch.compute): { x0, z0, x1, z1, top }
		pads = {
			{ -1200, -1080, -960, -920, 500 },
			{ -1160, -1160, 320, -1080, 500 },
			{ -1160, -920, 280, -800, 500 },
			{ -1120, -1280, -760, -1160, 500 },
			{ -1080, -800, 280, -760, 500 },
			{ -1040, -760, -720, -720, 500 },
			{ -960, -1080, -760, -1000, 500 },
			{ -960, -960, -920, -920, 500 },
			{ -960, -720, -840, -680, 500 },
			{ -800, -960, 360, -920, 500 },
			{ -760, -1240, 280, -1160, 500 },
			{ -760, -1080, -40, -1040, 500 },
			{ -720, -1280, -440, -1240, 500 },
			{ -720, -1040, -440, -960, 500 },
			{ -680, -760, 280, -720, 500 },
			{ -440, -1000, 360, -960, 500 },
			{ -400, -1040, -120, -1000, 500 },
			{ -320, -1280, 240, -1240, 500 },
			{ -280, -1320, -160, -1280, 500 },
			{ 0, -1320, 80, -1280, 500 },
			{ 80, -1080, 360, -1040, 500 },
			{ 120, -1040, 360, -1000, 500 },
			{ 280, -1200, 320, -1160, 500 },
			{ 280, -920, 320, -840, 500 },
			{ 320, -920, 360, -880, 500 },
		},
		chain = {
			{ "S", 260 },
			{ "Wall", 440, side = 1 },
			{ "S", 90 },
			{ "T", -180, 140, bank = 14, rail = "out" },
			{ "S", 90, w = 30 },
			{ "T", 35, 80, rail = "both" },
			{ "T", -70, 80, rail = "both" },
			{ "T", 35, 80, rail = "both" },
			{ "S", 70, w = 36 },
			{ "Wall", 440, side = 1, gap = { 0.42, 0.62 } },
			{ "S", 60 },
			{ "S", 90 },
			{ "T", -180, 140, bank = 14, rail = "out" },
			{ "Close", radius = 140 },
		},
	},
}
