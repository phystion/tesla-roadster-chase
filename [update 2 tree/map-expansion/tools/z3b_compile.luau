-- tools/z3b_compile.luau (contract Zb / Z3b, 2026-11-23): compiles Luau files (Lune's luau.compile: the syntax and the
-- type annotations' syntax, nothing run) and says which do not.
--   lune run tools/z3b_compile.luau <file.lua> [<file.lua> ...]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local bad = 0
for _, path in process.args do
	local ok, err = pcall(luau.compile, fs.readFile(path))
	if ok then
		print("ok   " .. path)
	else
		bad += 1
		print("FAIL " .. path .. ": " .. tostring(err))
	end
end
print(("%d of %d compile"):format(#process.args - bad, #process.args))
process.exit(if bad == 0 then 0 else 1)
