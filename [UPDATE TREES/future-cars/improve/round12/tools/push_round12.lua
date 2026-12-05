-- round 12: push the staged BodyKits (round 11b's with the real row `Orbit` put back exactly as it stood in round 9b's file: the sharp
-- wedge on flat wheels, tilt 0; user, shown the restyle: "the right car looks strange the old model was better since it was sharper and made
-- more sense"; pre = round 11b's, what cars2 holds) with build\tools\push_files.lua; Config (round 9b), KitCar (systems2) and Visuals
-- (systems) as "already = disk" rows. _G.R12_PUSH_DRY = true for the dry run. LOCAL COPY cars2 only.
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "wrong place: " .. game.Name)
local HS = game:GetService("HttpService")
local run = loadstring(HS:GetAsync("http://127.0.0.1:58761/build/tools/push_files.lua?t=" .. os.clock(), true))()
local I = "%5BUPDATE%20TREES/future-cars/improve/"
return run({
	name = "round12 Orbit wedge back (flat wheels, tilt 0)",
	dry = _G.R12_PUSH_DRY == true,
	rows = {
		{ path = "ReplicatedStorage.Shared.BodyKits", file = I .. "round12/stage/src/Shared/BodyKits.lua", pre = I .. "round11b/stage/src/Shared/BodyKits.lua" },
		{ path = "ReplicatedStorage.Shared.Config", file = I .. "round9b/stage/src/Shared/Config.lua", pre = I .. "round9b/stage/src/Shared/Config.lua" },
		{ path = "ReplicatedStorage.Shared.KitCar", file = I .. "systems2/stage/src/Shared/KitCar.lua", pre = I .. "systems2/stage/src/Shared/KitCar.lua" },
		{ path = "ReplicatedStorage.Shared.Visuals", file = I .. "systems/stage/src/Shared/Visuals.lua", pre = I .. "systems/stage/src/Shared/Visuals.lua" },
	},
})
