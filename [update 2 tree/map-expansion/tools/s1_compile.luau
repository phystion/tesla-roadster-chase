--!nocheck
-- tools/s1_compile.luau (contract S1, phase 2): EVERY STAGED FILE COMPILES (a real Luau: Lune's luau.compile). Every .lua
-- under fixes/stage_stores2/ (src, pre/src, build, push_rows.lua) and the S1 tools themselves. Also says, for each
-- staged script, its size and whether src\ still equals pre\ (the push's compare-and-swap base).
--   lune run tools/s1_compile.luau
local H = require("./s1_host")
local fs = require("@lune/fs")
local T = H.tally()

local function list(dir: string): { string }
	local out = {}
	if fs.isDir(dir) then
		H.files(dir, out)
	end
	table.sort(out)
	return out
end
local n = 0
for _, p in list(H.STAGE) do
	if p:sub(-4) == ".lua" then
		n += 1
		local ok, err = H.compiles(p)
		T.ok(ok, p:sub(#H.STAGE + 1) .. " compiles" .. (if ok then "" else ": " .. tostring(err)))
	end
end
for _, name in fs.readDir(H.WORK .. "tools/") do
	if name:sub(1, 3) == "s1_" and name:sub(-5) == ".luau" then
		n += 1
		local ok, err = H.compiles(H.WORK .. "tools/" .. name)
		T.ok(ok, "tools/" .. name .. " compiles" .. (if ok then "" else ": " .. tostring(err)))
	end
end
-- a Studio trap Lune does not catch: string.format("%d", x) with a fraction errors in Studio. Every "%d" in a staged
-- file must be fed an integer: listed here for the eye (the builder's are floors / counts).
local staged = 0
for _, p in list(H.ST) do
	local rel = p:sub(#H.ST + 1)
	local src, pre = H.SRC .. rel, H.PRE .. rel
	staged += 1
	local size = #H.read(p)
	if H.exists(pre) then
		local same = H.exists(src) and fs.readFile(src) == fs.readFile(pre)
		T.ok(same, rel .. ": src == pre (the push's base is today's file)")
		print(string.format("  changed  %-48s %6d bytes (src %d)", rel, size, #H.read(src)))
	else
		T.ok(not H.exists(src), rel .. ": new (no file of that name in src)")
		print(string.format("  new      %-48s %6d bytes", rel, size))
	end
end
print(string.format("  %d files compiled, %d staged scripts", n, staged))
local fails = T.done("s1_compile")
if fails > 0 then
	error("s1_compile failed")
end
