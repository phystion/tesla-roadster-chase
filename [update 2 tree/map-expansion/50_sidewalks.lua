-- map-expansion/50_sidewalks.lua: Downtown's sidewalk standard on each of the region's street grids (W.Grids: south's
-- City C; the mainland's Jackpot City and three towns): along both sides of every street of the grid, from its deck
-- edge out, 14 wide beside a boulevard and 12 beside a street (the grid's `sidewalk`), broken where another street
-- crosses or leaves it, so pedestrians walk both sides of every street that has one in the road data. One of the two
-- streets at a crossing owns its corner squares: a grid's runs (the streets laid through their crossings), south's City C
-- (given as a full grid of xs / zs) its east-west streets. The owner's strips run through the corners and the other's fit
-- between them: a full grid's block gets one ring of four rectangles, nothing overlaps and every joint is square
-- (Downtown's separate Corner parts lay on its slabs and had to be lifted 0.03 .. 0.05 off them), and a town's
-- residential street (a cross) keeps the 60 beyond its sidewalk clear for the yards up to its main street's sidewalk.
-- Where a street ends on another: at a T it stops at that street's edge (an owner's strip at the deck's edge, the other's
-- at the far side of the owner's sidewalk); at a corner its outer strip runs on round it (an owner's past the other
-- street's far sidewalk, the other's along the junction to the owner's far deck edge). A dead end runs to the deck's
-- end; a run that starts at a highway (`join`) starts its sidewalk `joinClear` along, where its lamps start, past the
-- exit and merge lanes. The links leaving a grid's outside (W.Grids' `links`: no sidewalks of their own) break the outside
-- strip by their width. The blocks' middles and the towns' yards stay terrain.
-- As Downtown's (build/map/city.lua): named Sidewalk, 0.4 over the road's top, cobble paving in the Path variant and the
-- sidewalk grey, no shadow and the tag PerfNoRoadShadow its flat ground pieces carry.
--   "dry": the counts; "apply": builds (re-running replaces); "undo": the folders gone. Owns Map.MXLand.Sidewalks<tag> of
--   each grid (south's: SidewalksC).
-- (2026-11-22, contract U1: the sky city) A grid with a RING STREET (g.ringStreet: its closed centre line, width, walk, cuts):
-- its two sidewalks laid along it as the road layer lays its deck (build/map/lib.lua's sections: every joint mitred, so
-- the pieces meet edge to edge, each a flat quad of two triangles of wedges), broken by g.ringStreet.cuts (each a pair of
-- lines across the ring round one of its vertices, on its inner side 1 or outer side -1: there the pieces end along
-- those lines exactly); and a grid line that ends on the ring (ringLo / ringHi) has each strip cut along the ring's
-- inner sidewalk's far edge: the rect to the farther of its two edges' crossings, a triangle between. A grid with no
-- ring is laid exactly as before.
local C, mode = ...
local W = C.world()
local L = C.lib()
local V3 = Vector3.new
local RISE = 0.4 -- over the road's top: Downtown's 0.8 on its 0.4 road
local PAVE = { Name = "Sidewalk", Material = Enum.Material.Cobblestone, MaterialVariant = L.MV.Path, Color = L.C.Sidewalk,
	CastShadow = false, Tags = { "PerfNoRoadShadow" } }
local EPS = 0.01

if mode == "undo" then
	local land = C.map:FindFirstChild("MXLand")
	C.waypoint("Before " .. C.label .. " sidewalks (undo)")
	local n = 0
	for _, g in W.Grids do
		local f = land and land:FindFirstChild("Sidewalks" .. g.tag)
		if f then
			f:Destroy()
			n += 1
		end
	end
	C.waypoint(C.label .. " sidewalks (undo)")
	return ("%d folders of Map.MXLand removed"):format(n)
end
assert(mode == "dry" or mode == "apply", "mode: dry | apply | undo")

-- a grid's streets as lines: ew = east-west (at = its z, lo .. hi = its x), else north-south (at = its x, lo .. hi = its
-- z); own = it owns its corners; join = the end ("lo" / "hi") where it starts at a highway. (axis "z": the runs go
-- north-south.)
local function linesOf(g: any): { any }
	local lines = {}
	if g.runs then
		for k, list in { g.runs, g.crosses } do
			for _, l in list do
				table.insert(lines, { ew = (g.axis == "z") == (k == 2), own = k == 1, at = l.at, lo = math.min(l.from, l.to), hi = math.max(l.from, l.to),
					wide = l.wide == true, join = if l.join then (if l.from < l.to then "lo" else "hi") else nil,
					ringLo = l.ringLo, ringHi = l.ringHi }) -- (ringLo / ringHi: contract U1; nil on every other grid)
			end
		end
	else
		local x0, x1 = math.min(table.unpack(g.xs)), math.max(table.unpack(g.xs))
		local z0, z1 = math.min(table.unpack(g.zs)), math.max(table.unpack(g.zs))
		for i, x in g.xs do table.insert(lines, { ew = false, own = false, at = x, lo = z0, hi = z1, wide = g.wideX[i] == true }) end
		for k, z in g.zs do table.insert(lines, { ew = true, own = true, at = z, lo = x0, hi = x1, wide = g.wideZ[k] == true }) end
	end
	return lines
end

-- (2026-11-22, contract U1) A RING STREET's sidewalks, flat (y 0; laid at the sidewalks' top): `quads` { a, b, c, d } (a,
-- b at the first section's inner and outer offsets, c, d at the second's: lib's L.quad's corners), and `cross(ew, c,
-- near)`: where the line x = c (ew false) or z = c (ew true) meets the inner sidewalk's far edge nearest `near` (along the
-- line), and that edge's segment
local function ringBand(g: any): any
	local R = g.ringStreet
	local pts = {}
	for i, p in R.pts do pts[i] = V3(p.X, 0, p.Z) end
	local n = #pts
	assert((pts[n] - pts[1]).Magnitude < 1e-6, "the ring street's line is not closed")
	-- (as city2/40_roads.lua lays a closed chain: lib's sections, the joint at the first point)
	local secs = L.sections(pts, nil, false)
	local joint = L.sections({ pts[n - 1], pts[1], pts[2] }, nil, false)[2]
	secs[1], secs[n] = joint, joint
	local h, w = R.width / 2, R.walk
	local arc = { 0 }
	for i = 2, n do arc[i] = arc[i - 1] + (pts[i] - pts[i - 1]).Magnitude end
	local total = arc[n]
	local edge = {}
	for i = 1, n do edge[i] = L.secPoint(secs[i], h + w) end
	-- the cuts as sections: where a cut's line crosses the ring's centre line on one of the two chords round its vertex,
	-- its r along the line (toward the ring's inside), m so that s studs across lands s off the centre line
	local stations = { [1] = {}, [-1] = {} }
	for _, c in R.cuts do
		local two = {}
		for _, v in { c.lo, c.hi } do
			local found
			for _, seg in { c.i - 1, c.i } do
				local k = (seg - 1) % (n - 1) + 1 -- (the chord from pts[k] to pts[k + 1])
				local a, b = pts[k], pts[k + 1]
				local fa, fb = (if c.axis == "x" then a.X else a.Z) - v, (if c.axis == "x" then b.X else b.Z) - v
				if not found and fa * fb <= 0 and fa ~= fb then
					local t = fa / (fa - fb)
					local tdir = L.flat(b - a).Unit
					local segR = tdir:Cross(Vector3.yAxis)
					local dir = if c.axis == "x" then Vector3.zAxis else Vector3.xAxis
					if dir:Dot(segR) < 0 then dir = -dir end
					found = { at = arc[k] + (b - a).Magnitude * t, sec = { c = a:Lerp(b, t), r = dir, m = 1 / dir:Dot(segR), bank = 0, t = tdir } }
				end
			end
			assert(found, ("a cut of the ring street (%s %.1f) crosses neither chord round its vertex %d"):format(c.axis, v, c.i))
			table.insert(two, found)
		end
		table.sort(two, function(p, q) return p.at < q.at end)
		two[1].opens, two[2].opens = true, false
		table.insert(stations[c.side], two[1])
		table.insert(stations[c.side], two[2])
	end
	local quads = {}
	for _, side in { 1, -1 } do
		local list = table.clone(stations[side])
		for k = 1, n - 1 do table.insert(list, { at = arc[k], sec = secs[k], vertex = true }) end
		table.sort(list, function(p, q) return p.at < q.at end)
		local s0, s1 = if side > 0 then h else -(h + w), if side > 0 then h + w else -h
		local inBreak = false
		for j, st in list do
			if st.opens == true then inBreak = true elseif st.opens == false then inBreak = false end
			local nxt = list[j % #list + 1]
			if not inBreak then
				table.insert(quads, { L.secPoint(st.sec, s0), L.secPoint(st.sec, s1), L.secPoint(nxt.sec, s0), L.secPoint(nxt.sec, s1) })
			end
		end
		assert(not inBreak, "the ring street's first vertex lies in a break of its sidewalk")
	end
	local function cross(ew: boolean, c: number, near: number): (number, number)
		local best, at, seg = math.huge, nil, nil
		for k = 1, n - 1 do
			local a, b = edge[k], edge[k + 1]
			local fa, fb = (if ew then a.Z else a.X) - c, (if ew then b.Z else b.X) - c
			if fa * fb <= 0 and fa ~= fb then
				local t = fa / (fa - fb)
				local v = if ew then a.X + (b.X - a.X) * t else a.Z + (b.Z - a.Z) * t
				if math.abs(v - near) < best then best, at, seg = math.abs(v - near), v, k end
			end
		end
		assert(at, "a grid line never meets the ring street's sidewalk")
		return at, seg
	end
	return { quads = quads, cross = cross, total = total }
end

-- one grid's sidewalks as rects { x0, x1, z0, z1 } (and on a ring grid: triangles { a, b, c } and the ring's quads, flat)
local function sidewalks(g: any): ({ { number } }, { { Vector3 } }, { { Vector3 } })
	local ring = if g.ringStreet then ringBand(g) else nil -- (contract U1)
	local tris = {}
	local lines = linesOf(g)
	local function half(l: any): number
		return (if l.wide then g.widths.wide else g.widths.narrow) / 2
	end
	local function walk(l: any): number
		return if l.wide then g.sidewalk.wide else g.sidewalk.narrow
	end
	-- the outermost line of each side, the side the links leave it by (-1: toward lower x / z)
	local outer, away = {}, { n = -1, s = 1, w = -1, e = 1 }
	for _, l in lines do
		local k = if l.ew then { "n", "s" } else { "w", "e" }
		if not outer[k[1]] or l.at < outer[k[1]].at then outer[k[1]] = l end
		if not outer[k[2]] or l.at > outer[k[2]].at then outer[k[2]] = l end
	end
	-- where l's sidewalk on side s ends at its end `dir` (-1 = lo, 1 = hi), along l
	local function endAt(l: any, s: number, dir: number): number
		local v = if dir < 0 then l.lo else l.hi
		if l.join == (if dir < 0 then "lo" else "hi") then
			return v - dir * g.joinClear
		end
		for _, m in lines do
			if m.ew ~= l.ew and math.abs(m.at - v) < EPS and l.at >= m.lo - EPS and l.at <= m.hi + EPS then
				-- m ends here too (a corner) on l's side `corner`: l's other side is the outer one
				local corner = if math.abs(m.lo - l.at) < EPS then 1 elseif math.abs(m.hi - l.at) < EPS then -1 else 0
				if corner ~= 0 and s == -corner then
					return m.at + dir * (half(m) + (if l.own then walk(m) else 0))
				end
				return m.at - dir * (half(m) + (if l.own then 0 else walk(m)))
			end
		end
		return v
	end
	local rects = {}
	for _, l in lines do
		local h, w = half(l), walk(l)
		for _, s in { -1, 1 } do
			-- the breaks: each street crossing l or ending on it from side s, each link leaving l's side s
			local cuts = {}
			for _, m in lines do
				if m.ew ~= l.ew and m.at > l.lo + EPS and m.at < l.hi - EPS and l.at >= m.lo - EPS and l.at <= m.hi + EPS then
					local from = if math.abs(m.lo - l.at) < EPS then 1 elseif math.abs(m.hi - l.at) < EPS then -1 else 0
					if from == 0 or from == s then
						local r = half(m) + (if l.own then 0 else walk(m))
						table.insert(cuts, { m.at - r, m.at + r })
					end
				end
			end
			for side, list in g.links or {} do
				if outer[side] == l and away[side] == s then
					for _, k in list do table.insert(cuts, { k.at - k.width / 2, k.at + k.width / 2 }) end
				end
			end
			-- (g.diagonal.cuts, the west's diagonal avenue: the stretch of this line's strip on side s that its deck lies on)
			for _, c in (if g.diagonal then g.diagonal.cuts else {}) do
				if c.ew == l.ew and math.abs(c.at - l.at) < EPS and c.side == s and c.lo >= l.lo and c.hi <= l.hi then table.insert(cuts, { c.lo, c.hi }) end
			end
			table.sort(cuts, function(p, q) return p[1] < q[1] end)
			local a0, a1 = endAt(l, s, -1), endAt(l, s, 1)
			local c0, c1 = if s > 0 then l.at + h else l.at - (h + w), if s > 0 then l.at + (h + w) else l.at - h
			-- (contract U1) an end on the ring street: the strip's two edges where they meet the ring's sidewalk
			if ring then
				for _, e in { { l.ringLo, -1 }, { l.ringHi, 1 } } do
					if e[1] then
						local near = if e[2] < 0 then l.lo else l.hi
						local p0, seg0 = ring.cross(l.ew, c0, near)
						local p1, seg1 = ring.cross(l.ew, c1, near)
						assert(seg0 == seg1, ("a strip of the line at %.0f meets the ring street's sidewalk across one of its corners"):format(l.at))
						local far = if e[2] < 0 then math.max(p0, p1) else math.min(p0, p1)
						if e[2] < 0 then a0 = far else a1 = far end
						if math.abs(p0 - p1) > 0.01 then
							local nearC, nearA, farC = if p0 ~= far then c0 else c1, if p0 ~= far then p0 else p1, if p0 ~= far then c1 else c0
							local function P(across: number, along: number): Vector3
								return if l.ew then V3(along, 0, across) else V3(across, 0, along)
							end
							table.insert(tris, { P(nearC, nearA), P(farC, far), P(nearC, far) })
						end
					end
				end
			end
			local function piece(p0: number, p1: number)
				local r = if l.ew then { p0, p1, c0, c1 } else { c0, c1, p0, p1 }
				assert(r[2] - r[1] > 0.1 and r[4] - r[3] > 0.1 and math.max(r[2] - r[1], r[4] - r[3]) <= 2048, "a sidewalk out of a part's size range")
				table.insert(rects, r)
			end
			local from = a0
			for _, c in cuts do
				local to = math.min(c[1], a1)
				if to - from > 0.1 then piece(from, to) end
				from = math.max(from, c[2])
			end
			if a1 - from > 0.1 then piece(from, a1) end
		end
	end
	return rects, tris, if ring then ring.quads else {}
end

local out = {}
local plans = {}
for _, g in W.Grids do
	local roadTop
	for _, ch in W.Chains do
		if ch.district == g.district then
			roadTop = ch.pts[1].Y + W.TOP -- (a grid is level: every street at one height)
			break
		end
	end
	assert(roadTop, "layout: no chain with district " .. g.district)
	local rects, tris, quads = sidewalks(g)
	local area = 0
	for _, r in rects do area += (r[2] - r[1]) * (r[4] - r[3]) end
	table.insert(plans, { g = g, rects = rects, tris = tris, quads = quads, top = roadTop + RISE, bottom = g.ground - 1 }) -- (a stud into the ground: no gap under its outer edge)
	table.insert(out, ("grid %s: %d sidewalk parts, %.0f square studs, top %.2f on a %.2f road"):format(g.tag, #rects, area, roadTop + RISE, roadTop))
	if #tris + #quads > 0 then -- (contract U1)
		local more = 0
		for _, t in tris do more += math.abs((t[2].X - t[1].X) * (t[3].Z - t[1].Z) - (t[3].X - t[1].X) * (t[2].Z - t[1].Z)) / 2 end
		for _, q in quads do
			local a, b, c, d = q[1], q[2], q[3], q[4]
			more += math.abs((b.X - a.X) * (d.Z - a.Z) - (d.X - a.X) * (b.Z - a.Z)) / 2 + math.abs((d.X - a.X) * (c.Z - a.Z) - (c.X - a.X) * (d.Z - a.Z)) / 2
		end
		out[#out] ..= ("; and %d strip-end triangles and %d pieces along its ring street (%d wedges), %.0f square studs"):format(#tris, #quads, 2 * #tris + 4 * #quads, more)
	end
end
if mode == "dry" then
	table.insert(out, 1, "DRY RUN (nothing built)")
	return table.concat(out, "\n")
end
C.waypoint("Before " .. C.label .. " sidewalks")
for _, p in plans do
	local f = C.own(C.landRoot(), "Sidewalks" .. p.g.tag)
	for _, r in p.rects do
		L.part(C.with(PAVE, { Size = V3(r[2] - r[1], p.top - p.bottom, r[4] - r[3]),
			CFrame = CFrame.new((r[1] + r[2]) / 2, (p.top + p.bottom) / 2, (r[3] + r[4]) / 2), Parent = f }))
	end
	-- (contract U1) the triangles and the ring's pieces: their tops at the sidewalks' top, as deep as the rects
	local up = V3(0, p.top, 0)
	local props = C.with(PAVE, { Parent = f })
	for _, t in p.tris do L.triangle(t[1] + up, t[2] + up, t[3] + up, p.top - p.bottom, props) end
	for _, q in p.quads do
		L.triangle(q[1] + up, q[2] + up, q[4] + up, p.top - p.bottom, props)
		L.triangle(q[1] + up, q[4] + up, q[3] + up, p.top - p.bottom, props)
	end
end
C.waypoint(C.label .. " sidewalks")
table.insert(out, 1, "APPLIED into Map.MXLand.Sidewalks<tag>")
return table.concat(out, "\n")
