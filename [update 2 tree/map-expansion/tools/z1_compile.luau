-- tools/z1_compile.luau (contract Z1, 2026-11-22): compiles Luau files offline (Lune's Luau compiler) and reports each one's
-- result, so a syntax or type-annotation slip shows before the planning session runs a builder in Studio.
--   lune run tools/z1_compile.luau <file.lua> [more files...]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local failed = 0
for _, path in process.args do
	local src = fs.readFile(path)
	local ok, err = pcall(luau.compile, src)
	if ok then
		local lines = select(2, string.gsub(src, "\n", "\n"))
		print(("compiles: %s (%d lines, %d bytes)"):format(path, lines, #src))
	else
		failed += 1
		print(("FAILS: %s: %s"):format(path, tostring(err)))
	end
end
print(("RESULT: %d failed"):format(failed))
