-- tools/z3b_ground_dump.luau (contract Zb / Z3b, 2026-11-23): the layout's OWN ground (W.height, W.Z3b.ground, W.roadGap,
-- W.Z3b.goneGap, W.Z3b.inDistrict) at the middle of every 4-stud voxel column of Sea Fan's box, run offline in Lune with
-- the real layout file, so tools/z3b_check.py can model the voxels 72_district_C.lua's "terrain" writes (the same formula as
-- 20_terrain.lua) without a copy of the ground rule. Writes a compact text file: a header line, then one line per column
-- "x z h mat inD own roadGap goneGap" (mat: P G S D = Pavement Grass Sand Ground; own: 1 when W.Z3b.ground has a say).
--   lune run tools/z3b_ground_dump.luau <layout.lua> <out.txt> [x0 x1 z0 z1 (for the built layout, with no Z3b block)]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local process = require("@lune/process")

local path, outPath = process.args[1], process.args[2]
assert(path and outPath, "usage: lune run tools/z3b_ground_dump.luau <layout.lua> <out.txt>")
local genv = getfenv(1)
local env = setmetatable({ Vector3 = roblox.Vector3, CFrame = roblox.CFrame, Color3 = roblox.Color3, _G = {} }, { __index = genv })
local W = luau.load(fs.readFile(path), { debugName = path, environment = env })()
-- (a layout with no Z3b block, the built one: the box given as the 3rd .. 6th arguments, nothing of Z3b's asked)
local Z3 = W.Z3b
local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
if Z3 then
	for i = 1, #Z3.seam, 2 do
		x0, x1 = math.min(x0, Z3.seam[i]), math.max(x1, Z3.seam[i])
		z0, z1 = math.min(z0, Z3.seam[i + 1]), math.max(z1, Z3.seam[i + 1])
	end
	x0, x1, z0, z1 = 4 * math.floor((x0 - 8) / 4), 4 * math.ceil((x1 + 8) / 4), 4 * math.floor((z0 - 8) / 4), 4 * math.ceil((z1 + 8) / 4)
else
	x0, x1, z0, z1 = tonumber(process.args[3]), tonumber(process.args[4]), tonumber(process.args[5]), tonumber(process.args[6])
	assert(x0 and x1 and z0 and z1, "a layout with no Z3b block needs the box: x0 x1 z0 z1")
	Z3 = { ground = function() return nil end, inDistrict = function() return false end, goneGap = function() return math.huge end }
end
local M = { Pavement = "P", Grass = "G", Sand = "S", Ground = "D" }
local lines = { ("box %d %d %d %d SURF %.3f SEA %.3f TOP %.3f"):format(x0, x1, z0, z1, W.SURF, W.SEA, W.TOP) }
local t0 = os.clock()
local n = 0
for x = x0 + 2, x1 - 2, 4 do
	for z = z0 + 2, z1 - 2, 4 do
		local h, m = W.height(x, z)
		local own = Z3.ground(x, z)
		local g = W.roadGap(x, z)
		local gg = Z3.goneGap(x, z)
		table.insert(lines, ("%d %d %.3f %s %d %d %.2f %.2f"):format(x, z, h, M[m] or "?", if Z3.inDistrict(x, z) then 1 else 0, if own then 1 else 0,
			if g == math.huge then 9999 else g, if gg == math.huge then 9999 else gg))
		n += 1
	end
end
fs.writeFile(outPath, table.concat(lines, "\n") .. "\n")
print(("%d columns of the box x %d .. %d, z %d .. %d in %.1f s -> %s"):format(n, x0, x1, z0, z1, os.clock() - t0, outPath))
