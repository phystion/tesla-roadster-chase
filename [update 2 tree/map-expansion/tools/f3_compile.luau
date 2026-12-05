--!nocheck
-- tools/f3_compile.luau (contract F3): Luau syntax check of every file given (lune's compiler: catches what Studio's would,
-- except `%d` with a fraction, which no file of F3 formats).
--   lune run tools/f3_compile.luau <file> [<file> ...]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local bad = 0
for _, path in process.args do
	local ok, err = pcall(luau.compile, fs.readFile(path))
	print((if ok then "ok    " else "FAIL  ") .. path .. (if ok then "" else ": " .. tostring(err)))
	if not ok then
		bad += 1
	end
end
print(("%d of %d compile"):format(#process.args - bad, #process.args))
