--!nocheck
-- tools/v2_compile.luau (contract V2, 2026-11-23; Lune): every Lua file of contract V2 through luau.compile (a syntax
-- check), and each staged script that has a pre copy compared with today's src\ (pre must equal src byte for byte).
--   lune run tools/v2_compile.luau       (exit code 1 on any failure)
local fs = require("@lune/fs")
local process = require("@lune/process")
local H = require("./v2_host")

local files = {}
local function walk(dir: string)
	for _, name in fs.readDir(dir) do
		local p = dir .. "/" .. name
		if fs.isDir(p) then
			walk(p)
		elseif string.match(name, "%.lua$") or string.match(name, "%.luau$") then
			table.insert(files, p)
		end
	end
end
walk(H.WORK .. "fixes/stage_skydive2/src")
table.insert(files, H.WORK .. "fixes/stage_skydive2/push_rows.lua")
table.insert(files, H.WORK .. "81_skydive_launch.lua")
for _, name in fs.readDir(H.WORK .. "tools") do
	if string.match(name, "^v2_.*%.luau?$") then
		table.insert(files, H.WORK .. "tools/" .. name)
	end
end
table.sort(files)
local bad = 0
for _, p in files do
	if not fs.isFile(p) then
		print("MISSING  " .. p)
		bad += 1
		continue
	end
	local ok, err = H.compiles(p)
	if not ok then
		bad += 1
	end
	print((if ok then "ok    " else "FAIL  ") .. string.sub(p, #H.WORK + 1) .. (if ok then "" else "\n      " .. tostring(err)))
end
-- pre = src
local preBad, preN = 0, 0
local function walkPre(dir: string, rel: string)
	for _, name in fs.readDir(dir) do
		local p = dir .. "/" .. name
		if fs.isDir(p) then
			walkPre(p, rel .. name .. "/")
		else
			preN += 1
			local src = H.SRC .. rel .. name
			if not fs.isFile(src) or fs.readFile(src) ~= fs.readFile(p) then
				preBad += 1
				print("PRE DIFFERS FROM src: " .. rel .. name)
			end
		end
	end
end
walkPre(H.WORK .. "fixes/stage_skydive2/pre/src", "")
print(("%d files compiled, %d failed; %d pre copies, %d differ from src"):format(#files, bad, preN, preBad))
if bad > 0 or preBad > 0 then
	process.exit(1)
end
