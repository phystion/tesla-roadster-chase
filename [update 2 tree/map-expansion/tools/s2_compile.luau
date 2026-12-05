--!nocheck
-- tools/s2_compile.luau (contract S2, 2026-11-24; Lune): every .lua under fixes/stage_stores3/ (src, pre/src, build,
-- push_rows.lua) and every S2 tool compiles; each staged file's line ends are the same kind as today's src copy's;
-- every changed hunk carries the mark "STORES 3 2026-11-24".
--   lune run tools/s2_compile.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local ROOT = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/"
local MX = ROOT .. "[update 2 tree/map-expansion/"
local STAGE = MX .. "fixes/stage_stores3/"
local pass, fail = 0, 0
local function ok(c, what)
	if c then
		pass += 1
	else
		fail += 1
		print("  FAIL: " .. what)
	end
end
local function files(dir, out)
	out = out or {}
	if not fs.isDir(dir) then
		return out
	end
	for _, name in fs.readDir(dir) do
		local p = dir .. name
		if fs.isDir(p) then
			files(p .. "/", out)
		else
			table.insert(out, p)
		end
	end
	return out
end
local n = 0
for _, p in files(STAGE) do
	if p:sub(-4) == ".lua" then
		local okc, err = pcall(function()
			luau.compile((string.gsub(fs.readFile(p), "\r", "")))
		end)
		ok(okc, p:sub(#STAGE + 1) .. " compiles" .. (if okc then "" else ": " .. tostring(err)))
		n += 1
	end
end
for _, name in fs.readDir(MX .. "tools/") do
	if name:sub(1, 3) == "s2_" and (name:sub(-4) == ".lua" or name:sub(-5) == ".luau") then
		local okc, err = pcall(function()
			luau.compile((string.gsub(fs.readFile(MX .. "tools/" .. name), "\r", "")))
		end)
		ok(okc, "tools/" .. name .. " compiles" .. (if okc then "" else ": " .. tostring(err)))
		n += 1
	end
end
-- line ends and marks: each staged src file against today's src
for _, p in files(STAGE .. "src/") do
	local rel = p:sub(#(STAGE .. "src/") + 1)
	local mine = fs.readFile(p)
	local today = ROOT .. "src/" .. rel
	if fs.isFile(today) then
		local t = fs.readFile(today)
		local crlfMine, crlfToday = string.find(mine, "\r\n", 1, true) ~= nil, string.find(t, "\r\n", 1, true) ~= nil
		ok(crlfMine == crlfToday, rel .. ": line ends as today's (" .. (if crlfToday then "CRLF" else "LF") .. ")")
		local _, marks = string.gsub(mine, "STORES 3 2026%-11%-24", "")
		ok(marks >= 1, rel .. ": " .. marks .. " marks \"STORES 3 2026-11-24\"")
		local pre = STAGE .. "pre/src/" .. rel
		if fs.isFile(pre) then
			ok(fs.readFile(pre) == t, rel .. ": pre/src is today's src byte for byte")
		else
			ok(false, rel .. ": pre/src copy missing")
		end
	end
end
print(string.format("s2_compile: %d files compiled; %d passed, %d failed", n, pass, fail))
if fail > 0 then
	error("s2_compile failed")
end
