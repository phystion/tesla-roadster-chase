--!nocheck
-- fixes/stage_v5/checks/v5_s_compile.luau (V5 2026-11-28, builder S; Lune 0.10.5): every file of job S in the stage parses
-- (Lune's luau.compile). Exit code 1 on any failure.
--   lune.exe run v5_s_compile.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local ROOT = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/[update 2 tree/map-expansion/fixes/stage_v5/"
local FILES = {
	"src/Shared/Config.lua", "src/Shared/SkydiveConfig.lua", "src/Shared/Skydive.lua", "src/Server/Services/SkydiveService.lua",
	"src/Server/Services/MissionService.lua", "src/Server/Lib/AdminSky.lua", "src/Shared/AdminAbuse/SkyConfig.lua",
	"src/Server/Services/AdminAbuseService.lua", "src/Shared/NetDefs.lua", "build/81_skydive_launch.lua", "build/66b_quests_skydive.lua",
}
local bad = 0
for _, rel in FILES do
	local src = string.gsub(fs.readFile(ROOT .. rel), "\r", "")
	local ok, err = pcall(luau.compile, src)
	if ok then
		print(("ok   %7d  %s"):format(#fs.readFile(ROOT .. rel), rel))
	else
		bad += 1
		print("FAIL " .. rel .. ": " .. tostring(err))
	end
end
print(("compile: %d ok, %d failed"):format(#FILES - bad, bad))
process.exit(if bad > 0 then 1 else 0)
