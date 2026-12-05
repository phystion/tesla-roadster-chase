--!nocheck
-- tools/f4_proof.luau (contract F4): THE OFFLINE PROOF. Runs 76_scale_fix.lua's own pure planner (its mode "lib": the same
-- F.planFolder, F.planLot, F.kitFit that "dry" and "apply" run in the place) on the place's dump
-- (fixes/dump_building_scale.json, 1,902 buildings), with what the dump and the road network can show:
--   obstacles = every other building's box (all folders, Downtown and the side roads' places too) and the road network's
--   decks with their sidewalks (tools/f2_data/net.json: 526 chains + the exit / merge lanes; a street's sidewalk 12, a
--   boulevard's 14, Bowline's lanes 8, none on highways, slip lanes and the 28-wide side roads), the quest spots
--   (tools/x_dump/world.json) and 57_fill.lua's TAKEN lots;
--   rule 2's city-kit buildings (78_citykit.lua, contract H1: not written yet) counted by the coordinator's estimate, 60
--   parts for a two-storey building up to 30 x 37.5 (more with a longer wall and more storeys: KIT_EST below); the kit's
--   prefabs by the dump's prototypes;
--   THE BUDGET, a model: every dump building's parts in 64-stud cells, plus, per city, the parts the dump cannot see
--   (roads, sidewalks, props, trees, StructJ) as one figure: the HANDOVER's measured most within 1,024 less the dump
--   buildings' own most there; the towns and the stops: the median of the cities' figures.
--   NOT seen offline (the place's "dry" sees them): the real sidewalk and paving parts, trees, props, signs, stunt pieces,
--   the shore, the real part counts round each lot, StructJ (one folder down: the dump has none), Highstep (built after
--   the dump: 76 of FillEW's buildings went with it).
-- Then every replacement is checked: a kit building on the kit's grid (each side 2 .. 8 cells of 7.5, x0.9 .. 1.1, storeys
-- 1 .. 6, a known look) and inside its lot; the counts by folder, the parts before and after, the most within 1,024.
--   lune run tools/f4_proof.luau            (writes tools/f4_data/proof.json for tools/f4_plan.py, prints the counts)
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local luau = require("@lune/luau")
local MX = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/[update 2 tree/map-expansion/"

local F = luau.load(fs.readFile(MX .. "76_scale_fix.lua"), { debugName = "76_scale_fix.lua" })(nil, "lib")
assert(type(F) == "table" and F.planFolder and F.kitFit, "76_scale_fix.lua's lib mode gave nothing")

local dump = serde.decode("json", fs.readFile(MX .. "fixes/dump_building_scale.json"))
local net = serde.decode("json", fs.readFile(MX .. "tools/f2_data/net.json"))
local world = serde.decode("json", fs.readFile(MX .. "tools/x_dump/world.json"))

-- the TAKEN lots, read from 57_fill.lua as the builder reads them, and Cloud Nine's store
local TAKEN = {}
do
	local src = fs.readFile(MX .. "57_fill.lua")
	local body = string.match(src, "local TAKEN = {(.-)\n}")
	for q in string.gmatch(body or "", "{%s*(%-?[%d%.]+%s*,%s*%-?[%d%.]+%s*,%s*%-?[%d%.]+%s*,%s*%-?[%d%.]+)%s*}") do
		local t = {}
		for v in string.gmatch(q, "%-?[%d%.]+") do table.insert(t, tonumber(v)) end
		table.insert(TAKEN, t)
	end
	table.insert(TAKEN, { 1927.3, 1960, 4674.4, 4705.6 })
end
local SPOTS = {}
for name, p in world.places.spots do table.insert(SPOTS, { name = name, x = p[1], z = p[3] }) end

-- the dump's buildings as footprints (the box's middle, its yaw: CFrame.Angles(0, yaw, 0), RightVector (cos, -sin))
local function rectOf(b)
	local r = math.rad(b.yaw)
	return F.rect(b.x, b.z, math.cos(r), -math.sin(r), b.sx / 2, b.sz / 2)
end
local function kindOf(b)
	if b.kind == "Pack" or b.kind == "Prefab" then return b.kind end
	local s = b.scale
	if s > 0 and math.abs(b.sx / s - 61.7) < 3 and math.abs(b.sz / s - 74.5) < 4 and math.abs(b.sy / s - 15.6) < 3 then return "House" end
	return nil
end
local FIX = { FillJ = true, FillC = true, FillTW = true, FillTE = true, FillTN = true, FillNH = true, FillEW = true, FillEE = true, FillSK = true, StructNH = true,
	DistrictNH = true, Stopsmain = true }
local function folderOf(b)
	return (string.split(b.f, "/"))[1]
end

-- a grid over every building's box and every deck segment
local CELL = 128
local grid = {}
local function cellKey(i, k)
	return i * 100000 + k
end
local function addTo(x0, z0, x1, z1, o)
	for i = math.floor(x0 / CELL), math.floor(x1 / CELL) do
		for k = math.floor(z0 / CELL), math.floor(z1 / CELL) do
			local key = cellKey(i, k)
			grid[key] = grid[key] or {}
			table.insert(grid[key], o)
		end
	end
end
local function polyBox(poly)
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, p in poly do
		x0, x1, z0, z1 = math.min(x0, p[1]), math.max(x1, p[1]), math.min(z0, p[2]), math.max(z1, p[2])
	end
	return x0, x1, z0, z1
end
local function near(env)
	local x0, x1, z0, z1 = polyBox(F.poly(env))
	local seen, outl = {}, {}
	for i = math.floor(x0 / CELL), math.floor(x1 / CELL) do
		for k = math.floor(z0 / CELL), math.floor(z1 / CELL) do
			for _, o in grid[cellKey(i, k)] or {} do
				if not seen[o] then
					seen[o] = true
					table.insert(outl, o)
				end
			end
		end
	end
	return outl
end
for _, b in dump.buildings do
	local o = { poly = F.poly(rectOf(b)), cls = "building", ylo = b.y0, yhi = b.y0 + b.sy, name = b.n, dumpRow = b }
	local x0, x1, z0, z1 = polyBox(o.poly)
	addTo(x0, z0, x1, z1, o)
end
local nRoad = 0
local function addSeg(ax, az, bx, bz, w, kind)
	local walk = 0
	if kind ~= "highway" and kind ~= "slip" and kind ~= "dirt" then
		-- (the layouts' WALK = { wide = 14, narrow = 12 }; Bowline's lanes 8: tools/z1b_blocks.py)
		if w >= 50 then walk = 14 elseif w == 36 or w == 40 or w == 32 or w == 30 then walk = 12 elseif w == 24 then walk = 8 end
	end
	local dx, dz = bx - ax, bz - az
	local len = math.sqrt(dx * dx + dz * dz)
	if len < 0.01 then return end
	local ux, uz = dx / len, dz / len
	local half = w / 2 + (if kind == "highway" then 2 else 0)
	local o = { poly = F.poly(F.rect((ax + bx) / 2, (az + bz) / 2, ux, uz, len / 2 + 0.01, half)), cls = "road", ylo = -1e9, yhi = 1e9, name = kind .. " deck" }
	local x0, x1, z0, z1 = polyBox(o.poly)
	addTo(x0, z0, x1, z1, o)
	if walk > 0 then
		local ow = { poly = F.poly(F.rect((ax + bx) / 2, (az + bz) / 2, ux, uz, len / 2 + walk, w / 2 + walk)), cls = "walk", ylo = -1e9, yhi = 1e9,
			name = "sidewalk (offline: deck + " .. walk .. ")" }
		x0, x1, z0, z1 = polyBox(ow.poly)
		addTo(x0, z0, x1, z1, ow)
	end
	nRoad += 1
end
for _, ch in net.chains do
	local w = ch.width or 36
	for i = 2, #ch.nodes do
		local a, b = net.nodes[ch.nodes[i - 1]], net.nodes[ch.nodes[i]]
		if a and b then addSeg(a[1], a[3], b[1], b[3], w, ch.kind) end
	end
end
for _, cv in net.curves do
	for i = 2, #cv.pts do
		local a, b = cv.pts[i - 1], cv.pts[i]
		addSeg(a[1], a[3], b[1], b[3], cv.width or 14, "slip")
	end
end

-- rule 2's fixed kinds: the towns' house (MXKit.House), the suburbs' houses (build/map/suburbs.lua's L.house: 26 .. 34 x
-- 22 .. 28 x 19, 7 parts; three sizes for the proof), the kit's small prefabs (the dump's prototypes)
local PROTO = {}
for _, p in dump.prototypes do PROTO[p.n] = p end
local FIXED_TOWN = {
	{ kind = "house", name = "House", w = PROTO.House.sx, d = PROTO.House.sz, h = PROTO.House.sy, parts = 268 },
	{ kind = "suburb", name = "Suburb1", w = 26.6, d = 22.6, h = 19, parts = 7 },
	{ kind = "suburb", name = "Suburb2", w = 30.6, d = 25.6, h = 19, parts = 7 },
	{ kind = "suburb", name = "Suburb3", w = 34.6, d = 28.6, h = 19, parts = 7 },
}
local FIXED_CITY = {}
for _, n in { "M", "G", "A", "B", "C", "E", "F" } do
	local p = PROTO[n]
	table.insert(FIXED_CITY, { kind = "prefab", name = n, w = p.sx, d = p.sz, h = p.sy, parts = p.parts, s0 = 0.9, s1 = 1.0 })
