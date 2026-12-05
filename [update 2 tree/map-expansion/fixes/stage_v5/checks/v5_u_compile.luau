--!nocheck
-- fixes/stage_v5/checks/v5_u_compile.luau (V5 2026-11-28, job U; Lune 0.10.5): every file of job U in the stage compiles
-- (luau.compile = the syntax check the earlier stages used). Run: lune run "<this file>"
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local ST = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/[update 2 tree/map-expansion/fixes/stage_v5/src/"
local FILES = {
	"Client/UI/Garage.lua", "Client/UI/CardArt.lua", "Client/UI/ItemVisual.lua", "Client/UI/ItemPreview.lua", "Shared/Showroom.lua",
	"Client/Controllers/MenuController.lua", "Client/UI/AdminAbusePanel.lua", "Client/UI/AdminEventBar.lua", "Client/UI/AdminRunResults.lua",
	"Client/Controllers/AdminAbuseController.lua", "Shared/NoticeConfig.lua", "Client/UI/Notice.lua", "Shared/ProgressConfig.lua",
}
local pass, fail = 0, 0
for _, f in FILES do
	local ok, err = pcall(function()
		luau.compile(fs.readFile(ST .. f))
	end)
	if ok then
		pass += 1
		print(("ok   %6d  %s"):format(#fs.readFile(ST .. f), f))
	else
		fail += 1
		print("FAIL " .. f .. "  " .. tostring(err))
	end
end
print(("v5_u_compile: %d passed, %d failed"):format(pass, fail))
process.exit(if fail > 0 then 1 else 0)
