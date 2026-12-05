--!nocheck
-- fixes/stage_stunts/checks/F1_compile.luau (contract F1): every staged / new Luau file compiles (Lune's Luau compiler).
--   lune run F1_compile.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local MX = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/[update 2 tree/map-expansion/"
local files = {
	MX .. "fixes/stage_stunts/src/Server/Services/StuntService.lua",
	MX .. "fixes/stage_stunts/src/Client/UI/Hud.lua",
	MX .. "fixes/stage_stunts/pre/src/Server/Services/StuntService.lua",
	MX .. "fixes/stage_stunts/pre/src/Client/UI/Hud.lua",
	MX .. "fixes/stage_stunts/push_rows.lua",
	MX .. "74_stunt_register.lua",
	MX .. "fixes/F1_questions.lua",
}
local bad = 0
for _, f in files do
	local okR, src = pcall(fs.readFile, f)
	if not okR then
		bad += 1
		print("MISSING " .. f)
	else
		local okC, err = pcall(luau.compile, src)
		print((if okC then "ok   " else "FAIL ") .. f .. (if okC then "" else ("\n     " .. tostring(err))))
		if not okC then bad += 1 end
	end
end
print(("%d files, %d failed"):format(#files, bad))
