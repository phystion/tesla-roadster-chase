--!nocheck
-- tools/f2_compile.luau (contract F2): compiles each file given (Lune 0.10.5's luau.compile); prints ok / the error.
--   lune run tools/f2_compile.luau <file> [<file> ...]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local bad = 0
for _, path in process.args do
	local ok, err = pcall(luau.compile, fs.readFile(path))
	print((if ok then "ok    " else "ERROR ") .. path .. (if ok then "" else "\n  " .. tostring(err)))
	if not ok then
		bad += 1
	end
end
process.exit(if bad > 0 then 1 else 0)
