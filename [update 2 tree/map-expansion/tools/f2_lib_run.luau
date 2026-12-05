--!nocheck
-- tools/f2_lib_run.luau (contract F2, offline, Lune 0.10.5): 73_road_fixes.lua's own pure geometry (mode "lib") run on
-- the game's road data (src/Shared/RoadNetwork.lua, CFrame.lookAt fixed: tools/f2_env.luau): every slip side's two
-- corner polygons (what "floors" paves) and its interior (what the staged slip builder clears), written as JSON for the
-- Python proof (tools/f2_proof.py). Read only; writes one file.
--   lune run tools/f2_lib_run.luau <out.json>
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local serde = require("@lune/serde")
local E = require("./f2_env")
local out = process.args[1] or "corners.json"

local RN = E.roads()
local src = string.gsub(fs.readFile(E.WORK .. "73_road_fixes.lua"), "\r", "")
local GEO = luau.load(src, { debugName = "73_road_fixes", environment = E.env() })(nil, "lib")

local function v(p)
	return { p.X, p.Y, p.Z }
end
local sides = {}
local nCorners, nTris, errs = 0, 0, 0
for _, side in RN.slipSides() do
	local key = side.node .. "|" .. side.street
	local corners, err = GEO.corners(RN, side)
	local rec = { key = key, err = err, corners = {} }
	for _, c in corners do
		if c.poly then
			local poly = {}
			for _, p in c.poly do
				table.insert(poly, v(p))
			end
			local near = {}
			for _, p in c.near do
				table.insert(near, v(p))
			end
			table.insert(rec.corners, { kind = c.kind, poly = poly, top = c.top, area = c.area, near = near })
			nCorners += 1
			nTris += #c.poly - 2
		else
			table.insert(rec.corners, { kind = c.kind, err = c.err })
			errs += 1
		end
	end
	local inner = GEO.interior(RN, side)
	if inner then
		rec.interior = {}
		for _, p in inner do
			table.insert(rec.interior, v(p))
		end
	end
	table.insert(sides, rec)
end
fs.writeFile(out, serde.encode("json", { sides = sides }, false))
print(("f2_lib_run: %d sides, %d corner polygons (%d triangles = %d wedges), %d without one -> %s"):format(#sides, nCorners, nTris, nTris * 2, errs, out))
