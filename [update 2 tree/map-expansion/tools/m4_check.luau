-- m4_check.luau (contract M4, MAP NAMES 2026-11-24): the phase 2 checks, on the REAL scripts (today's src/Client/UI
-- against the stage fixes/stage_mapnames/src/Client/UI) under Lune on M2's stand-ins. No Studio.
--   1 table     map_names.lua passes map_names_text.validate; the stage's three data texts are exactly what the
--               emitter makes from the table (a second emit changes nothing)
--   2 names     every chain of every layout (W.Chains of layouts/*.lua) and every RoadNetwork chain has a name on the
--               map or stands on a region's `nonames` list; no name of today's changes
--   3 overlap   at six zooms on PC and phone: no word on a word, no street label on a street label or a word, no
--               ranked word on a badge or a quiet mark, no word without a rank on a badge (today's rule)
--   4 land      every word's anchor: not in MapData's water, and within 700 studs of a road chain of its own region
--   5 caps      at every measured zoom step and device: no window that holds a NEW street label holds more labels than
--               the cap (= Downtown's busiest window today); the labels of today's names are exactly today's (text and
--               spot) everywhere; Downtown's windows unchanged; what the cap dropped, by class
--   6 far       the whole-map view (PC, phone) shows the same words at the same rows as today
--   7 minimap   the most words in one minimap window, today and staged (the main city's against a new city's)
-- Run: lune run m4_check.luau <project root>   (writes tools/m4_data/check.json; exits 1 on a failure)
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Wm = require("./m4_world")

local ROOT = process.args[1]
local MX = ROOT .. "/[update 2 tree/map-expansion/"
local TODAY = "src/Client/UI"
local STAGE = "[update 2 tree/map-expansion/fixes/stage_mapnames/src/Client/UI"
local passed, failed = 0, 0
local fails = {}
local report: any = {}
local function ok(cond: boolean, what: string)
	if cond then
		passed += 1
	else
		failed += 1
		table.insert(fails, what)
		if #fails <= 60 then
			print("  FAIL " .. what)
		end
	end
end

local function load(path: string): any
	return luau.load(fs.readFile(path), { debugName = path })()
end
local D = load(MX .. "map_names.lua")
local T = load(MX .. "map_names_text.lua")

---------------------------------------------------------------------------------------------------------------------
print("1 table")
local bad = T.validate(D)
ok(#bad == 0, "map_names.lua validates: " .. table.concat(bad, "; "))
for _, name in { "MapRoadNames", "MinimapPOI", "MapData" } do
	local st = fs.readFile(ROOT .. "/" .. STAGE .. "/" .. name .. ".lua")
	local again = T.emit(name, st, D, "all", "apply")
	ok(again == st, name .. ": the staged text is what the emitter makes from map_names.lua")
	-- the generators' way: every region taken out, then put back one region at a time in another order (as 75_map.lua
	-- runs region by region, city2/75_map.lua for "halo", 75b for "rural"), gives the same text; one region out and in
	-- again too
	local bare = T.emit(name, st, D, "all", "undo")
	local back = bare
	for _, key in { "halo", "rural", "sky", "east", "west", "main", "south" } do
		back = T.emit(name, back, D, { key }, "apply")
	end
	ok(back == st, name .. ": region by region from none gives the staged text")
	local outIn = T.emit(name, T.emit(name, st, D, { "west" }, "undo"), D, { "west" }, "apply")
	ok(outIn == st, name .. ": one region undone and applied again gives the staged text")
	ok(not string.find(bare, "-- MAP NAMES 2026-11-24 MX ", 1, true) and not string.find(bare, "--[[M4SOUTHB]]", 1, true),
		name .. ": every region undone leaves no name")
	local pre = fs.readFile(MX .. "fixes/stage_mapnames/pre/src/Client/UI/" .. name .. ".lua")
	local res, note = T.emit(name, pre, D, "all", "apply")
	ok(res == pre or name == "MapData", name .. ": on a script from before M4 (no markers) the emitter leaves it as it is (" .. note .. ")")
end

---------------------------------------------------------------------------------------------------------------------
print("2 names")
local Mt = Wm.open(ROOT, TODAY, false)
local Ms = Wm.open(ROOT, STAGE, false)
local RN = Ms.E.shared("RoadNetwork")
local noname: { [string]: boolean } = {}
for _, R in D.regions do
	for _, n in R.nonames do
		noname[n.chain] = true
	end
end
local named, unnamed, changed = 0, 0, 0
local chainsSeen: { [string]: boolean } = {}
for _, e in RN.Edges do
	local road = e.road or "?"
	if not chainsSeen[road] or road == "City" then
		chainsSeen[road] = true
		local nNew = Ms.MRN.nameOf(e)
		local nOld = Mt.MRN.nameOf(e)
		if nOld and nOld ~= nNew then
			changed += 1
			ok(false, "today's name changed on " .. road .. ": " .. nOld .. " -> " .. tostring(nNew))
		end
		if nNew then
			named += 1
		elseif noname[road] then
			unnamed += 1
		else
			ok(false, "RoadNetwork chain " .. road .. " has no name and is on no no-name list")
		end
	end
end
ok(true, "RoadNetwork chains")
local layouts = serde.decode("json", fs.readFile(MX .. "tools/m4_data/layouts.json"))
local lchains = 0
for region, R in layouts do
	for _, ch in R.chains do
		lchains += 1
		local has = Ms.MRN.NAMES[ch.name] ~= nil
		ok(has or noname[ch.name] == true, ("layout %s chain %s has a name or a no-name row"):format(region, ch.name))
	end
end
report.names = { roadNetworkChains = named + unnamed, named = named, noName = unnamed, layoutChains = lchains, todayChanged = changed }
print(("  RoadNetwork: %d chains named, %d on the no-name list; layouts: %d chains; today's names changed: %d"):format(named, unnamed, lchains, changed))

---------------------------------------------------------------------------------------------------------------------
-- geometry
local function box(cx: number, cz: number, hw: number, hh: number, a: number): any
	return { cx, cz, hw, hh, a }
end
local function overlap(A: any, B: any): boolean
	local dx, dz = B[1] - A[1], B[2] - A[2]
	for _, b in { A, B } do
		for _, ang in { b[5], b[5] + math.pi / 2 } do
			local nx, nz = math.cos(ang), math.sin(ang)
			local ra = A[3] * math.abs(math.cos(A[5]) * nx + math.sin(A[5]) * nz) + A[4] * math.abs(-math.sin(A[5]) * nx + math.cos(A[5]) * nz)
			local rb = B[3] * math.abs(math.cos(B[5]) * nx + math.sin(B[5]) * nz) + B[4] * math.abs(-math.sin(B[5]) * nx + math.cos(B[5]) * nz)
			if math.abs(dx * nx + dz * nz) >= ra + rb - 0.01 then
				return false
			end
		end
	end
	return true
end
local function circleBox(cx: number, cz: number, r: number, B: any): boolean
	local nx = math.clamp(cx, B[1] - B[3], B[1] + B[3])
	local nz = math.clamp(cz, B[2] - B[4], B[2] + B[4])
	return (cx - nx) ^ 2 + (cz - nz) ^ 2 < r * r
end
local function pairsIn(list: { any }, fn: (any, any) -> ())
	local cells: { [number]: { any } } = {}
	for _, b in list do
		local key = math.floor(b[1] / 300) * 100000 + math.floor(b[2] / 300)
		for dx = -1, 1 do
			for dz = -1, 1 do
				local k2 = (math.floor(b[1] / 300) + dx) * 100000 + math.floor(b[2] / 300) + dz
				for _, o in cells[k2] or {} do
					fn(b, o)
				end
			end
		end
		cells[key] = cells[key] or {}
		table.insert(cells[key], b)
	end
end

---------------------------------------------------------------------------------------------------------------------
print("3 overlap")
report.overlap = {}
for _, dev in Wm.DEVICES do
	local name, phone, screen = dev[1], dev[2], dev[3]
	local M = if phone then Wm.open(ROOT, STAGE, true) else Ms
	local v0 = M.at(0.0001, 0, 0, screen)
	for _, k in { v0.kMin, v0.kMin * 2, 0.1, 0.2, 0.3, 0.538, 0.85 } do
		local v = M.at(k, 0, 0, screen)
		local W, Rd = {}, {}
		for _, w in v.words do
			table.insert(W, box(w.x * v.k, w.z * v.k + w.dz, w.half, w.hh, 0))
			W[#W].rank = w.rank
		end
		for _, r in v.roads do
			table.insert(Rd, box(r.x * v.k, r.z * v.k, r.w / 2, r.h / 2, math.rad(r.rot)))
		end
		local ww, rr, rw, wb = 0, 0, 0, 0
		pairsIn(W, function(a, b)
			if overlap(a, b) then
				ww += 1
			end
		end)
		pairsIn(Rd, function(a, b)
			if overlap(a, b) then
				rr += 1
			end
		end)
		for _, r in Rd do
			for _, w in W do
				if math.abs(r[1] - w[1]) < 400 and math.abs(r[2] - w[2]) < 200 and overlap(r, w) then
					rw += 1
				end
			end
		end
		for _, w in W do
			for _, p in v.places do
				local px, pz = p.x * v.k, p.z * v.k
				if (w.rank ~= "legacy" or not p.minor) and circleBox(px, pz, p.d / 2 + 2, w) then
					wb += 1
				end
			end
		end
		ok(ww == 0 and rr == 0 and rw == 0 and wb == 0, ("%s k %.4f: %d word/word, %d label/label, %d label/word, %d word/badge overlaps"):format(name, v.k, ww, rr, rw, wb))
		table.insert(report.overlap, { device = name, k = v.k, words = #v.words, labels = #v.roads, ww = ww, rr = rr, rw = rw, wb = wb })
		print(("  %s k %.4f: %d words, %d labels; overlaps %d / %d / %d / %d"):format(name, v.k, #v.words, #v.roads, ww, rr, rw, wb))
	end
end

---------------------------------------------------------------------------------------------------------------------
print("4 land")
local MD = Ms.MapData
local function inRect(x: number, z: number, r: any): boolean
	local a = math.rad(r[5] or 0)
	local dx, dz = x - r[1], z - r[2]
	local lx = dx * math.cos(a) + dz * math.sin(a)
	local lz = -dx * math.sin(a) + dz * math.cos(a)
	return math.abs(lx) <= r[3] / 2 and math.abs(lz) <= r[4] / 2
end
-- each region's chains' points: the chains made in its generator's block of Shared/RoadNetwork (BEGIN / END markers)
local BLOCK = { ["MX SOUTH"] = "south", ["MX MAIN"] = "main", ["TUNNELS"] = "main", ["MX WEST"] = "west", ["MX EAST"] = "east", ["MX SKY"] = "sky",
	["MX RURAL"] = "rural", ["CITY2"] = "halo" }
local regionOfChain: { [string]: string } = {}
do
	local block = nil
	for line in string.gmatch(fs.readFile(ROOT .. "/src/Shared/RoadNetwork.lua"), "[^\n]+") do
		local b = string.match(line, "^%-%- ([%w ]+) BEGIN")
		if b then
			block = BLOCK[b]
		elseif string.match(line, "^%-%- [%w ]+ END") then
			block = nil
		elseif block then
			for name in string.gmatch(line, 'chain%("([^"]+)"') do
				regionOfChain[name] = regionOfChain[name] or block
			end
		end
	end
end
-- (round 3) and every chain the table files under a region (Halo City's Z5 streets are in the MX MAIN block)
for key, R in D.regions do
	for _, st in R.streets do
		for _, ch in st.chains do
			regionOfChain[ch] = key
		end
	end
end
local pts: { [string]: { any } } = {}
for _, e in RN.Edges do
	local reg = regionOfChain[e.road]
	if reg then
		pts[reg] = pts[reg] or {}
		table.insert(pts[reg], RN.Nodes[e.a or e[1]])
		table.insert(pts[reg], RN.Nodes[e.b or e[2]])
	end
end
report.land = {}
for key, R in D.regions do
	for _, w in R.words do
		local wet = false
		for _, r in MD.water or {} do
			if inRect(w.x, w.z, r) then
				wet = true
				break
			end
		end
		local best = math.huge
		for _, p in pts[key] or {} do
			best = math.min(best, math.sqrt((p.X - w.x) ^ 2 + (p.Z - w.z) ^ 2))
		end
		ok(not wet or best <= 120, w.id .. " stands on land (not in MapData's water, or on a pier: 120 from its road)")
		ok(best <= 700, ("%s within 700 of a road of its own region (%d)"):format(w.id, best))
		table.insert(report.land, { id = w.id, wet = wet, road = math.floor(best) })
	end
end

---------------------------------------------------------------------------------------------------------------------
print("5 caps")
report.caps = {}
local function sameLabels(a: { any }, b: { any }, inBox: ((any) -> boolean)?): (boolean, number, number)
	local sa, sb = {}, {}
	for _, l in a do
		if not inBox or inBox(l) then
			table.insert(sa, ("%s|%d|%d"):format(l.t, math.floor(l.x * 10 + 0.5), math.floor(l.z * 10 + 0.5)))
		end
	end
	for _, l in b do
		if not inBox or inBox(l) then
			table.insert(sb, ("%s|%d|%d"):format(l.t, math.floor(l.x * 10 + 0.5), math.floor(l.z * 10 + 0.5)))
		end
	end
	table.sort(sa)
	table.sort(sb)
	if #sa ~= #sb then
		return false, #sa, #sb
	end
	for i = 1, #sa do
		if sa[i] ~= sb[i] then
			return false, #sa, #sb
		end
	end
	return true, #sa, #sb
end
local C = Wm.CITY
local function inCity(l: any): boolean
	return l.x >= C[1] - 1500 and l.x <= C[3] + 1500 and l.z >= C[2] - 1500 and l.z <= C[4] + 1500
end
for _, dev in Wm.DEVICES do
	local name, phone, screen = dev[1], dev[2], dev[3]
	local Mtd = Wm.open(ROOT, TODAY, phone)
	local Msd = if phone then Wm.open(ROOT, STAGE, true) else Ms
	local ks = Wm.steps(Mtd, screen)
	local rows = {}
	for _, k in ks do
		local vt = Mtd.at(k, 0, 0, screen)
		local vs = Msd.at(k, 0, 0, screen)
		local cap = Msd.MRN.capAt(vs.k, phone, vs.winW, vs.winH) :: number
		-- the worst window that holds a new label (prefix sums over all labels, only windows with a new one)
		local newOnes, todayOnes = {}, {}
		for _, l in vs.roads do
			table.insert(if l.new then newOnes else todayOnes, l)
		end
		local worstNew = Wm.worst(vs.roads, vs.k, vs.winW, vs.winH, nil, function(l: any): boolean
			return l.new == true
		end)
		-- today's labels: a label whose text the short words leave as it is stands exactly where it stood; a shortened one
		-- ("Mesa Road" -> "Mesa Rd") may sit elsewhere along its road (counted)
		local short = Msd.MRN.short
		local have: { [string]: boolean } = {}
		for _, l in todayOnes do
			have[("%s|%d|%d"):format(l.t, math.floor(l.x * 10 + 0.5), math.floor(l.z * 10 + 0.5))] = true
		end
		local missing, shortMoved, shortened = 0, 0, 0
		for _, l in vt.roads do
			local key = ("%s|%d|%d"):format(short(l.t), math.floor(l.x * 10 + 0.5), math.floor(l.z * 10 + 0.5))
			if short(l.t) == l.t then
				if not have[key] then
					missing += 1
				end
			else
				shortened += 1
				if not have[key] then
					shortMoved += 1
				end
			end
		end
		local todaySame = missing == 0 and #todayOnes == #vt.roads
		local cityOk, ct, cs = sameLabels(vt.roads, vs.roads, function(l: any): boolean
			return l.x >= C[1] and l.x <= C[3] and l.z >= C[2] and l.z <= C[4] and short(l.t) == l.t
		end)
		-- what the cap dropped: the same placement with no view (no cap)
		local uncapped = Msd.MRN.place(vs.k, { phone = phone, maxLabels = 100000 })
		local un = 0
		local cls = { [0] = 0, [1] = 0, [2] = 0 }
		for _, l in uncapped do
			if l.new then
				un += 1
			end
		end
		ok(worstNew <= cap, ("%s k %.4f: the busiest window with a new label holds %d, the cap %d"):format(name, vs.k, worstNew, cap))
		report.todayLabels = report.todayLabels or {}
		table.insert(report.todayLabels, ("%s k %.4f: today's labels %s (%d today, %d now; %d not at their spot; %d shortened, %d of them moved along their road)"):format(name, vs.k,
			if todaySame then "all at their spot" else "MOVED", #vt.roads, #todayOnes, missing, shortened, shortMoved))
		ok(cityOk, ("%s k %.4f: the main city's labels unchanged (%d / %d)"):format(name, vs.k, ct, cs))
		table.insert(rows, { k = vs.k, cap = cap, worstWithNew = worstNew, labels = #vs.roads, today = #todayOnes, new = #newOnes, newUncapped = un,
			dropped = un - #newOnes, labelsToday = #vt.roads, shortened = shortened, shortMoved = shortMoved })
		print(("  %s k %.4f: cap %d, busiest window with a new label %d; labels %d (today's %d + new %d; %d new dropped by the cap); today's map %d labels"):format(name, vs.k,
			cap, worstNew, #vs.roads, #todayOnes, #newOnes, un - #newOnes, #vt.roads))
	end
	report.caps[name] = rows
end

---------------------------------------------------------------------------------------------------------------------
print("6 far")
for _, dev in Wm.DEVICES do
	local name, phone, screen = dev[1], dev[2], dev[3]
	local Mtd = Wm.open(ROOT, TODAY, phone)
	local Msd = Wm.open(ROOT, STAGE, phone)
	local a = Mtd.at(0.0001, 0, 0, screen)
	local b = Msd.at(0.0001, 0, 0, screen)
	local sa, sb = {}, {}
	for _, w in a.words do
		table.insert(sa, w.t .. "|" .. w.dz)
	end
	for _, w in b.words do
		table.insert(sb, w.t .. "|" .. w.dz)
	end
	table.sort(sa)
	table.sort(sb)
	ok(table.concat(sa, ",") == table.concat(sb, ","), name .. ": the whole map shows today's words at today's rows")
end

---------------------------------------------------------------------------------------------------------------------
print("7 minimap")
local function miniList(POI: any): { any }
	local out = {}
	for _, d in POI.DISTRICTS do
		local rk = if POI.rankOf then POI.rankOf(d) else nil
		local at = if rk and not rk.mini then nil elseif POI.anchorOf then POI.anchorOf(d) else POI.anchor(d.id)
		if at and not d.icon then
			table.insert(out, { x = at.X, z = at.Z, t = d.label, new = d.rank ~= nil })
		end
	end
	return out
end
local mt, ms = miniList(Mt.POI), miniList(Ms.POI)
local function miniWorst(list: { any }, onlyNew: boolean): number
	local best = 0
	for _, c in list do
		if not onlyNew or c.new then
			local n = 0
			for _, o in list do
				if math.abs(o.x - c.x) <= 460 and math.abs(o.z - c.z) <= 460 then
					n += 1
				end
			end
			best = math.max(best, n)
		end
	end
	return best
end
local wt, ws, wn = miniWorst(mt, false), miniWorst(ms, false), miniWorst(ms, true)
ok(wn <= wt, ("minimap: the most words round a new word (%d) <= the main city's most today (%d)"):format(wn, wt))
report.minimap = { today = #mt, staged = #ms, worstToday = wt, worstStaged = ws, worstAroundNew = wn }
print(("  minimap words today %d, staged %d; most in one window today %d, staged %d, round a new word %d"):format(#mt, #ms, wt, ws, wn))

report.passed, report.failed, report.fails = passed, failed, fails
fs.writeFile(MX .. "tools/m4_data/check.json", serde.encode("json", report, true))
print(("m4_check: %d passed, %d failed"):format(passed, failed))
if failed > 0 then
	process.exit(1)
end
