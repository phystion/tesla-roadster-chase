--!nocheck
-- tools/z4b_roadlay.luau (contract Z4b, 2026-11-23): what city2/40_roads.lua would lay for a chain, mirrored offline in
-- Lune with Roblox's 32-bit Vector3 (the trims, the arc lengths along the deck, the deck pieces' sections, the lamps'
-- places on both sides with every gap the layer cuts, the lane dashes' phase), for two layouts: the east as built and
-- the re-laid one. For the three streets over the ridge (EOver1 .. 3), which Z4b lays again whole, it proves the part
-- east of the crest is laid exactly as before: the arc length at the crest node, every deck piece's corners east of it,
-- every lamp's foot east of it. Also used as a module by tools/z4b_check.luau.
--   lune run tools/z4b_roadlay.luau <built layout> <new layout> [chain ...]      (from the map-expansion folder)
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local process = require("@lune/process")
local V3 = roblox.Vector3.new

local genv = getfenv(1)
local function env(): any
	return setmetatable({ Vector3 = roblox.Vector3, CFrame = roblox.CFrame, Color3 = roblox.Color3, _G = {} }, { __index = genv })
end
local function loadLayout(path: string): any
	return luau.load(fs.readFile(path), { debugName = path, environment = env() })()
end

-- build/map/lib.lua's sections (no banks): centre, right, mitre, tangent
local function flat(v: any): any
	return V3(v.X, 0, v.Z)
end
local function sections(points: { any }): { any }
	local n = #points
	local secs = {}
	for i = 1, n do
		local prev, nxt = points[i - 1], points[i + 1]
		local tin = if prev then flat(points[i] - prev).Unit else nil
		local tout = if nxt then flat(nxt - points[i]).Unit else nil
		local t = if tin and tout then (tin + tout) else (tin or tout)
		if t.Magnitude < 1e-4 then t = tout or tin end
		t = t.Unit
		local r = t:Cross(V3(0, 1, 0)).Unit
		local m = 1
		if tin and tout then
			local rin = tin:Cross(V3(0, 1, 0)).Unit
			m = 1 / math.max(0.5, r:Dot(rin))
		end
		secs[i] = { c = points[i], r = r, m = m, t = t }
	end
	return secs
end
local function secPoint(sec: any, s: number): any
	return sec.c + sec.r * (s * sec.m)
end
local function inAny(d: number, ranges: { { number } }): boolean
	for _, r in ranges do
		if d >= r[1] and d <= r[2] then return true end
	end
	return false
end

