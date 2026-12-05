-- cyclone1 (CABIN 2026-11-24): push the staged BodyKits (systems3's with the Lambro Cyclone row's cabin entries: eye, eyePassenger, yoke,
-- screen) with build\tools\push_files.lua; pre = systems3's staged BodyKits (what cars2 holds). KitCar / Visuals (systems3) and Config
-- (round16) as "already = disk" rows: no other script changes. _G.CYC1_PUSH_DRY = true for the dry run. _G.CYC1_PUSH_PRE = "pushed1"
-- compares BodyKits against cyclone1\pushed1\ instead (the text of the first push, before the screen entry was changed after the
-- check). _G.CYC1_PUSH_UNDO = true pushes systems3's staged BodyKits back (pre = cyclone1's staged file): the undo of this round's row.
-- LOCAL COPY cars2 only.
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "cars2 only")
assert(not game:GetService("RunService"):IsRunning(), "a play test is running: no writes")
local HS = game:GetService("HttpService")
local run = loadstring(HS:GetAsync("http://127.0.0.1:58761/build/tools/push_files.lua?t=" .. os.clock(), true))()
local I = "%5BUPDATE%20TREES/future-cars/improve/"
if _G.CYC1_PUSH_UNDO == true then
	return run({
		name = "undo cyclone1 Lambro Cyclone cabin row",
		dry = _G.CYC1_PUSH_DRY == true,
		rows = {
			{ path = "ReplicatedStorage.Shared.BodyKits", file = I .. "systems3/stage/src/Shared/BodyKits.lua", pre = I .. "cyclone1/stage/src/Shared/BodyKits.lua" },
		},
	})
end
return run({
	name = "cyclone1 Lambro Cyclone cabin row",
	dry = _G.CYC1_PUSH_DRY == true,
	rows = {
		{ path = "ReplicatedStorage.Shared.BodyKits", file = I .. "cyclone1/stage/src/Shared/BodyKits.lua", pre = if _G.CYC1_PUSH_PRE == "pushed1" then I .. "cyclone1/pushed1/src/Shared/BodyKits.lua" else I .. "systems3/stage/src/Shared/BodyKits.lua" },
		{ path = "ReplicatedStorage.Shared.Config", file = I .. "round16/stage/src/Shared/Config.lua", pre = I .. "round16/stage/src/Shared/Config.lua" },
		{ path = "ReplicatedStorage.Shared.KitCar", file = I .. "systems3/stage/src/Shared/KitCar.lua", pre = I .. "systems3/stage/src/Shared/KitCar.lua" },
		{ path = "ReplicatedStorage.Shared.Visuals", file = I .. "systems3/stage/src/Shared/Visuals.lua", pre = I .. "systems3/stage/src/Shared/Visuals.lua" },
	},
})
