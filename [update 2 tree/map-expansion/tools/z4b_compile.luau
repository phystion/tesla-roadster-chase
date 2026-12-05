--!nocheck
-- tools/z4b_compile.luau (contract Z4b, 2026-11-23): compiles Highstep's Luau files with Lune's real Luau compiler (syntax
-- and the compiler's own checks; nothing is run): 72_district_E.lua and layouts/east_z4b.lua (and the two traffic
-- variants). A file that does not compile prints its error and the RESULT counts it.
--   lune run tools/z4b_compile.luau [file ...]        (from the map-expansion folder)
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local files = {}
for _, a in process.args do table.insert(files, a) end
if #files == 0 then
	files = { "72_district_E.lua", "layouts/east_z4b.lua", "tools/z4b_data/east_z4b_traffic_B.lua", "tools/z4b_data/east_z4b_traffic_C.lua" }
end
local failed = 0
for _, path in files do
	local ok, err = pcall(function()
		local src = fs.readFile(path)
		local bc = luau.compile(src, { debugName = path })
		return #bc
	end)
	if ok then
		print(("compiles: %s (%d bytes of source)"):format(path, #fs.readFile(path)))
	else
		failed += 1
		print(("DOES NOT COMPILE: %s: %s"):format(path, tostring(err)))
	end
end
print(("RESULT: %d of %d do not compile"):format(failed, #files))
