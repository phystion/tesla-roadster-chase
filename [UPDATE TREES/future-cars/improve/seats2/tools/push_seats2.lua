-- seats2 (SEATS2 2026-11-24): push the one-seat car code into the LOCAL COPY cars2 with build\tools\push_files.lua (compare-and-swap: each
-- script must be what cars2 held before, seats2\pre_cars2\ (= seats1's pushed files), or already this round's; read back; two undo
-- waypoints). Files: seats2\stage\src\... (= src + this round), VehicleService / CharacterService from seats2\stage_cars2\ (cars2's own
-- copies, which differ from src, with the same hunks). _G.SEATS2_PUSH_DRY = true for the dry run; _G.SEATS2_PUSH_UNDO = true pushes
-- pre_cars2\ back (the undo of this round).
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "cars2 only")
assert(not game:GetService("RunService"):IsRunning(), "a play test is running: no writes")
local HS = game:GetService("HttpService")
local run = loadstring(HS:GetAsync("http://127.0.0.1:58761/build/tools/push_files.lua?t=" .. os.clock(), true))()
local S = "%5BUPDATE%20TREES/future-cars/improve/seats2/"
local ROWS = {
	{ "ReplicatedStorage.Shared.BodyKits", "stage/src/Shared/BodyKits.lua", "pre_cars2/Shared/BodyKits.lua" },
	{ "ReplicatedStorage.Shared.AdminAbuse.CineDirector", "stage/src/Shared/AdminAbuse/CineDirector.lua", "pre_cars2/Shared/AdminAbuse/CineDirector.lua" },
	{ "ServerScriptService.Services.VehicleService", "stage_cars2/Server/Services/VehicleService.lua", "pre_cars2/Server/Services/VehicleService.lua" },
	{ "ServerScriptService.Services.CharacterService", "stage_cars2/Server/Services/CharacterService.lua", "pre_cars2/Server/Services/CharacterService.lua" },
	{ "StarterPlayer.StarterPlayerScripts.Controllers.DriverPoseController", "stage/src/Client/Controllers/DriverPoseController.lua", "pre_cars2/Client/Controllers/DriverPoseController.lua" },
}
local undo = _G.SEATS2_PUSH_UNDO == true
local rows = {}
for _, r in ROWS do
	table.insert(rows, { path = r[1], file = S .. (if undo then r[3] else r[2]), pre = S .. (if undo then r[2] else r[3]) })
end
return run({
	name = if undo then "undo seats2 one-seat cars" else "seats2 one-seat cars",
	dry = _G.SEATS2_PUSH_DRY == true,
	rows = rows,
})