end

-- a city-kit building's parts offline: the coordinator's 60 for two storeys up to 30 x 37.5; a longer wall (its perimeter
-- over 135) and every storey more or less in proportion (0.5 + 0.25 a storey: one 45, two 60, four 90, six 120)
local function KIT_EST(spec)
	local per = 2 * (spec.w + spec.d)
	return math.floor(60 * math.max(1, per / 135) * (0.5 + 0.25 * spec.storeys) + 0.5)
end

-- THE BUDGET MODEL (64-stud cells; circles of 1,024 round each cell's middle)
local BC, R = 64, 1024
local cnt = {}
local function bkey(ix, iz)
	return (ix + 2000) * 4096 + (iz + 2000)
end
for _, b in dump.buildings do
	local k = bkey(math.floor(b.x / BC), math.floor(b.z / BC))
	cnt[k] = (cnt[k] or 0) + (b.parts or 0)
end
local disc = {}
do
	local rc = math.ceil(R / BC)
	for i = -rc, rc do
		for k = -rc, rc do
			if (i * BC) ^ 2 + (k * BC) ^ 2 <= R * R then table.insert(disc, { i, k }) end
		end
	end
end
local sums = {}
local function circle(ix, iz)
	local k = bkey(ix, iz)
	local s = sums[k]
	if s then return s end
	s = 0
	for _, o in disc do s += cnt[bkey(ix + o[1], iz + o[2])] or 0 end
	sums[k] = s
	return s
end
local function mostIn(x0, x1, z0, z1)
	local m = 0
	for ix = math.floor(x0 / BC), math.floor(x1 / BC) do
		for iz = math.floor(z0 / BC), math.floor(z1 / BC) do m = math.max(m, circle(ix, iz)) end
	end
	return m
end
-- each folder's area and its measured most (HANDOVER: Coral Key 10,393; Neon Harbor after Bowline 10,331; Jackpot City after
-- StructJ 9,126; Summit City 6,142 (the dump is from before Highstep); Cloud Nine 7,810)
local AREA, MEASURED = {}, { FillC = 10393, FillNH = 10331, StructNH = 10331, DistrictNH = 10331, FillJ = 9126, FillEW = 6142, FillEE = 6142, FillSK = 7810 }
for _, b in dump.buildings do
	local f = folderOf(b)
	if FIX[f] then
		local a = AREA[f] or { x0 = math.huge, x1 = -math.huge, z0 = math.huge, z1 = -math.huge }
		a.x0, a.x1, a.z0, a.z1 = math.min(a.x0, b.x), math.max(a.x1, b.x), math.min(a.z0, b.z), math.max(a.z1, b.z)
		AREA[f] = a
	end
