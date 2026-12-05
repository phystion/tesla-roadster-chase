--!nocheck
-- check/s4b_diet_check.luau (contract S4b, 2026-11-25; Lune, offline): THE PART DIET'S PROOF before Studio. The real
-- 78_citykit.lua (mode "lib") in contract H1's fake world (tools/h1_env.luau: the kit's own Prefab rebuilt from its dump)
-- plans and BUILDS each kit building of build/s4_diet.lua's fixed order twice: as it stands today (its spec with the
-- district's cap, tools/z5_data/gen.json `maxParts`: what 72_district_H.lua laid) and as the diet lays it (the same spec
-- WITHOUT maxParts: the kit's own cap, Kit.cap), and holds:
--   * today's plan has the parts the place measured (stage_readback/S4b_measure.lua's `Parts`), its plan / roof / style
--     are the attributes the place carries (KitPlan, KitRoof, KitStyle): the offline kit is the place's kit;
--   * at the kit's own cap: the same plan, roof, style, size, seed and door height (no attribute other builders read
--     changes but Parts), fewer parts, and THE SAME SOLID CORES (every Core piece: its size and its middle within 0.001,
--     its CanCollide / CanQuery on): the ride faces (attribute RideFaces, measured off the cores) and every collision
--     stay as they are; no light, no script.
-- Prints a row per building (today's parts, the diet's, freed) and writes check/s4b_diet_check.json (s4b_budget.py reads it).
--   lune run check/s4b_diet_check.luau
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local luau = require("@lune/luau")
local MX = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/[update 2 tree/map-expansion/"
local HERE = MX .. "fixes/stage_halo_robbery/check/"
local E = luau.load(fs.readFile(MX .. "tools/h1_env.luau"), { debugName = "h1_env" })()
local world = E.world({ scramble = true })
local Kit = E.kit(world)
Kit.prepare()

-- the order the diet takes them in (build/s4_diet.lua ORDER: the design's six, then its "next ones" by parts freed)
local ORDER = { "H17", "H11", "H54", "H58", "H16", "H65", "H66", "H05", "H62", "H15", "H69", "H73" }
-- what the place measured on 2026-11-25 (stage_readback/S4b_measure.lua: Parts, KitPlan, KitRoof, KitStyle)
local MEASURED = {
	H17 = { 185, "notch", "flat", "D" }, H11 = { 186, "notch", "terrace", "D" }, H54 = { 166, "notch", "flat", "D" },
	H58 = { 165, "setback", "flat", "D" }, H16 = { 188, "setback", "terrace", "D" }, H65 = { 136, "notch", "flat", "C" },
	H66 = { 165, "setback", "terrace", "C" }, H05 = { 174, "setback", "flat", "C" }, H62 = { 136, "box", "terrace", "C" },
	H15 = { 145, "notch", "flat", "D" }, H69 = { 159, "setback", "flat", "C" }, H73 = { 131, "setback", "terrace", "D" },
}
local G = serde.decode("json", fs.readFile(MX .. "tools/z5_data/gen.json"))
local byId = {}
for _, b in G.buildings do byId[b.id] = b end

local fails, checks = {}, 0
local function ok(c, msg)
	checks += 1
	if not c then
		table.insert(fails, msg)
		print("  FAIL " .. msg)
	end
end

local function cores(m)
	local out = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Core" then
			table.insert(out, { size = d.Size, pos = d.CFrame.Position, collide = d.CanCollide, query = d.CanQuery })
		end
	end
	table.sort(out, function(a, b)
		if math.abs(a.pos.X - b.pos.X) > 1e-6 then return a.pos.X < b.pos.X end
		if math.abs(a.pos.Z - b.pos.Z) > 1e-6 then return a.pos.Z < b.pos.Z end
		return a.pos.Y < b.pos.Y
	end)
	return out
end
local function counts(m)
	local parts, lights, scripts = 0, 0, 0
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then parts += 1
		elseif d.ClassName == "PointLight" or d.ClassName == "SpotLight" or d.ClassName == "SurfaceLight" then lights += 1
		elseif d.ClassName == "Script" or d.ClassName == "LocalScript" or d.ClassName == "ModuleScript" then scripts += 1 end
	end
	return parts, lights, scripts
end

local rows, freedSix, freedAll = {}, 0, 0
print("THE DIET, offline (the real kit, H1's fake world): today -> at the kit's own cap")
for k, id in ORDER do
	local b = byId[id]
	ok(b ~= nil and b.kind == "Kit", id .. ": not a kit building of gen.json")
	if not b then continue end
	local spec = { name = b.id, look = "halo", w = b.w, d = b.d, storeys = b.storeys, seed = b.seed, scale = 1, maxParts = b.maxParts }
	local spec0 = table.clone(spec)
	spec0.maxParts = nil
	local m1, i1 = Kit.build(spec)
	local m0, i0 = Kit.build(spec0)
	local p1, l1, s1 = counts(m1)
	local p0, l0, s0 = counts(m0)
	local M = MEASURED[id]
	ok(p1 == M[1], string.format("%s: today's plan has %d parts, the place measured %d", id, p1, M[1]))
	ok(i1.plan == M[2] and i1.roof == M[3] and i1.style == M[4], string.format("%s: today's plan %s / %s / %s, the place's attributes %s / %s / %s", id, i1.plan, i1.roof, i1.style, M[2], M[3], M[4]))
	ok(i0.plan == i1.plan and i0.roof == i1.roof and i0.style == i1.style, string.format("%s: at the kit's own cap the plan / roof / style become %s / %s / %s", id, i0.plan, i0.roof, i0.style))
	ok(m0:GetAttribute("KitSeed") == m1:GetAttribute("KitSeed") and m0:GetAttribute("KitSize") == m1:GetAttribute("KitSize") and m0:GetAttribute("DoorHeight") == m1:GetAttribute("DoorHeight")
		and m0:GetAttribute("CityKit") == m1:GetAttribute("CityKit"), id .. ": a kit attribute other than Parts differs at the kit's own cap")
	ok(p0 < p1, string.format("%s: the kit's own cap does not take parts (%d -> %d)", id, p1, p0))
	ok(m0:GetAttribute("Parts") == p0, id .. ": the built model's Parts attribute is not its part count")
	ok(l0 == 0 and s0 == 0 and l1 == 0 and s1 == 0, id .. ": a light or a script in a kit building")
	local c1, c0 = cores(m1), cores(m0)
	local same = #c1 == #c0 and #c1 > 0
	local worst = 0
	if same then
		for j = 1, #c1 do
			local a, z = c1[j], c0[j]
			local dd = math.max((a.size - z.size).Magnitude, (a.pos - z.pos).Magnitude)
			worst = math.max(worst, dd)
			if dd > 1e-3 or not z.collide or not z.query then same = false end
		end
	end
	ok(same, string.format("%s: the solid cores differ at the kit's own cap (%d against %d, worst %.4f)", id, #c0, #c1, worst))
	local freed = p1 - p0
	freedAll += freed
	if k <= 6 then freedSix += freed end
	print(string.format("  %2d %-4s %-7s %-8s %s  today %3d (cap %3d) -> %3d at the kit's own cap %3d: frees %3d; cores %d, same %s",
		k, id, i1.plan, i1.roof, i1.style, p1, b.maxParts, p0, Kit.cap(spec0), freed, #c0, tostring(same)))
	table.insert(rows, { id = id, x = b.x, z = b.z, today = p1, diet = p0, freed = freed, cap = Kit.cap(spec0), plan = i1.plan, roof = i1.roof, style = i1.style, cores = #c0, same = same })
end
print(string.format("the six (the design's): %d parts freed; all twelve of the order: %d", freedSix, freedAll))
print(string.format("RESULT: %d checks, %d failed", checks, #fails))
fs.writeFile(HERE .. "s4b_diet_check.json", serde.encode("json", { rows = rows, freedSix = freedSix, freedAll = freedAll, checks = checks, fails = fails }))
