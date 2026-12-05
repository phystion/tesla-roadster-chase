--!nocheck
-- tools/h1_compile.luau (contract H1): the Luau syntax check of every file given (Lune's compiler: what Studio's would
-- refuse, but for `%d` with a fraction, which the kit never formats with a fraction).
--   lune run tools/h1_compile.luau <file> [<file> ...]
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
