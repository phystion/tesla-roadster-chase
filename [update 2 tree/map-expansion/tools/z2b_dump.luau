--!nocheck
-- tools/z2b_dump.luau (contract Z2b, 2026-11-23): a main layout file loaded as layout.lua loads it (tools/z2_lib.luau,
-- read only), its chains (every option 40_roads.lua and 60_world.lua read), W.Signals, W.Slips and, when the file has
-- contract Z2b's block, W.Z2b's lists, written as JSON for the Python tools. Read only.
--   lune run tools/z2b_dump.luau <layout file> <out.json>
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local L = require("./z2_lib")
local path = assert(process.args[1], "layout file")
local outPath = assert(process.args[2], "out file")
local W = L.loadFile(path, "main", {})
local function v(p) return { p.X, p.Y, p.Z } end
local out = { chains = {}, signals = W.Signals, slips = W.Slips, z2b = nil }
for _, ch in W.Chains do
	local pts = {}
	for i, p in ch.pts do pts[i] = v(p) end
	table.insert(out.chains, { name = ch.name, kind = ch.kind, width = ch.width, widths = ch.widths, lanes = ch.lanes, speed = ch.speed, pts = pts,
		nodes = ch.nodes, trim0 = ch.trim0, trim1 = ch.trim1, lowStart = ch.lowStart, raised = ch.raised, closed = ch.closed, district = ch.district,
		lampStep = ch.lampStep, traffic = ch.traffic, junctions = ch.junctions, stop0 = ch.stop0, stop1 = ch.stop1, root = ch.root,
		sidewalk = ch.sidewalk, density = ch.density, barriers = ch.barriers, piers = ch.piers, net = ch.net })
end
if W.Z2b then
	local Z = W.Z2b
	out.z2b = { chains = Z.chains, gone = Z.gone, traffic = Z.Traffic, signalsGone = Z.signalsGone, seam = Z.seam }
end
fs.writeFile(outPath, serde.encode("json", out, false))
print(("%d chains, %d signals, %d slip rows -> %s"):format(#out.chains, #out.signals, #out.slips, outPath))
