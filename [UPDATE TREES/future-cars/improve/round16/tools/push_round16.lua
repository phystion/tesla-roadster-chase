-- round 16: push the staged Config (round 9b's with the three NEW card pictures: Orbit 123401848998729, Solara 88338447989875,
-- Nightfall 77109247298791; user, 2026-11-24: "now we changed the car update the icons for some cars too", "Yes, upload cards") into the
-- LOCAL COPY cars2 with build\tools\push_files.lua; BodyKits / KitCar / Visuals (systems3) as "already = disk" rows.
-- _G.R16_PUSH_DRY = true for the dry run.
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "wrong place: " .. game.Name)
local HS = game:GetService("HttpService")
local run = loadstring(HS:GetAsync("http://127.0.0.1:58761/build/tools/push_files.lua?t=" .. os.clock(), true))()
local I = "%5BUPDATE%20TREES/future-cars/improve/"
return run({
	name = "round16 new card pictures",
	dry = _G.R16_PUSH_DRY == true,
	rows = {
		{ path = "ReplicatedStorage.Shared.Config", file = I .. "round16/stage/src/Shared/Config.lua", pre = I .. "round9b/stage/src/Shared/Config.lua" },
		{ path = "ReplicatedStorage.Shared.BodyKits", file = I .. "systems3/stage/src/Shared/BodyKits.lua", pre = I .. "systems3/stage/src/Shared/BodyKits.lua" },
		{ path = "ReplicatedStorage.Shared.KitCar", file = I .. "systems3/stage/src/Shared/KitCar.lua", pre = I .. "systems3/stage/src/Shared/KitCar.lua" },
		{ path = "ReplicatedStorage.Shared.Visuals", file = I .. "systems3/stage/src/Shared/Visuals.lua", pre = I .. "systems3/stage/src/Shared/Visuals.lua" },
	},
})
