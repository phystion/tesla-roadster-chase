--!nocheck
-- tools/s3_compile.luau (contract S3, 2026-11-24; Lune): tools/s2_compile.luau for the STORES 4 stage: every .lua under
-- fixes/stage_stores4/ (src, pre/src, push_rows.lua), every S3 tool and tools/s2_light_preview.lua compile; each staged
-- file's line ends are the same kind as today's src copy's; every staged file carries the mark "STORES 4 2026-11-24";
-- each pre/src copy is today's src byte for byte; and the staged file minus today's src is only hunks (the parts of
-- today's file it keeps are in the same order: a LCS of lines covers every line of today's file but the ones a hunk
-- replaced, and every line that is new or gone lies inside a STORES 4 hunk or is a line of one).
--   lune run tools/s3_compile.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local ROOT = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/"
local MX = ROOT .. "[update 2 tree/map-expansion/"
local STAGE = MX .. "fixes/stage_stores4/"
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
local function compiles(p)
	local okc, err = pcall(function()
		luau.compile((string.gsub(fs.readFile(p), "\r", "")))
	end)
	return okc, err
end
local n = 0
for _, p in files(STAGE) do
	if p:sub(-4) == ".lua" then
		local okc, err = compiles(p)
		ok(okc, p:sub(#STAGE + 1) .. " compiles" .. (if okc then "" else ": " .. tostring(err)))
		n += 1
	end
end
for _, name in fs.readDir(MX .. "tools/") do
	if (name:sub(1, 3) == "s3_" or name == "s2_light_preview.lua") and (name:sub(-4) == ".lua" or name:sub(-5) == ".luau") then
		local okc, err = compiles(MX .. "tools/" .. name)
		ok(okc, "tools/" .. name .. " compiles" .. (if okc then "" else ": " .. tostring(err)))
		n += 1
	end
end
-- the lines of a file
local function lines(s)
	local out = {}
	for l in (string.gsub(s, "\r", "") .. "\n"):gmatch("([^\n]*)\n") do
		table.insert(out, l)
	end
	return out
end
for _, p in files(STAGE .. "src/") do
	local rel = p:sub(#(STAGE .. "src/") + 1)
	local mine = fs.readFile(p)
	local today = ROOT .. "src/" .. rel
	if fs.isFile(today) then
		local t = fs.readFile(today)
		local crlfMine, crlfToday = string.find(mine, "\r\n", 1, true) ~= nil, string.find(t, "\r\n", 1, true) ~= nil
		ok(crlfMine == crlfToday, rel .. ": line ends as today's (" .. (if crlfToday then "CRLF" else "LF") .. ")")
		local _, marks = string.gsub(mine, "STORES 4 2026%-11%-24", "")
		ok(marks >= 1, rel .. ": " .. marks .. " marks \"STORES 4 2026-11-24\"")
		local pre = STAGE .. "pre/src/" .. rel
		if fs.isFile(pre) then
			ok(fs.readFile(pre) == t, rel .. ": pre/src is today's src byte for byte")
		else
			ok(false, rel .. ": pre/src copy missing")
		end
		-- the hunks: an LCS of lines; every line not in it (new in mine, or gone from today's) must lie in a block of
		-- changed lines of which at least one line (of mine, or the line just before / after in mine) carries the mark
		local a, b = lines(t), lines(mine)
		local na, nb = #a, #b
		local L = table.create((na + 1) * (nb + 1), 0)
		local function at(i, j) return L[i * (nb + 1) + j + 1] end
		for i = na - 1, 0, -1 do
			for j = nb - 1, 0, -1 do
				local v
				if a[i + 1] == b[j + 1] then
					v = at(i + 1, j + 1) + 1
				else
					v = math.max(at(i + 1, j), at(i, j + 1))
				end
				L[i * (nb + 1) + j + 1] = v
			end
		end
		-- walk it: blocks of change
		local i, j = 0, 0
		local blocks, unmarked = 0, 0
		while i < na or j < nb do
			if i < na and j < nb and a[i + 1] == b[j + 1] then
				i += 1
				j += 1
			else
				local j0 = j
				while (i < na or j < nb) and not (i < na and j < nb and a[i + 1] == b[j + 1]) do
					if j < nb and (i >= na or at(i, j + 1) >= at(i + 1, j)) then
						j += 1
					else
						i += 1
					end
				end
				blocks += 1
				-- the block's own new lines, or the 40 lines of mine round it (a hunk's BEGIN / END lines, or its comment)
				local marked = false
				for k = math.max(1, j0 - 40), math.min(nb, j + 40) do
					if string.find(b[k], "STORES 4 2026-11-24", 1, true) then
						marked = true
						break
					end
				end
				if not marked then
					unmarked += 1
					print(string.format("    %s: a change at line %d of the staged file has no STORES 4 mark near it", rel, j0 + 1))
				end
			end
		end
		ok(unmarked == 0, string.format("%s: %d blocks of change against today's src, each inside / beside a STORES 4 mark", rel, blocks))
	end
end
print(string.format("s3_compile: %d files compiled; %d passed, %d failed", n, pass, fail))
if fail > 0 then
	error("s3_compile failed")
end
