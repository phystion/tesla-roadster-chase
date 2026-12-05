-- round 7b: push the staged BodyKits (pre = round 7's, what cars2 holds) and Config (pre = round 6's) into cars2 with build\tools\push_files.lua;
-- KitCar (systems2) and Visuals (systems) are listed as "already = disk" rows so the push proves they stand as they should.
-- _G.R7B_PUSH_DRY = true for the dry run. LOCAL COPY cars2 only.
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "wrong place: " .. game.Name)
local HS = game:GetService("HttpService")
local run = loadstring(HS:GetAsync("http://127.0.0.1:58761/build/tools/push_files.lua?t=" .. os.clock(), true))()
local I = "%5BUPDATE%20TREES/future-cars/improve/"
return run({
	name = "round7b Solara row + colour",
	dry = _G.R7B_PUSH_DRY == true,
	rows = {
		{ path = "ReplicatedStorage.Shared.BodyKits", file = I .. "round7b/stage/src/Shared/BodyKits.lua", pre = I .. "round7/stage/src/Shared/BodyKits.lua" },
		{ path = "ReplicatedStorage.Shared.Config", file = I .. "round7b/stage/src/Shared/Config.lua", pre = I .. "round6/stage/src/Shared/Config.lua" },
		{ path = "ReplicatedStorage.Shared.KitCar", file = I .. "systems2/stage/src/Shared/KitCar.lua", pre = I .. "systems2/stage/src/Shared/KitCar.lua" },
		{ path = "ReplicatedStorage.Shared.Visuals", file = I .. "systems/stage/src/Shared/Visuals.lua", pre = I .. "systems/stage/src/Shared/Visuals.lua" },
	},
})
