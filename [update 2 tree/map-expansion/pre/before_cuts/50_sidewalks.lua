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
					wide = l.wide == true, join = if l.join then (if l.from < l.to then "lo" else "hi") else nil })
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

-- one grid's sidewalks as rects { x0, x1, z0, z1 }
local function sidewalks(g: any): { { number } }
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
			table.sort(cuts, function(p, q) return p[1] < q[1] end)
			local a0, a1 = endAt(l, s, -1), endAt(l, s, 1)
			local c0, c1 = if s > 0 then l.at + h else l.at - (h + w), if s > 0 then l.at + (h + w) else l.at - h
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
	return rects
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
	local rects = sidewalks(g)
	local area = 0
	for _, r in rects do area += (r[2] - r[1]) * (r[4] - r[3]) end
	table.insert(plans, { g = g, rects = rects, top = roadTop + RISE, bottom = g.ground - 1 }) -- (a stud into the ground: no gap under its outer edge)
	table.insert(out, ("grid %s: %d sidewalk parts, %.0f square studs, top %.2f on a %.2f road"):format(g.tag, #rects, area, roadTop + RISE, roadTop))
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
end
C.waypoint(C.label .. " sidewalks")
table.insert(out, 1, "APPLIED into Map.MXLand.Sidewalks<tag>")
return table.concat(out, "\n")
