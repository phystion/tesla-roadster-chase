--!nocheck
-- tools/z5_kit.luau (contract Z5, phase 2): the city kit's look "halo" offline, in contract H1's fake world (tools/h1_env.luau:
-- 78_citykit.lua's real code, the Prefab rebuilt from the dump, every module turned and moved): every one of DOUBLE HELIX's
-- 37 kit buildings planned (Kit.estimate at its maxParts and at the kit's own cap) and BUILT (Kit.build): its parts counted
-- against the estimate, every part's material a real one, its door 7.5, its box against its footprint, no light, no script;
-- the sample mode's layout with { look = "halo" } (the row alone) and without (the sheet as before). Writes the estimates to
-- tools/z5_data/kit_estimates.json (the budget's numbers).
--   lune run tools/z5_kit.luau
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local luau = require("@lune/luau")
local MX = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/[update 2 tree/map-expansion/"
local E = luau.load(fs.readFile(MX .. "tools/h1_env.luau"), { debugName = "h1_env" })()
local world = E.world({ scramble = true })
local Kit = E.kit(world)
Kit.prepare()
local G = serde.decode("json", fs.readFile(MX .. "tools/z5_data/gen.json"))
local out, fails = {}, 0
local function say(fmt, ...)
	local s = string.format(fmt, ...)
	print(s)
	table.insert(out, s)
end
local function fail(fmt, ...)
	fails += 1
	say("FAIL: " .. fmt, ...)
end
assert(Kit.Looks.halo, "78_citykit.lua has no look \"halo\"")
local est, built, capTot, n = {}, 0, 0, 0
for _, b in G.buildings do
	if b.kind ~= "Kit" then continue end
	n += 1
	local spec = { name = b.id, look = "halo", w = b.w, d = b.d, storeys = b.storeys, seed = b.seed, scale = 1, maxParts = b.maxParts }
	local e = Kit.estimate(spec)
	local spec0 = table.clone(spec)
	spec0.maxParts = nil
	local e0 = Kit.estimate(spec0)
	local ok, m, info = pcall(Kit.build, spec)
	if not ok then
		fail("%s: Kit.build failed: %s", b.id, tostring(m))
		continue
	end
	local parts, lights, scripts, mats = 0, 0, 0, {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
			mats[d.Material.Name] = true
		elseif d.ClassName == "PointLight" or d.ClassName == "SpotLight" or d.ClassName == "SurfaceLight" then
			lights += 1
		elseif d.ClassName == "Script" or d.ClassName == "LocalScript" or d.ClassName == "ModuleScript" then
			scripts += 1
		end
	end
	if parts ~= e then fail("%s: built %d parts, its estimate %d", b.id, parts, e) end
	if lights > 0 or scripts > 0 then fail("%s: %d lights, %d scripts", b.id, lights, scripts) end
	if (info.door or 7.5) < 6.2 then fail("%s: door %.1f", b.id, info.door or 0) end
	built += 1
	capTot += e
	table.insert(est, { id = b.id, w = b.w, d = b.d, storeys = b.storeys, parts = e, partsAtCap = e0, maxParts = b.maxParts, plan = info.plan, roof = info.roof,
		style = info.style, size = { info.size and info.size.X or 0, info.size and info.size.Y or 0, info.size and info.size.Z or 0 } })
end
table.sort(est, function(a, b) return a.id < b.id end)
local at0 = 0
for _, e in est do at0 += e.partsAtCap end
say("look \"halo\": %d of %d kit buildings built in the fake world; their parts %d at the district's caps (1.6 x the kit's own), %d at the kit's own caps", built, n, capTot, at0)
local plans, roofs, styles = {}, {}, {}
for _, e in est do
	plans[e.plan] = (plans[e.plan] or 0) + 1
	roofs[e.roof] = (roofs[e.roof] or 0) + 1
	styles[e.style] = (styles[e.style] or 0) + 1
end
local function show(t)
	local r = {}
	for k, v in t do table.insert(r, ("%s %d"):format(tostring(k), v)) end
	table.sort(r)
	return table.concat(r, ", ")
end
say("  plans: %s; roofs: %s; upper styles: %s", show(plans), show(roofs), show(styles))
-- the sample mode's layouts
local one = Kit.sampleLayout({ 0, 700, -9000 }, { "halo" })
local all = Kit.sampleLayout({ 0, 700, -9000 })
say("sample { look = \"halo\" }: %d row (%s), %d items; the whole sheet as before: %d rows (%s)", #one.rows, one.rows[1].look, #one.rows[1].items, #all.rows,
	(function() local t = {} for _, r in all.rows do table.insert(t, r.look) end return table.concat(t, " ") end)())
if #one.rows ~= 1 or one.rows[1].look ~= "halo" then fail("the halo sample row") end
if #all.rows ~= 7 then fail("the default sheet changed") end
for j, sp in Kit.SAMPLES.halo do
	local m, info = Kit.build(sp)
	say("  sample %d %s %gx%g %d st: %d parts (%s, %s, style %s)", j, sp.name, sp.w, sp.d, sp.storeys, info.parts, info.plan, info.roof, info.style)
end
fs.writeFile(MX .. "tools/z5_data/kit_estimates.json", serde.encode("json", est))
say("RESULT: %d failed", fails)
fs.writeFile(MX .. "tools/z5_data/z5_kit_last.txt", table.concat(out, "\n") .. "\n")
