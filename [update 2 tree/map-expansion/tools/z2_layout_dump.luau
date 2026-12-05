--!nocheck
-- lune run tools/z2_layout_dump.luau <layout file> <out file>: the layout's dump as text, one line a thing (dump.luau of contract L /
-- U1, for a file path; W.Z2 left out: it is the new block's own data)
local fs = require("@lune/fs")
local process = require("@lune/process")
local L = require("./z2_lib")
local path, outPath = process.args[1], process.args[2]
local t0 = os.clock()
local W = L.loadFile(path, "main", {})
local out = {}
local function say(s) table.insert(out, s) end
local total, nodes, seen = 0, 0, {}
for _, ch in W.Chains do
	assert(#ch.pts == #ch.nodes, ch.name .. ": pts / nodes")
	total += L.flatLen(ch.pts)
	for i, n in ch.nodes do
		if not (W.Existing and W.Existing[n]) and not seen[n] then
			seen[n] = ch.pts[i]
			nodes += 1
		elseif seen[n] then
			local a, b = seen[n], ch.pts[i]
			assert(math.abs(a.X - b.X) < 0.01 and math.abs(a.Z - b.Z) < 0.01 and math.abs(a.Y - b.Y) < 0.01, "node " .. n .. " stands at two places")
		end
	end
	local keys = {}
	for k in ch do
		if k ~= "pts" and k ~= "nodes" and k ~= "name" then table.insert(keys, k) end
	end
	table.sort(keys)
	local opts = {}
	for _, k in keys do table.insert(opts, k .. "=" .. L.show(ch[k])) end
	say(("chain %s | %s"):format(ch.name, table.concat(opts, " ")))
	for i, n in ch.nodes do say(("  %s node %s %s"):format(ch.name, n, L.show(ch.pts[i]))) end
end
for _, s in W.Slips or {} do say("slip " .. L.show(s)) end
for _, s in W.Signals or {} do say("signal " .. s) end
local ex = {}
for n in W.Existing or {} do table.insert(ex, n) end
table.sort(ex)
for _, n in ex do say("existing " .. n) end
for i, g in W.Grids or {} do say(("grid %d %s"):format(i, L.show(g))) end
for i, b in W.Beds or {} do
	local t = {}
	for k, v in b do
		if k ~= "pts" then table.insert(t, k .. "=" .. L.show(v)) end
	end
	table.sort(t)
	say(("bed %d %s pts=%d first=%s last=%s"):format(i, table.concat(t, " "), #b.pts, L.show(b.pts[1]), L.show(b.pts[#b.pts])))
end
for _, k in { "Border", "Bounds", "OldBounds", "OldWalls", "Slabs", "Spots", "Land", "Island", "Records", "net", "TrafficCap", "EndWalls", "PaintOut", "Tunnels", "Profiles", "Old", "Seam", "Map" } do
	if W[k] ~= nil then say(k .. " " .. L.show(W[k])) end
end
for _, k in { "Reshape", "ReshapeHalo", "ReshapeTrim" } do
	if W[k] then
		local t = {}
		for _, tile in W[k].tiles do table.insert(t, ("%d,%d,%d,%d"):format(tile.x0, tile.x1, tile.z0, tile.z1)) end
		say(("%s clearTo=%s tiles=%d %s"):format(k, tostring(W[k].clearTo), #W[k].tiles, table.concat(t, ";")))
	end
end
print(("%s: loaded in %.2f s: %d chains, %.0f studs (flat), %d new nodes, %d slip rows, %d junctions with lights; %d lines")
	:format(path, os.clock() - t0, #W.Chains, total, nodes, #(W.Slips or {}), #(W.Signals or {}), #out))
fs.writeFile(outPath, table.concat(out, "\n") .. "\n")
