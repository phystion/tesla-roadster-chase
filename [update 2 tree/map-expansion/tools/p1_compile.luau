--!nocheck
-- tools/p1_compile.luau (contract P1, 2026-11-24; PEDS EVERYWHERE 2026-11-24): every staged file compiles (Luau).
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local base = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/[update 2 tree/map-expansion/fixes/stage_peds/src/"
local files = { "Shared/Peds.lua", "Shared/PedConfig.lua", "Shared/PedWalks.lua", "Server/Services/WantedService.lua", "Client/Controllers/PedController.lua" }
local bad = 0
for _, f in files do
	local ok, err = pcall(luau.compile, fs.readFile(base .. f))
	print((if ok then "ok    " else "FAIL  ") .. f .. (if ok then "" else ": " .. tostring(err)))
	if not ok then bad += 1 end
end
print(("%d files, %d failed"):format(#files, bad))
