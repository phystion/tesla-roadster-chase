--!nocheck
-- tools/z5_compile.luau (contract Z5, phase 2): every Lua file this contract wrote or changed, compiled by Luau (Lune's
-- luau.compile: syntax and the compiler's own checks; nothing is run).
--   lune run tools/z5_compile.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local MX = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/[update 2 tree/map-expansion/"
local FILES = {
	"72_district_H.lua",
	"78_citykit.lua",
	"layouts/main_z5.lua",
	"tools/z5_data/main_z5_traffic_A.lua",
	"tools/z5_data/main_z5_traffic_C.lua",
	"tools/z5_cut.lua",
	"tools/z5_sync_poles.lua",
	"tools/z5_compile.luau",
	"tools/z5_kit.luau",
	"tools/z5_layout_check.luau",
	"tools/z5_net.luau",
	"tools/z5_traffic.luau",
	"tools/z5_tourdebug.luau",
	"tools/z5_builder_test.luau",
}
local bad = 0
for _, f in FILES do
	local path = MX .. f
	if not fs.isFile(path) then
		print(("MISSING  %s"):format(f))
		bad += 1
		continue
	end
	local src = fs.readFile(path)
	local ok, err = pcall(luau.compile, src, { debugName = f })
	if ok then
		print(("ok       %s (%d bytes)"):format(f, #src))
	else
		print(("FAILED   %s: %s"):format(f, tostring(err)))
		bad += 1
	end
end
print(("RESULT: %d failed of %d"):format(bad, #FILES))
