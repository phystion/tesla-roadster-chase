--!nocheck
-- tools/z2_compile.luau (contract Z2, 2026-11-22): each file named compiles (Luau), is ASCII, has no CR byte.
--   lune run tools/z2_compile.luau <file> [<file> ...]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local bad = 0
for _, f in process.args do
	local src = fs.readFile(f)
	local ok, err = pcall(luau.compile, src)
	local ascii, cr = true, string.find(src, "\r") ~= nil
	for i = 1, #src do
		if string.byte(src, i) > 127 then
			ascii = false
			break
		end
	end
	if not ok or not ascii or cr then bad += 1 end
	print(("%s: compiles %s%s; ASCII %s; CR %s; %d bytes"):format(f, tostring(ok), if ok then "" else " " .. tostring(err), tostring(ascii), tostring(cr), #src))
end
print(if bad == 0 then "ALL OK" else bad .. " FILE(S) NOT OK")