end
local BACK = {}
local backs = {}
for f, m in MEASURED do
	local a = AREA[f]
	BACK[f] = math.max(0, m - mostIn(a.x0, a.x1, a.z0, a.z1))
	table.insert(backs, BACK[f])
end
table.sort(backs)
local MEDIAN = backs[math.floor(#backs / 2) + 1]
for _, f in { "FillTW", "FillTE", "FillTN", "Stopsmain" } do BACK[f] = MEDIAN end
local current = nil -- (the folder being planned)
local dens = {}
local function around(x, z, f)
	local cx, cz = math.floor(x / BC), math.floor(z / BC)
	for _, o in disc do
		if f(cx + o[1], cz + o[2]) == false then return false end
	end
	return true
end
function dens.canAdd(x, z, dp, _dl, cap)
	if dp <= 0 then return true end
	local back = BACK[current] or MEDIAN
	local limit = cap or F.BUDGET.parts
	return around(x, z, function(ix, iz)
		if circle(ix, iz) + back + dp > limit then return false end
		return nil
	end)
end
function dens.add(x, z, dp, _dl)
	local k = bkey(math.floor(x / BC), math.floor(z / BC))
	cnt[k] = (cnt[k] or 0) + dp
	around(x, z, function(ix, iz)
		local kk = bkey(ix, iz)
		if sums[kk] then sums[kk] += dp end
		return nil
	end)
end

local STYLE_OF = { Stopsmain = "stop" }
local W = {}
function W.obstacles(it, env, _y0, _y1)
	local list = {}
	for _, o in near(env) do
		if o.dumpRow ~= it.row then table.insert(list, o) end
	end
	return list
end
function W.extraOk(it, poly, r, inside)
	for _, t in TAKEN do
		local box = { { t[1] - 2, t[3] - 2 }, { t[2] + 2, t[3] - 2 }, { t[2] + 2, t[4] + 2 }, { t[1] - 2, t[4] + 2 } }
		if F.meet(poly, box, 0) then return false, "taken lot" end
	end
	if inside then return true, nil end
	for _, s in SPOTS do
		local d1 = F.pointDist(r, s.x, s.z)
		if d1 < F.SPOT_CLEAR then
			local d0 = F.pointDist(it.rect, s.x, s.z)
			if d1 < math.min(d0, F.SPOT_CLEAR) - 0.01 then return false, "spot " .. s.name end
		end
	end
	return true, nil
end
function W.fixed(_it, st)
	return if st.kind == "town" then FIXED_TOWN else FIXED_CITY
end
W.kitParts = KIT_EST
W.density = dens
W.yard = nil

-- RUN: every folder the builder fixes, in its order
local ORDER = { "FillJ", "FillTW", "FillTE", "FillTN", "Stopsmain", "FillC", "FillNH", "StructNH", "DistrictNH", "FillEW", "FillEE", "FillSK" }
local LOOKS = { town = true, coast = true, harbor = true, alpine = true, casino = true }
local byFolder = {}
for _, b in dump.buildings do
	local f = folderOf(b)
	if FIX[f] and kindOf(b) then
		byFolder[f] = byFolder[f] or {}
		local kind = kindOf(b)
		local style = b.style or STYLE_OF[f] or "town"
		if not F.STYLE[style] then style = "town" end
		local target = math.min(1, F.LEAST[kind])
		-- (every house in these folders is one the coordinator rescaled, 03:19Z: attribute HouseScaleWas in the place)
		if kind == "House" and F.KEEP_COORD_HOUSES then target = math.min(target, b.scale) end
		table.insert(byFolder[f], { name = b.f .. "." .. b.n, short = b.n, row = b, kind = kind, scale = b.scale, target = target,
			rect = rectOf(b), pivot = { x = b.x, z = b.z }, base = b.y0, h = b.sy, parts = b.parts or 30, lights = 0, style = style })
	end
end

local result = { folders = {}, buildings = {}, back = BACK }
local totals = { right = 0, scaled = 0, replaced = 0, out = 0 }
local probs, modulesN, kitN = {}, 0, 0
local byKind, storeysN, budgetFallback = {}, {}, 0
for _, f in ORDER do
	current = f
	local items = byFolder[f] or {}
	local a = AREA[f]
	local most0 = mostIn(a.x0, a.x1, a.z0, a.z1) + (BACK[f] or 0)
	F.planFolder(items, W)
	local most1 = mostIn(a.x0, a.x1, a.z0, a.z1) + (BACK[f] or 0)
	local t = { right = 0, scaled = 0, replaced = 0, out = 0, inPlace = 0, back = 0, along = 0, why = {}, kinds = {}, partsBefore = 0, partsAfter = 0 }
	for _, it in items do
		local act = it.act
		t[act.what] += 1
		totals[act.what] += 1
		t.partsBefore += it.parts
		local row = { f = f, n = it.short, what = act.what, x = it.rect.cx, z = it.rect.cz, ux = it.rect.ux, uz = it.rect.uz, hw = it.rect.hw, hd = it.rect.hd,
			h = it.h, scale = it.scale, target = it.target, kind = it.kind }
		if act.what == "right" then
			t.partsAfter += it.parts
		elseif act.what == "scaled" then
			t.partsAfter += it.parts
			if act.a == 0 and act.b == 0 then t.inPlace += 1 elseif act.a == 0 then t.back += 1 else t.along += 1 end
			row.new = { x = act.rect.cx, z = act.rect.cz, hw = act.rect.hw, hd = act.rect.hd, a = act.a, b = act.b, h = act.h }
		else
			local w = string.match(it.why or "?", "^(%S+)") or "?"
			t.why[w] = (t.why[w] or 0) + 1
			if string.find(tostring(it.why2), "budget", 1, true) then budgetFallback += 1 end
			if act.what == "replaced" then
				local names, mods = {}, {}
				for _, md in act.modules do
					table.insert(names, md.kind)
					modulesN += 1
					byKind[md.kind] = (byKind[md.kind] or 0) + 1
					t.partsAfter += md.parts or 0
					if not F.inside(F.poly(md.rect), it.rect, 0.01) then
						table.insert(probs, ("%s: %s %.1f x %.1f outside its lot"):format(it.name, md.kind, md.w, md.d))
					end
					if md.kind == "kit" then
						kitN += 1
						local sp = md.spec
						local k, j = sp.w / 7.5, sp.d / 7.5
						if k ~= math.floor(k) or j ~= math.floor(j) or k < 2 or k > 8 or j < 2 or j > 8 then
							table.insert(probs, ("%s: kit footprint %.2f x %.2f off the 7.5 grid (2 .. 8 cells)"):format(it.name, sp.w, sp.d))
						end
						if sp.scale < 0.9 - 1e-9 or sp.scale > 1.1 + 1e-9 then table.insert(probs, ("%s: kit scale %.3f"):format(it.name, sp.scale)) end
						if sp.storeys < 1 or sp.storeys > 6 then table.insert(probs, ("%s: kit storeys %d"):format(it.name, sp.storeys)) end
						if not LOOKS[sp.look] then table.insert(probs, ("%s: kit look %s"):format(it.name, tostring(sp.look))) end
						if math.abs(sp.w * sp.scale - md.w) > 0.01 or math.abs(sp.d * sp.scale - md.d) > 0.01 then
							table.insert(probs, ("%s: kit %.2f x %.2f at x%.3f is not its slot %.2f x %.2f"):format(it.name, sp.w, sp.d, sp.scale, md.w, md.d))
						end
						if 7.5 * sp.scale < F.DOOR_MIN then table.insert(probs, ("%s: kit door %.2f"):format(it.name, 7.5 * sp.scale)) end
						storeysN[f .. " " .. sp.storeys] = (storeysN[f .. " " .. sp.storeys] or 0) + 1
					end
					table.insert(mods, { kind = md.kind, name = md.name, x = md.rect.cx, z = md.rect.cz, hw = md.rect.hw, hd = md.rect.hd, w = md.w, d = md.d,
						h = md.h, parts = md.parts, storeys = md.spec and md.spec.storeys or nil, scale = md.scale, look = md.spec and md.spec.look or nil })
				end
				local key = table.concat(names, "+")
				t.kinds[key] = (t.kinds[key] or 0) + 1
				row.modules = mods
				t.partsAfter += 1 -- (its yard)
			else
				t.partsAfter += 7
				row.square = { car = act.square.car, props = #act.square.props }
			end
			row.why = it.why
			row.why2 = it.why2
		end
		table.insert(result.buildings, row)
	end
	local function list(x)
		local o = {}
		for k, v in x do table.insert(o, k .. " " .. v) end
		table.sort(o)
		return if #o == 0 then "-" else table.concat(o, ", ")
	end
	print(("%-11s %4d judged: %4d right, %4d scaled (%d in place, %d back, %d along), %4d replaced, %3d out; parts %d -> %d; the most within 1,024 %d -> %d"):format(f,
		#items, t.right, t.scaled, t.inPlace, t.back, t.along, t.replaced, t.out, t.partsBefore, t.partsAfter, most0, most1))
	print(("            rule 1 refused by: %s"):format(list(t.why)))
	print(("            replaced by: %s"):format(list(t.kinds)))
	result.folders[f] = { judged = #items, right = t.right, scaled = t.scaled, inPlace = t.inPlace, back = t.back, along = t.along, replaced = t.replaced, out = t.out,
		why = t.why, kinds = t.kinds, partsBefore = t.partsBefore, partsAfter = t.partsAfter, most0 = most0, most1 = most1, background = BACK[f] }
end
local function list2(x)
	local o = {}
	for k, v in x do table.insert(o, k .. " " .. v) end
	table.sort(o)
	return table.concat(o, ", ")
end
print(("ALL: %d right, %d scaled, %d replaced, %d out; %d replacement buildings (%s); %d lots planned fewer or none for the part budget"):format(totals.right,
	totals.scaled, totals.replaced, totals.out, modulesN, list2(byKind), budgetFallback))
print(("kit buildings by folder and storeys: %s"):format(list2(storeysN)))
print(("the budget model's unseen parts per circle: %s (towns and stops: the median %d)"):format(list2(BACK), MEDIAN))
print(("road pieces offline: %d; spots %d; taken lots %d"):format(nRoad, #SPOTS, #TAKEN))
-- F.kitFit over every width a lot can ask (13.5 .. 70): the kit's grid and scale kept, never wider than asked
local fitBad, fitN = 0, 0
for w10 = 135, 700 do
	local want = w10 / 10
	local k, s, w = F.kitFit(want)
	fitN += 1
	if k and (k ~= math.floor(k) or k < 2 or k > 8 or s < 0.9 - 1e-9 or s > 1.1 + 1e-9 or w > want + 1e-6 or math.abs(7.5 * k * s - w) > 1e-6) then fitBad += 1 end
end
print(("F.kitFit: %d widths 13.5 .. 70, %d off the kit's rule"):format(fitN, fitBad))
print(("problems in the planned replacements: %d"):format(#probs))
for i, p in probs do
	if i <= 20 then print("  " .. p) end
end
result.problems = probs
result.totals = totals
result.byKind = byKind
fs.writeDir(MX .. "tools/f4_data")
fs.writeFile(MX .. "tools/f4_data/proof.json", serde.encode("json", result))
print("wrote tools/f4_data/proof.json")
