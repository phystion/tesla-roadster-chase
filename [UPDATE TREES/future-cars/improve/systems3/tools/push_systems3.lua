-- systems3 (SCREEN 2026-11-24; user: "wheres the screen in all the cars", "Yes, add screens"): push the three staged scripts that give
-- the template cars the Roadster's centre screen (Visuals: buildCenterScreen takes no stalk + Visuals.Kit.buildCenterScreen; KitCar:
-- builds it where the row says; BodyKits: the `screen` entry, BodyKits.screenFrame, the rows' numbers) with build\tools\push_files.lua.
-- pre = what cars2 held before (Visuals: systems; KitCar: systems2; BodyKits: round15); Config (round 9b) as an "already = disk" row.
-- _G.S3_PUSH_DRY = true for the dry run. _G.S3_PUSH_PRE = "pushed" compares against systems3\pushed\ instead (a second push after the
-- rows' numbers changed: that folder holds the text of the last push). LOCAL COPY cars2 only.
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "wrong place: " .. game.Name)
local HS = game:GetService("HttpService")
local run = loadstring(HS:GetAsync("http://127.0.0.1:58761/build/tools/push_files.lua?t=" .. os.clock(), true))()
local I = "%5BUPDATE%20TREES/future-cars/improve/"
local again = _G.S3_PUSH_PRE == "pushed"
local P = I .. "systems3/pushed/src/Shared/"
return run({
	name = "systems3 centre screen on the template cars",
	dry = _G.S3_PUSH_DRY == true,
	rows = {
		{ path = "ReplicatedStorage.Shared.BodyKits", file = I .. "systems3/stage/src/Shared/BodyKits.lua", pre = if again then P .. "BodyKits.lua" else I .. "round15/stage/src/Shared/BodyKits.lua" },
		{ path = "ReplicatedStorage.Shared.Config", file = I .. "round9b/stage/src/Shared/Config.lua", pre = I .. "round9b/stage/src/Shared/Config.lua" },
		{ path = "ReplicatedStorage.Shared.KitCar", file = I .. "systems3/stage/src/Shared/KitCar.lua", pre = if again then P .. "KitCar.lua" else I .. "systems2/stage/src/Shared/KitCar.lua" },
		{ path = "ReplicatedStorage.Shared.Visuals", file = I .. "systems3/stage/src/Shared/Visuals.lua", pre = if again then P .. "Visuals.lua" else I .. "systems/stage/src/Shared/Visuals.lua" },
	},
})
