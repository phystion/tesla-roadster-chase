-- ref-map-car/maps.lua: the only map-specific data, by place name. The package itself knows no map.
-- tools/mapstep.lua applies one entry: a RoadsterSpawn part in Workspace (tagged RoadsterKit, so the uninstaller takes
-- it out), kit setting overrides (only where the kit's own guess is wrong), and the map's own scripts to switch off
-- (Enabled = false + attributes RoadsterKitDisabled / RoadsterKitWasEnabled / RoadsterKitWhy; the uninstaller puts
-- them back). Spawns measured 2026-11-14 with tools/measure.lua (a long straight with clear colliders).
return {
	["Night City Map.rbxl"] = {
		-- the 74-stud wide boulevard beside the map's own SpawnLocations (175 studs west of them), facing north-north-west
		-- up 1,236 studs of straight, flat road (Y 884.0 .. 886.3), open sky
		spawn = { pos = Vector3.new(791.1, 886.27, -2699.4), look = Vector3.new(-0.3667, 0, 0.9303) },
		where = "the wide boulevard beside the map's own SpawnLocations, 1,236 studs of straight ahead",
		settings = {},
		disable = {
			{ path = { "Workspace", "Kohl's Admin Infinite", "Credit" }, why = "backdoor risk: require(1868400649), remote code never audited (Kohl's Admin loader)" },
			{ path = { "ServerScriptService", "AntiCollide" }, why = "fights the car's driver: moves every character part into its own RaceCars collision group (and uses removed PhysicsService calls)" },
			{ path = { "Workspace", "SoundScript" }, why = "an endless loop with no wait (while true do Sound:play() end): freezes the server until Roblox's script timeout at every Play (its Sound fails to load here anyway: no permission for the asset)" },
		},
	},
	["Big USA City (1).rbxl"] = {
		-- the long sunken street through the core (Road collider, Y -28.8, 98 wide here), just east of the mouth of the
		-- service tunnel (behind the car), facing east down 1,704 studs of dead flat straight, open sky
		spawn = { pos = Vector3.new(1700, -28.8, -5), look = Vector3.new(1, 0, 0) },
		where = "the sunken main street (Y -28.8) just east of the service tunnel's mouth, 1,704 studs of flat straight ahead",
		settings = {},
		disable = {
			{ path = { "Workspace", "Kohl's Admin Infinite", "Credit" }, why = "backdoor risk: require(1868400649), remote code never audited (Kohl's Admin loader)" },
			{ path = { "Workspace", "STK's AntiCollide" }, why = "backdoor risk: require(8700722446), remote code never audited; it also re-groups every car model added to Workspace" },
			{ path = { "Workspace", "AntiCollide" }, why = "fights the car's driver: moves every character part into its own RaceCars collision group (and uses removed PhysicsService calls)" },
		},
	},
	["Shuto Expressway.rbxl"] = {
		-- the expressway's main carriageway beside Shiba PA (the map's "Siba PA" SpawnLocations are 480 studs away), 48 wide,
		-- facing north up 2,592 studs of straight (a steady 2.4 % climb, Y 129.5 .. 191.7), open sky
		spawn = { pos = Vector3.new(-4580, 129.45, 19960), look = Vector3.new(-0.0087, 0, -1) },
		where = "the expressway's main carriageway beside Shiba PA, 2,592 studs of straight ahead",
		settings = {},
		disable = {
			{ path = { "Workspace", "Kohl's Admin Infinite", "Credit" }, why = "backdoor risk: require(1868400649), remote code never audited (Kohl's Admin loader)" },
			{ path = { "Workspace", "STK's AntiCollide" }, why = "backdoor risk: require(8700722446), remote code never audited; it also re-groups every car model added to Workspace" },
			{ path = { "Workspace", "AntiCollide" }, why = "fights the car's driver: moves every character part into its own RaceCars collision group (and uses removed PhysicsService calls)" },
		},
	},
}
