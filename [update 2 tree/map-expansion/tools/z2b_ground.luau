--!nocheck
-- tools/z2b_ground.luau (contract Z2b, relief revision 2026-11-23, contracts/G1_relief_rule.md): the layout's own ground
-- (W.height, as 72_district_J.lua "terrain" writes it) sampled every `step` studs over the district and a margin round it,
-- written as JSON for tools/z2b_check.py (terrain against decks, sidewalks, lots, walls) and tools/z2b_relief_plot.py.
-- Read only.
--   lune run tools/z2b_ground.luau <layout file> <out.json> [step]
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local L = require("./z2_lib")
local path = assert(process.args[1], "layout file")
local outPath = assert(process.args[2], "out file")
local step = tonumber(process.args[3] or "4")
local W = L.loadFile(path, "main", {})
assert(W.Z2b and W.Z2b.groundAt, "the layout has no contract Z2b ground")
local x0, x1, z0, z1 = -340, 1340, -5520, -4160
local rows, mats = {}, {}
local nx = math.floor((x1 - x0) / step) + 1
local nz = math.floor((z1 - z0) / step) + 1
for k = 0, nz - 1 do
	local z = z0 + k * step
	local row, mrow = {}, {}
	for i = 0, nx - 1 do
		local x = x0 + i * step
		local h, m = W.height(x, z)
		row[i + 1] = math.floor(h * 1000 + 0.5) / 1000
		mrow[i + 1] = string.sub(m or "?", 1, 2)
	end
	rows[k + 1] = row
	mats[k + 1] = table.concat(mrow, "")
end
fs.writeFile(outPath, serde.encode("json", { x0 = x0, z0 = z0, step = step, nx = nx, nz = nz, h = rows, m = mats }, false))
print(("ground sampled: %d x %d points every %d -> %s"):format(nx, nz, step, outPath))
