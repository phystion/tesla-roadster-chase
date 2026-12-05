-- m4_compile.luau (contract M4): every file given compiles as Luau (the common rules' syntax check).
-- Run: lune run m4_compile.luau <file> [<file> ...]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local bad = 0
for _, p in process.args do
	local ok, err = pcall(function()
		return luau.compile(fs.readFile(p))
	end)
	if not ok then
		bad += 1
		print("FAILS " .. p .. ": " .. tostring(err))
	else
		print("ok    " .. p)
	end
end
print(("m4_compile: %d files, %d fail"):format(#process.args, bad))
if bad > 0 then
	process.exit(1)
end
