-- cabins2 (CABIN2 2026-11-24): push the staged BodyKits (seats2's with the Devlo X and Lambro Solo rows' per-car seat cabins: eye,
-- eyePassenger (Devlo), yoke, screen, seat) with build\tools\push_files.lua, exactly as cyclone1\tools\push_cyclone1.lua does;
-- pre = cabins2\pre_cars2\ (what cars2 held: seats2's staged BodyKits, 41,182 bytes, proved equal in the place before this round).
-- KitCar / Visuals (systems3) and Config (round18) as "already = disk" rows: no other script changes.
-- _G.CAB2_PUSH_DRY = true for the dry run. _G.CAB2_PUSH_PRE = "<folder under improve>" compares BodyKits against that folder's
-- src\Shared\BodyKits.lua instead (a second push after a row correction: the text of the first push, kept in cabins2\pushed1\).
-- _G.CAB2_PUSH_UNDO = true pushes pre_cars2's BodyKits back (pre = cabins2's staged file, or _G.CAB2_PUSH_PRE's): the undo of this round's rows.
-- LOCAL COPY cars2 only.
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "cars2 only")
assert(not game:GetService("RunService"):IsRunning(), "a play test is running: no writes")
local HS = game:GetService("HttpService")
local run = loadstring(HS:GetAsync("http://127.0.0.1:58761/build/tools/push_files.lua?t=" .. os.clock(), true))()
local I = "%5BUPDATE%20TREES/future-cars/improve/"
local STAGE = I .. "cabins2/stage/src/Shared/BodyKits.lua"
local PRE = I .. "cabins2/pre_cars2/src/Shared/BodyKits.lua"
if _G.CAB2_PUSH_UNDO == true then
	return run({
		name = "undo cabins2 Devlo / Solo seat rows",
		dry = _G.CAB2_PUSH_DRY == true,
		rows = {
			{ path = "ReplicatedStorage.Shared.BodyKits", file = PRE, pre = if type(_G.CAB2_PUSH_PRE) == "string" then I .. _G.CAB2_PUSH_PRE .. "/src/Shared/BodyKits.lua" else STAGE },
		},
	})
end
return run({
	name = "cabins2 Devlo / Solo seat rows",
	dry = _G.CAB2_PUSH_DRY == true,
	rows = {
		{ path = "ReplicatedStorage.Shared.BodyKits", file = STAGE, pre = if type(_G.CAB2_PUSH_PRE) == "string" then I .. _G.CAB2_PUSH_PRE .. "/src/Shared/BodyKits.lua" else PRE },
		{ path = "ReplicatedStorage.Shared.Config", file = I .. "round18/stage/src/Shared/Config.lua", pre = I .. "round18/stage/src/Shared/Config.lua" },
		{ path = "ReplicatedStorage.Shared.KitCar", file = I .. "systems3/stage/src/Shared/KitCar.lua", pre = I .. "systems3/stage/src/Shared/KitCar.lua" },
		{ path = "ReplicatedStorage.Shared.Visuals", file = I .. "systems3/stage/src/Shared/Visuals.lua", pre = I .. "systems3/stage/src/Shared/Visuals.lua" },
	},
})
