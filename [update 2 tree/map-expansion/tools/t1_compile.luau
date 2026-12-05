--!nocheck
-- tools/t1_compile.luau (contract T1b): every file of the pilot compiled (Luau, as Studio's loadstring / script compiler
-- would): the builder, the layout, the staged scripts and their push rows, the tools.
--   lune run tools/t1_compile.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local ROOT = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/"
local WORK = ROOT .. "[update 2 tree/map-expansion/"
local files = {
	WORK .. "79_tunnels.lua", WORK .. "layouts/main_t1.lua", WORK .. "tools/t1_block.lua",
	WORK .. "fixes/stage_tunnels/push_rows.lua",
	WORK .. "fixes/stage_tunnels/src/Server/Services/PoliceService.lua",
	WORK .. "fixes/stage_tunnels/src/Client/UI/MapLayers.lua",
	WORK .. "fixes/stage_tunnels/src/Client/Controllers/FreeCamController.lua",
	WORK .. "tools/t1_layout.luau", WORK .. "tools/t1_net.luau", WORK .. "tools/t1_traffic.luau", WORK .. "tools/t1_world.luau",
	WORK .. "tools/t1_compile.luau", WORK .. "tools/t1_stage_check.luau", WORK .. "tools/t1_pilot_dump.luau",
}
local ok, bad = 0, 0
for _, f in files do
	local okR, src = pcall(fs.readFile, f)
	if not okR then
		print("MISSING " .. f)
		bad += 1
	else
		local s = string.gsub(src, "\r", "")
		local okC, err = pcall(luau.compile, s)
		if okC then
			ok += 1
			print(("ok   %7d bytes  %s"):format(#s, string.sub(f, #WORK + 1)))
		else
			bad += 1
			print("FAIL " .. string.sub(f, #WORK + 1) .. ": " .. tostring(err))
		end
	end
end
print(("RESULT: %d compile, %d fail or missing"):format(ok, bad))
