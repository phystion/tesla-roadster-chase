--!strict
-- NetDefs (RoadsterKit stub): only the remotes the car kit uses. Rates and argument types are the game's own
-- (src/Shared/NetDefs.lua); everything else of the game (police, shop, missions, races, data ...) is left out.
-- KitRespawn is the kit's own: back to the map's spawn.
return {
	ToServer = {
		Spawn = { rate = 1, args = {} }, -- (VehicleService listens; the kit never sends it)
		Despawn = { rate = 1, args = {} }, -- (same)
		EnterGarage = { rate = 1, args = {} }, -- (same: there is no GarageZone in these maps)
		ResetCar = { rate = 0.5, args = {} }, -- flip upright / unstick
		ToRoad = { rate = 0.5, args = {} }, -- (VehicleService listens; the kit has no TELEPORT TO ROAD button)
		Ability = { rate = 12, args = { "string", "boolean" } }, -- "Boost" | "Fly" held down / let go
		SettingSet = { rate = 8, args = { "string", "any" } }, -- DriveController sends the camera view; nothing saves it
		CarFx = { rate = 14, args = { "string", "number" } }, -- engine state for other players (CarFxService)
		Flip = { rate = 3, args = {} }, -- my car started a flip (the game's quests; nobody listens here)
		KitRespawn = { rate = 0.5, args = {} }, -- RoadsterKit: put my car back on the map's spawn
	},
	ToClient = {
		"Profile", -- (never sent: no data; DriveController / kit modules only listen)
		"Event", -- { type = "Spawned" } from VehicleService
		"JetsRefill", -- BOOST and FLY full at once (VehicleService:refillJets; the kit's respawn)
	},
	Functions = {},
}
