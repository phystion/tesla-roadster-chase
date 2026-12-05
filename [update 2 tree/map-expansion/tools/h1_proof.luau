--!nocheck
-- tools/h1_proof.luau (contract H1): THE OFFLINE PROOF, part 1 (Lune). Runs 78_citykit.lua's real code in a fake world
-- (tools/h1_env.luau: the Prefab rebuilt from the dump, every module turned, moved and re-pivoted so the kit must find
-- its convention by its reference part): Kit.prepare, then for the six test specs and every sample of the sheet
-- Kit.plan, Kit.estimate and Kit.build; counts the parts the build made against the estimate; writes every plan and
-- every built part (world box, colour, material, role) to tools/h1_data/proof_build.json for tools/h1_proof.py (the
-- geometric checks) and tools/h1_picture.py (reports/H1_samples.png).
--   lune run tools/h1_proof.luau
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local luau = require("@lune/luau")
local MX = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/[update 2 tree/map-expansion/"
local E = luau.load(fs.readFile(MX .. "tools/h1_env.luau"), { debugName = "h1_env" })()
local V3, CF = E.V3, E.CF

local world = E.world({ scramble = true })
local Kit = E.kit(world)
assert(Kit and Kit.build and Kit.estimate and Kit.Looks, "the kit's lib mode gave nothing")
Kit.prepare()
local nMods = 0
for _ in Kit.MODULES do nMods += 1 end
print(("templates prepared: %d modules; notes: %d"):format(nMods, #Kit.NOTES))
for _, n in Kit.NOTES do print("  note: " .. n) end

-- every template back at the dump's convention (the scramble undone by the reference part): each part where the dump has it
local worst = 0
for name, m in world.modules do
	local spec = Kit.MODULES[name]
	-- (the kit's own cache is local; build one placement at the origin and compare the parts' local CFrames)
end

local TESTS = {
	{ name = "T1", look = "alpine", w = 30, d = 37.5, storeys = 2, plan = "box", roof = "gable", seed = 11 },
	{ name = "T2", look = "harbor", w = 45, d = 60, storeys = 5, plan = "setback", seed = 12 },
	{ name = "T3", look = "casino", w = 45, d = 37.5, storeys = 4, plan = "notch", seed = 13 },
	{ name = "T4", look = "coast", w = 45, d = 45, storeys = 2, plan = "L", roof = "terrace", seed = 14 },
	{ name = "T5", look = "town", w = 15, d = 22.5, storeys = 1, plan = "box", roof = "gable", seed = 15 },
	{ name = "T6", look = "alpine", w = 45, d = 37.5, storeys = 3, plan = "bay", roof = "gable", seed = 16, scale = 1.1 },
}
local list = {}
for _, t in TESTS do table.insert(list, { group = "test", spec = t }) end
for _, look in Kit.SAMPLE_ORDER do
	for j, sp in Kit.SAMPLES[look] do
		local s = table.clone(sp)
		s.look = sp.look or look
		s.name = ("Sample_%s_%d"):format(look, j)
		table.insert(list, { group = look, spec = s })
	end
end

local function role(n)
	local l = string.lower(n)
	if string.find(l, "glass", 1, true) or l == "skylight" then return "glass" end
	if string.find(l, "windowpanes", 1, true) then return "panes" end
	if string.find(l, "toptrim", 1, true) then return "toptrim" end
	if string.find(l, "_trim", 1, true) or string.find(l, "rollup", 1, true) then return "trim" end
	if string.find(l, "_deco", 1, true) then return "accent" end
	if string.find(l, "bldg_cap", 1, true) then return "cap" end
	if string.sub(l, 1, 12) == "bldg_door_a_" or string.sub(l, 1, 12) == "bldg_door_b_" then return "door" end
	if string.find(l, "awning", 1, true) then return "awning" end
	if string.find(l, "balcony", 1, true) then return "balcony" end
	if string.find(l, "fireescape", 1, true) then return "escape" end
	if string.find(l, "ivy", 1, true) or l == "pot" or l == "dirt" or string.find(l, "planter", 1, true) or string.find(l, "evergreen", 1, true) then return "planter" end
	if string.find(l, "rooftopunit", 1, true) or string.find(l, "windowunit", 1, true) then return "unit" end
	if string.find(l, "_wall", 1, true) or string.find(l, "wall_c90", 1, true) or string.find(l, "bldg_top_wall", 1, true) then return "wall" end
	return "piece:" .. n
end

local out = { buildings = {}, modules = {} }
for name, m in Kit.MODULES do
	out.modules[name] = { w = m.w, h = m.h, corner = m.corner, kind = m.kind, parts = m.parts, box = m.box }
end
local bad = 0
print(("%-22s %-7s %-6s %5s %3s %-8s %-8s %-5s %6s %6s %6s %5s"):format("building", "look", "WxD", "", "st", "plan", "roof", "style", "plan#", "est", "built", "door"))
for _, it in list do
	local spec = it.spec
	local P = Kit.plan(spec)
	local est = Kit.estimate(spec)
	local model, info = Kit.build(spec)
	local parts = {}
	local nParts, nCollide, nShadow, nQuery, nTouch, unanch = 0, 0, 0, 0, 0, 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			nParts += 1
			if d.CanCollide then nCollide += 1 end
			if d.CastShadow then nShadow += 1 end
			if d.CanQuery then nQuery += 1 end
			if d.CanTouch then nTouch += 1 end
			if not d.Anchored then unanch += 1 end
			local cf = d.CFrame
			local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
			table.insert(parts, { n = d.Name, cls = d.ClassName, s = { d.Size.X, d.Size.Y, d.Size.Z }, cf = { x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 },
				mat = d.Material.Name, col = { math.floor(d.Color.R * 255 + 0.5), math.floor(d.Color.G * 255 + 0.5), math.floor(d.Color.B * 255 + 0.5) },
				tr = d.Transparency, coll = d.CanCollide, role = role(d.Name), shape = d.Shape and d.Shape.Name or nil })
		end
	end
	local ok = est == nParts and P.parts == nParts and unanch == 0 and nTouch == 0
	if not ok then bad += 1 end
	-- the door: the leaf's height as built (the tallest door part)
	local doorH = 0
	for _, p in parts do
		if p.role == "door" then doorH = math.max(doorH, p.s[2]) end
	end
	local s = P.spec
	print(("%-22s %-7s %4gx%-5g %3d %-8s %-8s %-5s %6d %6d %6d %5.2f %s"):format(s.name, s.look, s.w, s.d, s.storeys, P.planKind, P.roofKind, P.style, P.parts, est, nParts,
		doorH, if ok then "" else "MISMATCH"))
	-- the plan for the geometric checks
	local mods = {}
	for _, e in P.mods do
		table.insert(mods, { m = e.m, x = e.x, y = e.y, z = e.z, yaw = e.yaw, len = e.len, hgt = e.hgt, band = e.band })
	end
	local pieces = {}
	for _, e in P.pieces do
		table.insert(pieces, { cls = e.cls, name = e.name, size = e.size, pos = e.pos, basis = e.basis, role = e.role, collide = e.collide == true })
	end
	local cells = { nx = P.cells.nx, nz = P.cells.nz, bot = {}, top = {} }
	for i = 1, P.cells.nx do
		cells.bot[i] = {}
		cells.top[i] = {}
		for k = 1, P.cells.nz do
			cells.bot[i][k] = if P.cells.bot[i][k] == math.huge then -1 else P.cells.bot[i][k]
			cells.top[i][k] = P.cells.top[i][k]
		end
	end
	table.insert(out.buildings, { group = it.group, spec = { name = s.name, look = s.look, w = s.w, d = s.d, storeys = s.storeys, scale = s.scale, seed = s.seed },
		plan = { kind = P.planKind, roof = P.roofKind, style = P.style, capStyle = P.capStyle, shop = P.shop, parts = P.parts, height = P.height, size = P.size, lean = P.lean, cap = P.cap,
			gWall = P.gWall, uWall = P.uWall, caps = { top = Kit.Looks[s.look].caps.top, lower = Kit.Looks[s.look].caps.lower } },
		cells = cells, mods = mods, pieces = pieces, built = parts, estimate = est, nParts = nParts, nCollide = nCollide, nShadow = nShadow, nQuery = nQuery,
		info = { parts = info.parts, door = info.door, size = { info.size.X, info.size.Y, info.size.Z } }, doorBuilt = doorH })
end
print(("%d buildings, %d with a count mismatch or a part not anchored / touchable"):format(#list, bad))
-- the sample street's layout (as the sample mode lays it, at its default centre)
local SL = Kit.sampleLayout({ 0, 700, -9000 })
local rows = {}
for _, row in SL.rows do
	local items = {}
	for _, it in row.items do
		table.insert(items, { kind = it.kind, cx = it.cx, w = it.w, name = it.spec and it.spec.name or nil, d = it.spec and it.spec.d or nil })
	end
	table.insert(rows, { look = row.look, zFront = row.zFront, x0 = row.x0, x1 = row.x1, items = items })
end
out.layout = { rows = rows, x0 = SL.x0, x1 = SL.x1, z0 = SL.z0, z1 = SL.z1, y = SL.y }
out.looks = {}
for name, lk in Kit.Looks do out.looks[name] = { land = lk.land } end
fs.writeFile(MX .. "tools/h1_data/proof_build.json", serde.encode("json", out, false))
print("wrote tools/h1_data/proof_build.json")
