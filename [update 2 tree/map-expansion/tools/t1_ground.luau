--!nocheck
-- Contract T1 (tunnels, plan only), offline (Lune), read only: the layouts' own ground (W.height: what the district /
-- region builders write as terrain) at the points the design asks for.
--   lune run tools/t1_ground.luau <in.json> <out.json>
-- in.json  = { "sets": [ { "id": "...", "region": "main", "pts": [[x, z], ...] }, ... ] }
-- out.json = { "<id>": [[h, "Material"], ...], ... }   (h = nil -> -999 when W.height has no answer)
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local L = require("./x_lib")
local inp, out = process.args[1], process.args[2]
assert(inp and out, "lune run t1_ground.luau <in.json> <out.json>")
local req = serde.decode("json", fs.readFile(inp))
local layouts = {}
local res = {}
for _, set in req.sets do
	local W = layouts[set.region]
	if not W then
		W = L.load(set.region)
		layouts[set.region] = W
	end
	local hs = {}
	for i, p in set.pts do
		local ok, h, m = pcall(W.height, p[1], p[2])
		hs[i] = { if ok and type(h) == "number" then math.floor(h * 100 + 0.5) / 100 else -999, if ok and m then tostring(m) else "" }
	end
	res[set.id] = hs
	print(("%s: %d points (%s)"):format(set.id, #hs, set.region))
end
fs.writeFile(out, serde.encode("json", res))
print("written " .. out)
