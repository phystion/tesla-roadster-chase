--!nocheck
-- tools/h1_one.luau (contract H1): one kit plan's parts by what they are (offline, the planner alone), for the budget
-- work: every module by its role and band, every part-built piece by name.
--   lune run tools/h1_one.luau [look] [w] [d] [storeys] [maxParts] [seed]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local MX = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/[update 2 tree/map-expansion/"
local Kit = luau.load(fs.readFile(MX .. "78_citykit.lua"), { debugName = "78_citykit.lua" })(nil, "lib")
local a = process.args
local spec = { name = "One", look = a[1] or "alpine", w = tonumber(a[2]) or 82.5, d = tonumber(a[3]) or 37.5, storeys = tonumber(a[4]) or 2,
	maxParts = tonumber(a[5]), seed = tonumber(a[6]) or 7 }
local P = Kit.plan(spec)
local by = {}
for _, e in P.mods do
	local k = e.band .. " " .. e.m
	by[k] = (by[k] or 0) + Kit.MODULES[e.m].parts
end
for _, p in P.pieces do
	local k = "piece " .. p.name
	by[k] = (by[k] or 0) + 1
end
local ks = {}
for k, v in by do table.insert(ks, { k, v }) end
table.sort(ks, function(x, y) return x[2] > y[2] end)
print(("%s %gx%g %d st: %d parts (cap %d, lean %d, plan %s, roof %s, style %s)"):format(spec.look, spec.w, spec.d, spec.storeys, P.parts, P.cap, P.lean, P.planKind, P.roofKind, P.style))
for _, kv in ks do print(("  %4d  %s"):format(kv[2], kv[1])) end
