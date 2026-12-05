-- hidebars1 (HIDEBARS 2026-11-24): push the staged KitCar (systems3's + the one HideInside line) with build\tools\push_files.lua, as the
-- earlier rounds' push tools do; pre = hidebars1\pre_cars2\ (= systems3's staged KitCar, 18,205 bytes: what cars2 holds). BodyKits (mounts1),
-- Config (round18), Visuals (systems3) as "already = disk" rows: no other script changes. _G.HB1_PUSH_DRY = true for the dry run;
-- _G.HB1_PUSH_UNDO = true pushes pre_cars2's KitCar back (pre = the staged file). LOCAL COPY cars2 only.
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "cars2 only")
assert(not game:GetService("RunService"):IsRunning(), "a play test is running: no writes")
local HS = game:GetService("HttpService")
local run = loadstring(HS:GetAsync("http://127.0.0.1:58761/build/tools/push_files.lua?t=" .. os.clock(), true))()
local I = "%5BUPDATE%20TREES/future-cars/improve/"
local STAGE = I .. "hidebars1/stage/src/Shared/KitCar.lua"
local PRE = I .. "hidebars1/pre_cars2/src/Shared/KitCar.lua"
if _G.HB1_PUSH_UNDO == true then
	return run({
		name = "undo hidebars1 KitCar HideInside",
		dry = _G.HB1_PUSH_DRY == true,
		rows = { { path = "ReplicatedStorage.Shared.KitCar", file = PRE, pre = STAGE } },
	})
end
return run({
	name = "hidebars1 KitCar HideInside (the Solo's canopy frame hidden in first person)",
	dry = _G.HB1_PUSH_DRY == true,
	rows = {
		{ path = "ReplicatedStorage.Shared.KitCar", file = STAGE, pre = PRE },
		{ path = "ReplicatedStorage.Shared.BodyKits", file = I .. "mounts1/stage/src/Shared/BodyKits.lua", pre = I .. "mounts1/stage/src/Shared/BodyKits.lua" },
		{ path = "ReplicatedStorage.Shared.Config", file = I .. "round18/stage/src/Shared/Config.lua", pre = I .. "round18/stage/src/Shared/Config.lua" },
		{ path = "ReplicatedStorage.Shared.Visuals", file = I .. "systems3/stage/src/Shared/Visuals.lua", pre = I .. "systems3/stage/src/Shared/Visuals.lua" },
	},
})
