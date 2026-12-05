--!strict
-- Race/Tracks/SkyHalo (sky agent): HALO, a fast oval 460 studs over the Stunt Park: two long straights, steep
-- banked hairpins with barriers outside, boost pads, and a float zone over the back straight's gap with hoops
-- to float through.
return {
	id = "SkyHalo",
	name = "HALO",
	kind = "Sky",
	order = 3,
	laps = 1, -- every race is 1 lap (user, 2026-11-06: "Make races 1 lap")
	allowFly = true,
	road = {
		closed = true, -- a circuit (it was one by its laps before): the start / finish line is where the grid starts
		start = CFrame.lookAt(Vector3.new(1300, 460, 840), Vector3.new(1300, 460, 0)),
		width = 44,
		-- catch pads, baked by tools/sky_bake.lua from this road (TrackKit/Catch.compute): { x0, z0, x1, z1, top }
		pads = {
			{ 680, 280, 960, 320, 400 },
			{ 680, 320, 920, 560, 380 },
			{ 720, 200, 1040, 280, 400 },
			{ 720, 560, 960, 1360, 380 },
			{ 760, 160, 1400, 200, 400 },
			{ 800, 120, 1360, 160, 400 },
			{ 800, 1360, 1320, 1400, 380 },
			{ 840, 80, 1280, 120, 400 },
			{ 840, 1400, 1280, 1440, 380 },
			{ 920, 40, 1240, 80, 400 },
			{ 920, 520, 960, 560, 380 },
			{ 920, 1440, 1200, 1480, 380 },
			{ 960, 1200, 1000, 1360, 380 },
			{ 1000, 1240, 1360, 1360, 380 },
			{ 1040, 200, 1440, 240, 400 },
			{ 1080, 240, 1440, 280, 400 },
			{ 1160, 280, 1440, 520, 400 },
			{ 1160, 520, 1200, 920, 380 },
			{ 1160, 1200, 1440, 1240, 380 },
			{ 1200, 520, 1440, 600, 400 },
			{ 1200, 600, 1400, 1040, 380 },
			{ 1200, 1120, 1440, 1200, 380 },
			{ 1240, 1040, 1480, 1120, 380 },
			{ 1360, 1240, 1400, 1320, 380 },
			{ 1400, 600, 1440, 640, 400 },
			{ 1400, 640, 1440, 1040, 380 },
			{ 1400, 1240, 1440, 1280, 380 },
			{ 1440, 1120, 1480, 1160, 380 },
		},
		chain = {
			{ "S", 420, boosts = { { u = 0.3, x = -8 }, { u = 0.3, x = 8 } } },
			{ "T", -180, 230, bank = 20, rail = "out" },
			{ "S", 160 },
			{ "Gap", 90, drop = 4, kick = { 30, 2 }, land = false,
				floats = { { u0 = 0, u1 = 1, h = 64, lift = 30 } },
				hoops = { { u = 0.22, y = 12, r = 15 }, { u = 0.5, y = 18, r = 15 }, { u = 0.78, y = 12, r = 15 } } },
			{ "S", 420, rise = -4, boosts = { { u = 0.55 } } },
			{ "T", -180, 230, bank = 20, rail = "out" },
			{ "Close", radius = 230 },
		},
	},
}
