-- build/map/stuntzones.lua: keep-out boxes of the city stunt features (citystunts.lua), as
-- plain data { x0, x1, z0, z1, name } in world studs (axis aligned, ground plan only).
-- Read by the builders that scatter props so a rebuild never plants a tree, palm, umbrella
-- or highway lamp inside a wall ride, loop or jump:
--   forest.lua  adds them to its AVOID list (trees, bushes, grass, power poles)
--   coast.lua   skips palms and umbrellas inside them
--   roads.lua   skips highway lamps inside them (the Coast tunnel's west-side lamps)
-- citystunts.lua also clears whatever already stands inside them when it runs.
-- Keep in step with citystunts.lua when a feature moves.

return {
	{ 1486, 1522, -736, -204, name = "RingEastWall" },
	{ -112, 646, 984, 1020, name = "RingSouthStrip" },
	{ 394, 1130, -1120, -1084, name = "RingNorthStrip" },
	{ -1222, -1186, -732, -204, name = "RingWestWall" },
	{ 1734, 2796, -246, -140, name = "CoastNorthStrip" },
	{ 3330, 3366, 1254, 1806, name = "CoastEastWall" },
	{ 3244, 3356, 592, 1108, name = "CoastTunnel" },
	{ -2165, -1980, 188, 1832, name = "ViaductRun" },
	{ -378, -322, -482, -296, name = "WarehouseRamp" },
	{ 388, 626, 154, 396, name = "PlazaLoop" },
	{ 1148, 1666, 2252, 2410, name = "BeachLoop" },
}
