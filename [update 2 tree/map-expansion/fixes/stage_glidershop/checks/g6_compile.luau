--!nocheck
-- fixes/stage_glidershop/checks/g6_compile.luau (G6 2026-11-28; Lune 0.10.5): every staged file compiles (a syntax check only)
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local ST = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/[update 2 tree/map-expansion/fixes/stage_glidershop/src/"
local FILES = {
	"Shared/Gliders.lua", "Shared/GliderHold.lua", "Shared/Config.lua", "Shared/DriverPose.lua", "Shared/Showroom.lua",
	"Client/UI/ItemVisual.lua", "Client/UI/ItemPreview.lua",
}
local pass, fail = 0, 0
for _, rel in FILES do
	local src = fs.readFile(ST .. rel)
	local ok, err = pcall(luau.compile, src)
	if ok then
		pass += 1
	else
		fail += 1
		print("FAIL compile " .. rel .. ": " .. tostring(err))
	end
	print(("%-28s %7d bytes %s"):format(rel, #src, if ok then "compiles" else "FAILS"))
end
print(("compile: %d passed, %d failed"):format(pass, fail))
