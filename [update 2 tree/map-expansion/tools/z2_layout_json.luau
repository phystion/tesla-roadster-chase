--!nocheck
-- Z2 offline: a main layout file on the stand-in place (T_kerb's env with a layout path): its chains, the REAL
-- 50_sidewalks.lua's rects, and the layout's W.Z2 (plates, fills, cuts) as JSON.
-- lune run tools/z2_layout_json.luau <layout file> <out.json>
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local E = require("./z2_env")
E.layoutPath = process.args[1]
local outPath = process.args[2] or "plan.json"
local P = E.place("main", {})
local W = P.W
print(P.run(E.WORK .. "50_sidewalks.lua", "apply"))
local function v(p) return { p.X, p.Y, p.Z } end
local out = { chains = {}, walks = {}, slips = W.Slips, signals = W.Signals, plates = {}, fills = {}, cuts = {}, circles = {}, pads = {} }
for _, ch in W.Chains do
	local pts = {}
	for i, p in ch.pts do pts[i] = v(p) end
	table.insert(out.chains, { name = ch.name, kind = ch.kind, width = ch.width, pts = pts, nodes = ch.nodes, trim0 = ch.trim0, trim1 = ch.trim1,
		raised = ch.raised, closed = ch.closed, district = ch.district, endPad = ch.endPad, mine = W.Z2 and W.Z2.chains[ch.name] ~= nil,
		barriers = ch.barriers, deckLamps = ch.deckLamps, lampStep = ch.lampStep, piers = ch.piers, pierStep = ch.pierStep, traffic = ch.traffic,
		junctions = ch.junctions, stop0 = ch.stop0, stop1 = ch.stop1, lanes = ch.lanes, root = ch.root })
end
for _, f in P.land:GetChildren() do
	if string.find(f.Name, "^Sidewalks") then
		for _, p in f:GetChildren() do
			local c, s = p.CFrame.Position, p.Size
			table.insert(out.walks, { grid = f.Name, x0 = c.X - s.X / 2, x1 = c.X + s.X / 2, z0 = c.Z - s.Z / 2, z1 = c.Z + s.Z / 2, top = c.Y + s.Y / 2 })
		end
	end
end
local Z = W.Z2
if Z then
	local function poly(p) local t = {} for i, q in p do t[i] = { q.X, q.Z } end return t end
	for _, p in Z.plates do table.insert(out.plates, { at = p.at, poly = poly(p.poly) }) end
	for _, p in Z.fills do table.insert(out.fills, { at = p.at, poly = poly(p.poly) }) end
	for _, c in Z.cuts do table.insert(out.cuts, c) end
	for _, c in Z.circles do table.insert(out.circles, { key = c.key, centre = v(c.centre), R = c.R, w = c.w, island = c.island }) end
	for _, p in Z.pads do table.insert(out.pads, { name = p.name, at = v(p.at), r = p.r }) end
end
fs.writeFile(outPath, serde.encode("json", out, false))
print(("%d chains, %d sidewalk rects, %d plates, %d fills, %d cuts -> %s"):format(#out.chains, #out.walks, #out.plates, #out.fills, #out.cuts, outPath))
