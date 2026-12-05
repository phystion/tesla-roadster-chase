--!nocheck
-- tools/z1c_kit.luau (contract Z1c, 2026-11-23): the city kit's OWN plan (78_citykit.lua, mode "lib", pure: Kit.plan)
-- for a list of building specs, offline. For each spec: its parts (what Kit.build lays and Kit.estimate says), its cap,
-- its lean step, its plan kind, its door's height at its scale and its whole extent at scale 1 (Kit.extent: eaves,
-- cornices, balconies, signs, fire escapes), so the Z1c design fits every kit building in its lot by its real outline.
--   lune run tools/z1c_kit.luau <specs.json> <out.json>
-- specs.json: [ { name, look, w, d, storeys, seed, scale, maxParts? }, ... ]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local serde = require("@lune/serde")
local process = require("@lune/process")
local MX = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/[update 2 tree/map-expansion/"
local Kit = luau.load(fs.readFile(MX .. "78_citykit.lua"), { debugName = "78_citykit.lua" })(nil, "lib")
local specs = serde.decode("json", fs.readFile(process.args[1]))
local out = {}
for _, s in specs do
	local P = Kit.plan(s)
	local e = Kit.extent(P)
	table.insert(out, { name = s.name, parts = P.parts, cap = P.cap, lean = P.lean, plan = P.planKind, roof = P.roofKind, style = P.style,
		door = P.door * (s.scale or 1), extent = e, w = P.spec.w, d = P.spec.d, storeys = P.spec.storeys, seed = P.spec.seed })
end
fs.writeFile(process.args[2], serde.encode("json", out, false))
print(("kit plans: %d"):format(#out))
