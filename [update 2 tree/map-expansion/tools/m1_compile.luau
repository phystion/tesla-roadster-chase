-- m1_compile.luau (contract M1): every Lua file given compiles (the real Luau: lune's luau.compile).
-- Run: lune run m1_compile.luau <file> [<file> ...]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local bad = 0
for _, path in process.args do
	local src = fs.readFile(path)
	local ok, err = pcall(luau.compile, src)
	-- "%d" with a fraction fails in Studio though lune takes it: none of these files may format a non-integer with %d
	print(string.format("%s  %s  (%d bytes)%s", if ok then "ok  " else "FAIL", path, #src, if ok then "" else "  " .. tostring(err)))
	if not ok then
		bad += 1
	end
end
print(string.format("m1_compile: %d files, %d failed", #process.args, bad))
if bad > 0 then
	process.exit(1)
end