-- one chain as 40_roads lays it: { pts (deck points, TOP added, trimmed), arc, total, decks = { {a,b,c,d} corners of each
-- piece's top }, lamps = { {side, at, pos} }, dashPhase = arc of the first node }
local function lay(W: any, ch: any): any
	local TOP = W.TOP
	local n = #ch.pts
	local pts = table.create(n)
	for i, p in ch.pts do pts[i] = V3(p.X, p.Y + TOP - (if ch.lowStart and i == 1 then 0.05 else 0), p.Z) end
	local widths = if ch.widths then table.clone(ch.widths) else nil
	while ch.trim0 and n > 2 and (pts[2] - pts[1]).Magnitude < ch.trim0 + 0.5 do
		table.remove(pts, 2)
		if widths then table.remove(widths, 2) end
		n -= 1
	end
	while ch.trim1 and n > 2 and (pts[n - 1] - pts[n]).Magnitude < ch.trim1 + 0.5 do
		table.remove(pts, n - 1)
		if widths then table.remove(widths, n - 1) end
		n -= 1
	end
	if ch.trim0 then pts[1] += (pts[2] - pts[1]).Unit * ch.trim0 end
	if ch.trim1 then pts[n] += (pts[n - 1] - pts[n]).Unit * ch.trim1 end
	local secs = sections(pts)
	local arc = { 0 }
	for i = 1, n - 1 do arc[i + 1] = arc[i] + (pts[i + 1] - pts[i]).Magnitude end
	local total = arc[n]
	local highway = ch.kind == "highway"
	local lampGaps = { [1] = table.clone(ch.lampGaps or {}), [-1] = table.clone(ch.lampGaps or {}) }
	for _, j in ch.junctions or {} do
		local at = arc[j.i]
		for _, s in { 1, -1 } do table.insert(lampGaps[s], { at - j.half - 16, at + j.half + 16 }) end
	end
	if ch.stop0 then
		for _, s in { 1, -1 } do table.insert(lampGaps[s], { -1, 14 }) end
	end
	if ch.stop1 then
		for _, s in { 1, -1 } do table.insert(lampGaps[s], { total - 14, total + 1 }) end
	end
	local lampStep = ch.lampStep or (if highway then 120 else 160)
	local nextLamp = { [1] = lampStep / 2, [-1] = lampStep }
	local lamps, decks = {}, {}
	for i = 1, n - 1 do
		local s1, s2 = secs[i], secs[i + 1]
		local A0, A1 = arc[i], arc[i + 1]
		local len = A1 - A0
		if len < 0.05 then continue end
		local w1 = if widths then widths[i] else ch.width
		local w2 = if widths then widths[i + 1] else ch.width
		table.insert(decks, { i = i, a = secPoint(s1, -w1 / 2), b = secPoint(s1, w1 / 2), c = secPoint(s2, -w2 / 2), d = secPoint(s2, w2 / 2) })
		for _, side in { 1, -1 } do
			while nextLamp[side] < A1 do
				local d = nextLamp[side]
				if d >= A0 and not inAny(d, lampGaps[side]) then
					local u = (d - A0) / len
					local c = s1.c:Lerp(s2.c, u)
					local r = s1.r:Lerp(s2.r, u).Unit
					local w = w1 + (w2 - w1) * u
					table.insert(lamps, { side = side, at = d, pos = c + r * (side * (w / 2 + (if highway then 4 else 3))) })
				end
				nextLamp[side] += lampStep
			end
		end
	end
	return { pts = pts, arc = arc, total = total, decks = decks, lamps = lamps }
end

local function chainOf(W: any, name: string): any
	for _, ch in W.Chains do
		if ch.name == name then return ch end
	end
	return nil
end

-- compare a chain of two layouts east of a node (by name): arc at it, deck pieces after it, lamps after it
local function compareEast(Wa: any, Wb: any, name: string, node: string): any
	local ca, cb = chainOf(Wa, name), chainOf(Wb, name)
	assert(ca and cb, "no chain " .. name)
	local ia, ib = table.find(ca.nodes, node), table.find(cb.nodes, node)
	assert(ia and ib, name .. ": no node " .. node)
	local la, lb = lay(Wa, ca), lay(Wb, cb)
	local res = { name = name, arcA = la.arc[ia], arcB = lb.arc[ib], totalA = la.total, totalB = lb.total, decks = 0, deckWorst = 0, lamps = 0, lampWorst = 0,
		lampCountA = 0, lampCountB = 0, nodesSame = true }
	-- the nodes from the crest on: the same names, the same points
	if #ca.nodes - ia ~= #cb.nodes - ib then res.nodesSame = false end
	for k = 0, #ca.nodes - ia do
		local na, nb = ca.nodes[ia + k], cb.nodes[ib + k]
		if na ~= nb or (ca.pts[ia + k] - cb.pts[ib + k]).Magnitude > 1e-4 then res.nodesSame = false end
	end
	-- deck pieces from the crest node on (piece i joins point i and i + 1 of the trimmed list: the crest's index there is
	-- the same as in the chain's own list when no point was dropped by a trim)
	local da, db = {}, {}
	for _, d in la.decks do
		if d.i >= ia then table.insert(da, d) end
	end
	for _, d in lb.decks do
		if d.i >= ib then table.insert(db, d) end
	end
	res.decks = #da
	if #da ~= #db then
		res.deckWorst = math.huge
	else
		for k = 1, #da do
			for _, key in { "a", "b", "c", "d" } do
				res.deckWorst = math.max(res.deckWorst, (da[k][key] - db[k][key]).Magnitude)
			end
		end
	end
	local function after(list: { any }, at: number): { any }
		local o = {}
		for _, l in list do
			if l.at >= at - 0.5 then table.insert(o, l) end
		end
		table.sort(o, function(p, q) return if p.side ~= q.side then p.side > q.side else p.at < q.at end)
		return o
	end
	local ea, eb = after(la.lamps, la.arc[ia]), after(lb.lamps, lb.arc[ib])
	res.lampCountA, res.lampCountB = #ea, #eb
	if #ea ~= #eb then
		res.lampWorst = math.huge
	else
		for k = 1, #ea do res.lampWorst = math.max(res.lampWorst, (ea[k].pos - eb[k].pos).Magnitude) end
	end
	return res
end

local M = { lay = lay, chainOf = chainOf, compareEast = compareEast, loadLayout = loadLayout, sections = sections }

-- run as a script: lune run tools/z4b_roadlay.luau <built layout> <new layout>
if process.args[1] and process.args[1] ~= "--module" then
	local Wa = loadLayout(process.args[1])
	if process.args[2] then
		local Wb = loadLayout(process.args[2])
		local crest = { EOver1 = "MXE_R_17300_m985", EOver2 = "MXE_R_17300_200", EOver3 = "MXE_R_17300_1385" }
		for _, name in { "EOver1", "EOver2", "EOver3" } do
			local r = compareEast(Wa, Wb, name, crest[name])
			print(("%s: arc at the crest %.4f (built) / %.4f (re-laid), diff %.5f; total %.4f / %.4f; nodes from the crest on the same: %s; deck pieces east of it %d, worst corner %.5f; lamps east of it %d / %d, worst foot %.5f"):format(
				name, r.arcA, r.arcB, r.arcB - r.arcA, r.totalA, r.totalB, tostring(r.nodesSame), r.decks, r.deckWorst, r.lampCountA, r.lampCountB, r.lampWorst))
		end
	else
		for _, name in { "EOver1", "EOver2", "EOver3" } do
			local ch = chainOf(Wa, name)
			local l = lay(Wa, ch)
			local ic = table.find(ch.nodes, ({ EOver1 = "MXE_R_17300_m985", EOver2 = "MXE_R_17300_200", EOver3 = "MXE_R_17300_1385" })[name])
			-- the west half's flat length and its 3D length from the trimmed start to the crest node
			local flatLen = 0
			for i = 1, ic - 1 do flatLen += flat(l.pts[i + 1] - l.pts[i]).Magnitude end
			print(("%s: %d points, crest at point %d; arc at the crest %.5f (flat %.5f, extra %.5f); total %.5f; lamps %d; first deck point %s"):format(name, #l.pts, ic, l.arc[ic],
				flatLen, l.arc[ic] - flatLen, l.total, #l.lamps, tostring(l.pts[1])))
		end
	end
end
return M
