-- round 13a: push the staged BodyKits (round 12's + the preview row SolaraNew: Solara's pointed prow, template in RoadsterAssets.BodiesPreview;
-- pre = round 12's, what cars2 holds) with build\tools\push_files.lua; Config (round 9b), KitCar (systems2) and Visuals (systems) as
-- "already = disk" rows. _G.R13_PUSH_DRY = true for the dry run. LOCAL COPY cars2 only.
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "wrong place: " .. game.Name)
local HS = game:GetService("HttpService")
local run = loadstring(HS:GetAsync("http://127.0.0.1:58761/build/tools/push_files.lua?t=" .. os.clock(), true))()
local I = "%5BUPDATE%20TREES/future-cars/improve/"
return run({
	name = "round13a SolaraNew pointed prow preview row",
	dry = _G.R13_PUSH_DRY == true,
	rows = {
		{ path = "ReplicatedStorage.Shared.BodyKits", file = I .. "round13/stage/src/Shared/BodyKits.lua", pre = I .. "round12/stage/src/Shared/BodyKits.lua" },
		{ path = "ReplicatedStorage.Shared.Config", file = I .. "round9b/stage/src/Shared/Config.lua", pre = I .. "round9b/stage/src/Shared/Config.lua" },
		{ path = "ReplicatedStorage.Shared.KitCar", file = I .. "systems2/stage/src/Shared/KitCar.lua", pre = I .. "systems2/stage/src/Shared/KitCar.lua" },
		{ path = "ReplicatedStorage.Shared.Visuals", file = I .. "systems/stage/src/Shared/Visuals.lua", pre = I .. "systems/stage/src/Shared/Visuals.lua" },
	},
})
