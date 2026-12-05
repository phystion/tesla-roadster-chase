--!nocheck
-- tools/t1_pilot_dump.luau (contract T1b): what reports/T1_pilot.png draws, as JSON (tools/t1_data/pilot.json): every chain of
-- layouts/main_t1.lua within the pilot's box (points with heights, width, root), the pilot's own data (W.T1b: the hall, the
-- shaft, the pieces), the layout's ground along the line z -5,720.
--   lune run tools/t1_pilot_dump.luau
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local L = require("./z2_lib")
local W = L.loadFile(L.WORK .. "layouts/main_t1.lua", "main", {})
local T = W.T1b
local BOX = { x0 = -700, x1 = 1700, z0 = -6300, z1 = -5150 }
local chains = {}
for _, ch in W.Chains do
	local near = false
	for _, p in ch.pts do
		if p.X > BOX.x0 and p.X < BOX.x1 and p.Z > BOX.z0 and p.Z < BOX.z1 then near = true end
	end
	if near then
		local pts = {}
		for i, p in ch.pts do pts[i] = { p.X, p.Y, p.Z } end
		table.insert(chains, { name = ch.name, width = ch.width, root = ch.root, raised = ch.raised == true, pilot = T.mine[ch.name] == true,
			under = T.UNDER[ch.name] == true, pts = pts, trim0 = ch.trim0 or 0, trim1 = ch.trim1 or 0 })
	end
end
local ground = {}
for x = -320, 1320, 4 do
	local h = W.height(x, -5720)
	table.insert(ground, { x, h })
end
local P = T.pieces.vault
local out = {
	box = BOX, chains = chains, ground = ground, S = T.S,
	hall = { c = { T.hall.c.X, T.hall.c.Y, T.hall.c.Z }, ringR = T.hall.ringR, ringW = T.hall.ringW, island = T.hall.island, drum = T.hall.drum, wallIn = T.hall.wallIn },
	shaft = { c = { T.shaft.c.X, T.shaft.c.Y, T.shaft.c.Z }, rc = T.shaft.rc, core = T.shaft.core, wallIn = T.shaft.wallIn, wallOut = T.shaft.wallOut },
	take = P.take, cuttings = P.cuttings, tubes = P.tubes, tees = (function()
		local t = {}
		for _, e in T.tees do table.insert(t, { node = e.node, x = e.at.X, z = e.at.Z }) end
		return t
	end)(),
}
fs.writeFile(L.WORK .. "tools/t1_data/pilot.json", serde.encode("json", out))
print(("pilot.json: %d chains"):format(#chains))
