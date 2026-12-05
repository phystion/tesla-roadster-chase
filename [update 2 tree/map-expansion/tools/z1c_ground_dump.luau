-- tools/z1c_ground_dump.luau (contract Z1c, 2026-11-23): the layout's OWN ground (W.height, which asks W.Z1c.groundAt
-- first inside the seams) at the middle of every 4-stud voxel column inside Bowline's seams, run offline in Lune with the
-- real layout file, so tools/z1c_check.py can hold it against tools/z1c_ground.py (the same rules in Python) and model the
-- voxels 72_district_NH.lua's "terrain" writes. Writes a text file: a header line, then one line per column
-- "x z h mat own" (mat: P G D C A R S = Pavement Grass Ground Cobblestone Asphalt Rock Sand; own: 1 when W.Z1c.groundAt
-- answered, 0 when W.height's own rule did).
--   lune run tools/z1c_ground_dump.luau [layout.lua] [out.txt]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local process = require("@lune/process")

local path = process.args[1] or "layouts/west_z1c.lua"
local outPath = process.args[2] or "tools/z1c_data/ground_dump.txt"
local genv = getfenv(1)
local env = setmetatable({ Vector3 = roblox.Vector3, CFrame = roblox.CFrame, Color3 = roblox.Color3, _G = {} }, { __index = genv })
local W = luau.load(fs.readFile(path), { debugName = path, environment = env })()
local ZC = assert(W.Z1c, "the layout has no Z1c block")
local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
for i = 1, #ZC.seam, 2 do
	x0, x1 = math.min(x0, ZC.seam[i]), math.max(x1, ZC.seam[i])
	z0, z1 = math.min(z0, ZC.seam[i + 1]), math.max(z1, ZC.seam[i + 1])
end
x0, x1, z0, z1 = 4 * math.floor((x0 - 8) / 4), 4 * math.ceil((x1 + 8) / 4), 4 * math.floor((z0 - 8) / 4), 4 * math.ceil((z1 + 8) / 4)
local M = { Pavement = "P", Grass = "G", Ground = "D", Cobblestone = "C", Asphalt = "A", Rock = "R", Sand = "S" }
local lines = { ("box %d %d %d %d TOP %.3f"):format(x0, x1, z0, z1, W.TOP) }
local t0 = os.clock()
local n = 0
for x = x0 + 2, x1 - 2, 4 do
	for z = z0 + 2, z1 - 2, 4 do
		if ZC.inDistrict(x, z) then
			local h, m = W.height(x, z)
			local own = ZC.groundAt(x, z)
			table.insert(lines, ("%d %d %.3f %s %d"):format(x, z, h, M[m] or "?", if own then 1 else 0))
			n += 1
		end
	end
end
fs.writeFile(outPath, table.concat(lines, "\n") .. "\n")
print(("%d columns inside the seams (box x %d .. %d, z %d .. %d) in %.1f s -> %s"):format(n, x0, x1, z0, z1, os.clock() - t0, outPath))
