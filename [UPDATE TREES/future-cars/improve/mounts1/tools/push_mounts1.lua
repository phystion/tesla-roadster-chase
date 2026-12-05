-- mounts1 (MOUNTS 2026-11-24): push the staged BodyKits (cabins2's pushed2 + the wing / plate mounts of the Devlo X (plate), the Lambro Solo
-- and the Lambro Cyclone) with build\tools\push_files.lua, exactly as cabins2\tools\push_cabins2.lua does; pre = mounts1\pre_cars2\ (=
-- cabins2\pushed2\: what cars2 holds, 43,854 bytes). Config (round18), KitCar / Visuals (systems3) as "already = disk" rows: no other script
-- changes. _G.MNT1_PUSH_DRY = true for the dry run; _G.MNT1_PUSH_UNDO = true pushes pre_cars2's BodyKits back (pre = the staged file).
-- LOCAL COPY cars2 only.
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "cars2 only")
assert(not game:GetService("RunService"):IsRunning(), "a play test is running: no writes")
local HS = game:GetService("HttpService")
local run = loadstring(HS:GetAsync("http://127.0.0.1:58761/build/tools/push_files.lua?t=" .. os.clock(), true))()
local I = "%5BUPDATE%20TREES/future-cars/improve/"
local STAGE = I .. "mounts1/stage/src/Shared/BodyKits.lua"
local PRE = I .. "mounts1/pre_cars2/src/Shared/BodyKits.lua"
if _G.MNT1_PUSH_UNDO == true then
	return run({
		name = "undo mounts1 wing / plate mounts",
		dry = _G.MNT1_PUSH_DRY == true,
		rows = { { path = "ReplicatedStorage.Shared.BodyKits", file = PRE, pre = STAGE } },
	})
end
return run({
	name = "mounts1 wing / plate mounts (Devlo plate, Solo, Cyclone)",
	dry = _G.MNT1_PUSH_DRY == true,
	rows = {
		{ path = "ReplicatedStorage.Shared.BodyKits", file = STAGE, pre = PRE },
		{ path = "ReplicatedStorage.Shared.Config", file = I .. "round18/stage/src/Shared/Config.lua", pre = I .. "round18/stage/src/Shared/Config.lua" },
		{ path = "ReplicatedStorage.Shared.KitCar", file = I .. "systems3/stage/src/Shared/KitCar.lua", pre = I .. "systems3/stage/src/Shared/KitCar.lua" },
		{ path = "ReplicatedStorage.Shared.Visuals", file = I .. "systems3/stage/src/Shared/Visuals.lua", pre = I .. "systems3/stage/src/Shared/Visuals.lua" },
	},
})
