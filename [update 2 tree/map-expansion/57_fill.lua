-- map-expansion/57_fill.lua: a grid's street fronts filled with THE MAIN AREA'S OWN BUILDINGS (the user, 2026-11-21, of
-- the first sample: "only good building is the builkding you ported from main area"; "look more like buildings from
-- main area and are detailed like that"): Downtown's catalogue (build/map/city.lua: the City Building Pack and the
-- Modular Kit prefabs in ServerStorage.MapProps.Buildings) laid by the game's own L.realBuilding, each standing as City
-- 2's kit stands a building (clear of roads, shore and each other; base on the highest ground under it, a Foundation
-- where the ground is not level; footprint kept as C2Rect). Solid, anchored, RideWall (80_ridewalls.lua measures them).
-- A STYLE PER CITY (the user, of the first fill: "the cities arent good -> they look the exact same copies of each
-- other"): which buildings, how large, how tall, the walls' colours, what is added:
--   beach  (Coral Key)    low-rise, pastel walls and white trims, palms along the kerbs
--   strip  (Jackpot City) big hotel blocks on the Strip, dark walls, a neon band round every roof and a neon sign slab on
--                         the tall ones, palms along the kerbs
--   town   (the towns)    small buildings in warm colours, a few trees
-- Written directly by the planning session under the user's one-hour deadline: simple on purpose.
--   C.run("57_fill.lua", mode, tag)   tag = a W.Grids entry's tag of the region (_G.MX_REGION); mode "dry" | "apply" | "undo"
--   | "trees" | "dry-trees"
--   Owns Map.MXBuildings.Fill<tag> and Map.MXLand.Palms<tag>. "apply" again replaces them. Progress: _G.MX_Fill.
--   "trees" (contract T, 2026-11-22): takes out and plants again ONLY the grid's kerb trees (Map.MXLand.Palms<tag>),
--   leaving its buildings as they stand; "dry-trees" = their plan, nothing written. Both dry modes leave the kerb plan
--   in _G.MX_FillKerb ({ x, z, top } each) for whoever checks it.
-- THE KERB TREES (contract T): on the sidewalks 50_sidewalks.lua lays (the same grid data, the same rectangles: a copy
-- of its sidewalks() below), on each strip's road-side half: the trunk's foot KERB.inset in from the deck's edge, every
-- ST.palms (ST.trees) studs, centred in each strip piece; none within KERB.clear of any deck of the region (W.roadGap),
-- none across a diagonal avenue (grid.diagonal), none at a crossing's corner, in the park, on a lot in TAKEN or near the
-- shore. At planting ("apply" / "trees") each stands on the Sidewalk part a ray finds under it (no Sidewalk = no tree),
-- and is dropped if a small box round its foot holds a part of Map.Roads named Deck or Barrier or anything under
-- Map.Roads.SlipRoads, if something already stands on its spot (a lamp, a pole, a sign), or if a solid part of it (trunk,
-- branches) reaches over its street's lanes at a car's height, whichever way it is turned. In snow (style "summit") the game's pine: a Model named Pine / Pine<n> anywhere under
-- ServerStorage.MapProps (build/map/npprops.lua makes MapProps.NorthPole.Pine1 and .Pine2); with none there, no kerb
-- trees at all.
local C, mode, tag = ...
assert(mode == "dry" or mode == "apply" or mode == "undo" or mode == "trees" or mode == "dry-trees", "mode: dry | apply | undo | trees | dry-trees")
local TREES = mode == "trees" or mode == "dry-trees" -- (the kerb trees only: no building is planned or touched)
local map = C.map
local W = C.world()
-- (2026-11-22, contract U1) a region with no terrain under its streets (W.noTerrain: the sky city on its rock): the
-- ground under a building (the kit's span(): its base on the highest ground under it, a Foundation where it is not
-- level) is the layout's W.height, not a ray at the terrain (the sea floor 440 under the rock)
if W.noTerrain then
	C.groundY = function(x: number, z: number): number?
		return (W.height(x, z))
	end
end
local L = C.lib()
local V3 = Vector3.new
local RGB = Color3.fromRGB
local grid
for _, g in W.Grids or {} do
	if g.tag == tag then grid = g end
end
assert(grid, "no grid tagged " .. tostring(tag) .. " in this region's layout")
local NAME, PALMS = "Fill" .. tag, "Palms" .. tag
local root = map:FindFirstChild("MXBuildings")
local land = L.folder(map, "MXLand")
if mode == "undo" or mode == "apply" then
	C.waypoint("Before MX fill " .. NAME .. " (" .. mode .. ")")
	local f = root and root:FindFirstChild(NAME)
	local p = land:FindFirstChild(PALMS)
	if f then f:Destroy() end
	if p then p:Destroy() end
	if mode == "undo" then
		C.waypoint("MX fill " .. NAME .. " (undo)")
		return if f then "Map.MXBuildings." .. NAME .. " removed" else "nothing to remove"
	end
end
local kit = if TREES then nil else C.city2("55_buildings.lua", "kit")
local BL = game:GetService("ServerStorage").MapProps.Buildings
local FALL = game:GetService("ServerStorage").MapProps.Fall
local GREENS = { RGB(58, 132, 62), RGB(72, 150, 70), RGB(48, 118, 66), RGB(86, 158, 78) } -- a palm's fronds (L.fallTree's own palette is autumn)
local PACK9 = { "building_01", "building_02", "building_03", "building_04", "building_05", "building_07", "building_08", "building_09", "building_12" }
local STYLES = {
	beach = {
		pack = { names = PACK9, s0 = 0.42, s1 = 0.56, weight = 3 }, small = { names = { "A", "B", "C", "E", "F", "G", "M" }, s0 = 0.9, s1 = 1.05, weight = 0.45 },
		maxH = 125, tall = 0.1, palms = 105,
		walls = { RGB(255, 170, 150), RGB(165, 228, 205), RGB(165, 208, 242), RGB(246, 226, 172), RGB(246, 243, 236), RGB(255, 204, 164), RGB(208, 190, 236), RGB(255, 190, 205) },
		trim = RGB(248, 246, 240),
	},
	strip = {
		pack = { names = PACK9, s0 = 0.62, s1 = 0.8, weight = 3, big = 1.3 }, small = { names = { "A", "B", "E", "F" }, s0 = 0.95, s1 = 1.1, weight = 0.15 },
		tallNames = { "H", "I", "J", "K" }, tallWeight = 0.5, maxH = 400, tall = 0.9, palms = 120,
		walls = { RGB(38, 34, 58), RGB(24, 30, 52), RGB(52, 28, 48), RGB(30, 30, 36), RGB(64, 44, 30), RGB(20, 40, 46) },
		trim = RGB(22, 22, 28),
		neon = { RGB(255, 60, 170), RGB(60, 220, 255), RGB(255, 196, 60), RGB(255, 110, 50), RGB(150, 100, 255), RGB(80, 255, 150) },
	},
	-- NEON HARBOR (2026-11-21, the closer world): the tallest city: mostly towers, cold dark glass and steel, neon only in
	-- cold colours (Jackpot City's is warm), big blocks on the boulevards
	harbor = {
		pack = { names = PACK9, s0 = 0.5, s1 = 0.74, weight = 3, big = 1.25 }, small = { names = { "A", "B", "E", "F" }, s0 = 1.0, s1 = 1.15, weight = 0.03 },
		tallNames = { "H", "I", "J", "K" }, tallWeight = 0.06, maxH = 520, tall = 1.0, palms = 150,
		walls = { RGB(22, 34, 56), RGB(28, 46, 62), RGB(40, 48, 60), RGB(18, 26, 40), RGB(34, 58, 70), RGB(48, 52, 72) },
		trim = RGB(16, 22, 32),
		neon = { RGB(60, 220, 255), RGB(70, 130, 255), RGB(150, 100, 255), RGB(60, 255, 210), RGB(120, 180, 255) },
	},
	-- SUMMIT CITY: a mountain town in snow: low and mid rise, pale stone and dark timber, dark trim, no neon
	summit = {
		pack = { names = PACK9, s0 = 0.45, s1 = 0.6, weight = 3 }, small = { names = { "A", "C", "E", "G", "M" }, s0 = 0.85, s1 = 1.0, weight = 0.3 },
		maxH = 140, tall = 0.2, trees = 190,
		walls = { RGB(232, 236, 240), RGB(176, 184, 196), RGB(120, 96, 80), RGB(92, 70, 58), RGB(200, 206, 212), RGB(150, 120, 98) },
		trim = RGB(60, 48, 42),
	},
	town = {
		pack = { names = PACK9, s0 = 0.3, s1 = 0.4, weight = 3 }, small = { names = { "M", "G" }, s0 = 0.75, s1 = 0.9, weight = 0.12 },
		maxH = 70, tall = 0, trees = 150, houses = 14,
		walls = { RGB(196, 120, 96), RGB(214, 190, 150), RGB(160, 128, 104), RGB(226, 214, 196), RGB(150, 160, 150), RGB(190, 150, 110) },
		trim = RGB(236, 230, 220),
	},
	-- (2026-11-22, contract U1) CLOUD NINE (tag SK), the city on its floating rock: low and mid rise (at most 120: the
	-- clouds round its rim reach to y 470, the streets are at 420), pale stone and warm white walls with gold-ochre trim,
	-- no neon, no kerb trees (no palms / trees: none planned)
	sky = {
		pack = { names = PACK9, s0 = 0.42, s1 = 0.62, weight = 3 }, small = { names = { "A", "B", "C", "E", "F", "G", "M" }, s0 = 0.85, s1 = 1.0, weight = 0.35 },
		maxH = 120, tall = 0.15,
		walls = { RGB(236, 230, 216), RGB(226, 218, 200), RGB(246, 240, 228), RGB(214, 206, 188), RGB(250, 245, 234), RGB(232, 222, 204) },
		trim = RGB(196, 152, 66),
	},
}
local styleName = if tag == "C" then "beach" elseif tag == "J" then "strip" elseif tag == "NH" then "harbor" elseif tag == "SK" then "sky" -- (SK: contract U1)
	elseif string.sub(tag, 1, 1) == "E" then "summit" else "town"
local ST = STYLES[styleName]
-- LOTS TAKEN (x0, x1, z0, z1): the garage-bank session's banks (its note bank-lots-for-map-session.md, 2026-11-21:
-- Map.Banks.jackpot.Bank 46 x 77 fronting the Strip's west sidewalk; Map.Banks.coral.Bank 46 x 77 facing north).
-- A later bank or store lot: one more row here. (No building and no kerb tree on one.)
local TAKEN = {
	J = { { 282, 359, -5649, -5603 }, { 690, 769, -6084, -6030 }, { 908, 997, -6885, -6796 } }, -- (the bank; two store lots offered 2026-11-22: J_100, J_069)
	C = { { 7306, 7352, 6090, 6167 }, { 7486, 7571, 5621, 5683 } }, -- (the bank; one store lot offered 2026-11-22: C_273)
	-- (offered to the bank session 2026-11-22, its note store-lots-from-map-session.md: a bank lot, then store lots)
	NH = { { -13860, -13741, -1658, -1559 }, { -13054, -12972, -2484, -2428 }, { -12795, -12706, -1172, -1083 } }, -- (NH_166; NH_208, NH_256)
	EW = { { 15578, 15645, 64, 154 }, { 15356, 15419, 491, 554 } }, -- (EW_033; EW_044)
	EE = { { 18436, 18502, 476, 542 } }, -- (EE_045)
	-- (2026-11-22, contract U1) Cloud Nine: THE PARACHUTE SHOP's lot (phase 2), 60 x 60, on the middle avenue (Cloud Nine's
	-- boulevard x 2,000) at the city's middle, its east side between the two streets, its front on the avenue's sidewalk
	-- line + the setback (x 2,046), facing west
	SK = { { 2046, 2106, 4660, 4720 } },
}

----------------------------------------------------------------------------------------
-- THE KERB TREES' PLAN (contract T, 2026-11-22). Until then the trees stood on lines of their own (each grid line's
-- centre +- its half width + 4, every step between the grid's ends), checked only against W.roadGap >= 2: 4 studs off
-- a deck's edge, at the sidewalk's very kerb, so a tree whose solid parts reach 4+ studs out (a Tree1's Trunk mesh
-- carries solid branches up to 17 out: src/Shared/PropConfig.lua's "Tree tops" note) reached over the lanes; and
-- L.fallTree stood each on whatever its ray from y 700 met first (a lamp head, a sign). Now the trees stand on the
-- sidewalks themselves, and each is tested where it stands.
----------------------------------------------------------------------------------------
local KERB = {
	inset = 6.5, -- the trunk's foot from the deck's edge, across the sidewalk (12 wide beside a street, 14 beside a boulevard)
	clear = 6, -- no deck of the region nearer the foot than this (the contract's 6)
	corner = 8, -- none nearer a crossing street's sidewalk than this, along the strip (the corners: lights, signs, turns)
	ends = 8, -- none nearer a strip piece's end than this
	rise = 0.4, -- 50_sidewalks.lua's RISE: a sidewalk's top over the road's (the plan's height; planting reads the part)
	scale = { 0.95, 1.35 }, -- each tree's scale (as before)
	pine = { 0.3, 0.42 }, -- a pine's scale (the planning session, 2026-11-22: MapProps.NorthPole.Pine1 / Pine2 stand 95 and 109 tall, 47 and 60 across: a kerb tree is 29 .. 46)
	-- the lanes a planted tree must keep out of (its solid parts: trunk and branches; leaves do not collide): rays across
	-- its street toward the kerb, from `lanes` in from the deck's edge to the edge, every 2 studs `along` either way of
	-- the tree, at each height of `up` over the road (a car's: 90_check.lua's car box is 1.6 .. 6.6 over it)
	lanes = 16, along = 24, up = { 1.5, 3, 4.5, 6, 7.5 },
}
-- distance from (x, z) to the segment (ax, az) - (bx, bz)
local function segD(ax: number, az: number, bx: number, bz: number, x: number, z: number): number
	local dx, dz = bx - ax, bz - az
	local l2 = dx * dx + dz * dz
	local u = if l2 > 0 then math.clamp(((x - ax) * dx + (z - az) * dz) / l2, 0, 1) else 0
	return math.sqrt((ax + dx * u - x) ^ 2 + (az + dz * u - z) ^ 2)
end
-- A COPY OF 50_sidewalks.lua's linesOf() and sidewalks() (KEEP THE TWO IN STEP): a grid's streets as lines and its
-- sidewalk strips as pieces, each piece with its line `l`, its side `s` (-1 toward lower x / z), its stretch along the
-- line p0 .. p1, the line's half width `h` and its sidewalk's width `w`.
local function walkLines(g: any): { any }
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
local WEPS = 0.01
local function walkPieces(g: any, lines: { any }): { any }
	local function half(l: any): number
		return (if l.wide then g.widths.wide else g.widths.narrow) / 2
	end
	local function walk(l: any): number
		return if l.wide then g.sidewalk.wide else g.sidewalk.narrow
	end
	local outer, away = {}, { n = -1, s = 1, w = -1, e = 1 }
	for _, l in lines do
		local k = if l.ew then { "n", "s" } else { "w", "e" }
		if not outer[k[1]] or l.at < outer[k[1]].at then outer[k[1]] = l end
		if not outer[k[2]] or l.at > outer[k[2]].at then outer[k[2]] = l end
	end
	local function endAt(l: any, s: number, dir: number): number
		local v = if dir < 0 then l.lo else l.hi
		if l.join == (if dir < 0 then "lo" else "hi") then
			return v - dir * g.joinClear
		end
		for _, m in lines do
			if m.ew ~= l.ew and math.abs(m.at - v) < WEPS and l.at >= m.lo - WEPS and l.at <= m.hi + WEPS then
				local corner = if math.abs(m.lo - l.at) < WEPS then 1 elseif math.abs(m.hi - l.at) < WEPS then -1 else 0
				if corner ~= 0 and s == -corner then
					return m.at + dir * (half(m) + (if l.own then walk(m) else 0))
				end
				return m.at - dir * (half(m) + (if l.own then 0 else walk(m)))
			end
		end
		return v
	end
	local pieces = {}
	for _, l in lines do
		local h, w = half(l), walk(l)
		for _, s in { -1, 1 } do
			local cuts = {}
			for _, m in lines do
				if m.ew ~= l.ew and m.at > l.lo + WEPS and m.at < l.hi - WEPS and l.at >= m.lo - WEPS and l.at <= m.hi + WEPS then
					local from = if math.abs(m.lo - l.at) < WEPS then 1 elseif math.abs(m.hi - l.at) < WEPS then -1 else 0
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
			for _, c in (if g.diagonal then g.diagonal.cuts else {}) do
				if c.ew == l.ew and math.abs(c.at - l.at) < WEPS and c.side == s and c.lo >= l.lo and c.hi <= l.hi then table.insert(cuts, { c.lo, c.hi }) end
			end
			table.sort(cuts, function(p, q) return p[1] < q[1] end)
			local a0, a1 = endAt(l, s, -1), endAt(l, s, 1)
			local function piece(p0: number, p1: number)
				table.insert(pieces, { l = l, s = s, p0 = p0, p1 = p1, h = h, w = w })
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
	return pieces
end
-- the kerb trees' kinds: in snow the game's pine (any Model named Pine / Pine<n> under ServerStorage.MapProps), else as
-- before: palms where the style has palms, else the fall trees Tree1 / Tree3
local PINES = {}
if styleName == "summit" then
	local props = game:GetService("ServerStorage"):FindFirstChild("MapProps")
	for _, d in (if props then props:GetDescendants() else {}) do
		if d:IsA("Model") and string.match(d.Name, "^Pine%d*$") then table.insert(PINES, d) end
	end
	table.sort(PINES, function(a, b) return if a.Name ~= b.Name then a.Name < b.Name else a:GetFullName() < b:GetFullName() end)
end
local step = ST.palms or ST.trees
local kerbNote = ""
if styleName == "summit" then
	if #PINES == 0 then
		step = nil
		kerbNote = " (snow, and no Model named Pine / Pine<n> under ServerStorage.MapProps: none)"
	else
		local names = {}
		for _, p in PINES do table.insert(names, p.Name) end
		kerbNote = " (snow: the pines " .. table.concat(names, ", ") .. ")"
	end
end
local kerb, kerbWhy = {}, {}
if step then
	local lines = walkLines(grid)
	local top -- (50_sidewalks.lua's: a grid is level, its sidewalks KERB.rise over its first street's top)
	for _, ch in W.Chains do
		if ch.district == grid.district then
			top = ch.pts[1].Y + W.TOP + KERB.rise
			break
		end
	end
	local function halfOf(m: any): number
		return (if m.wide then grid.widths.wide else grid.widths.narrow) / 2
	end
	local function walkOf(m: any): number
		return if m.wide then grid.sidewalk.wide else grid.sidewalk.narrow
	end
	local park = grid.park
	for _, r in walkPieces(grid, lines) do
		local l = r.l
		local across = l.at + r.s * (r.h + KERB.inset)
		local room = r.p1 - r.p0 - 2 * KERB.ends
		if r.w < KERB.inset + 2 or room < 0 then continue end
		local n = math.floor(room / step) + 1
		local mid = (r.p0 + r.p1) / 2
		for k = 0, n - 1 do
			local t = mid + (k - (n - 1) / 2) * step
			local x, z = if l.ew then t else across, if l.ew then across else t
			local why
			-- a crossing: every street of the other way whose line reaches this one, its deck and sidewalk + KERB.corner
			for _, m in lines do
				if m.ew ~= l.ew and l.at >= m.lo - 1 and l.at <= m.hi + 1 and math.abs(t - m.at) < halfOf(m) + walkOf(m) + KERB.corner then
					why = "a crossing's corner"
					break
				end
			end
			if not why and grid.diagonal then
				for _, d in grid.diagonal.legs do
					if segD(d.x0, d.z0, d.x1, d.z1, x, z) < grid.diagonal.width / 2 + KERB.clear then
						why = "the diagonal avenue"
						break
					end
				end
			end
			if not why and W.roadGap(x, z) < KERB.clear then why = "a deck within " .. KERB.clear end
			if not why and park and x > park.x0 and x < park.x1 and z > park.z0 and z < park.z1 then why = "the park" end
			if not why then
				for _, tk in TAKEN[tag] or {} do
					if x > tk[1] - 2 and x < tk[2] + 2 and z > tk[3] - 2 and z < tk[4] + 2 then why = "a taken lot" end
				end
			end
			if not why and W.sdf(x, z) >= -20 then why = "the shore" end
			if why then
				kerbWhy[why] = (kerbWhy[why] or 0) + 1
			else
				-- (ax, az: the way to its street, across the strip)
				table.insert(kerb, { x = x, z = z, top = top, ax = if l.ew then 0 else -r.s, az = if l.ew then -r.s else 0 })
			end
		end
	end
end
local function whyText(t: { [string]: number }): string
	local list = {}
	for k, v in t do table.insert(list, ("%d %s"):format(v, k)) end
	table.sort(list)
	return if #list == 0 then "none" else table.concat(list, ", ")
end
local kerbLine = ("kerb trees: %d planned%s, %.1f in from the deck's edge%s; left out of the plan: %s"):format(#kerb, kerbNote, KERB.inset,
	if step then ", every " .. tostring(step) else "", whyText(kerbWhy))
-- PLANTING the plan (in the task of "apply" or "trees"): the grid's Palms folder taken out and made again; each tree on
-- the Sidewalk part under it, or dropped (the reasons counted); its own Random (the same trees whichever mode plants)
local function plantKerb(state: any, before: number): string
	local old = land:FindFirstChild(PALMS)
	if old then old:Destroy() end
	if #kerb == 0 then return "0 kerb trees planted" .. kerbNote end
	local walks = land:FindFirstChild("Sidewalks" .. tag)
	if not walks then return ("0 kerb trees planted: no Map.MXLand.Sidewalks%s to stand them on (50_sidewalks.lua first)"):format(tag) end
	local roads = map:FindFirstChild("Roads")
	local slips = roads and roads:FindFirstChild("SlipRoads")
	local pf = L.folder(land, PALMS)
	local trng = Random.new(5702 + #tag * 97 + string.byte(tag, 1) + (string.byte(tag, 2) or 0) * 13)
	local down = RaycastParams.new()
	down.FilterType = Enum.RaycastFilterType.Include
	down.FilterDescendantsInstances = { walks }
	local onRoads = OverlapParams.new()
	onRoads.FilterType = Enum.RaycastFilterType.Include
	onRoads.FilterDescendantsInstances = if roads then { roads } else {}
	local onMap = OverlapParams.new()
	onMap.FilterType = Enum.RaycastFilterType.Include
	onMap.FilterDescendantsInstances = { map }
	local function roadIn(cf: CFrame, size: Vector3): boolean
		if not roads then return false end
		for _, p in workspace:GetPartBoundsInBox(cf, size, onRoads) do
			if p.Name == "Deck" or p.Name == "Barrier" or (slips ~= nil and p:IsDescendantOf(slips)) then return true end
		end
		return false
	end
	local why = {}
	local function drop(w: string)
		why[w] = (why[w] or 0) + 1
	end
	local planted, t0 = 0, os.clock()
	for n, k in kerb do
		local hit = workspace:Raycast(V3(k.x, (k.top or 0) + 60, k.z), V3(0, -160, 0), down)
		if not hit or hit.Instance.Name ~= "Sidewalk" then
			drop("no Sidewalk under it")
		elseif roadIn(CFrame.new(k.x, hit.Position.Y + 3, k.z), V3(2 * KERB.clear, 10, 2 * KERB.clear)) then
			drop("a road part within " .. KERB.clear)
		else
			local top = hit.Position.Y
			local busy = false
			for _, p in workspace:GetPartBoundsInBox(CFrame.new(k.x, top + 4, k.z), V3(3, 7, 3), onMap) do
				if p.Name ~= "Sidewalk" and (p.CanCollide or p.Transparency < 1) then
					busy = true
					break
				end
			end
			if busy then
				drop("something stands there")
			else
				local proto = if #PINES > 0 then PINES[trng:NextInteger(1, #PINES)]
					elseif ST.palms and FALL:FindFirstChild("Palm") then FALL.Palm
					elseif trng:NextNumber() < 0.6 then FALL.Tree1 else FALL.Tree3
				local sc = if #PINES > 0 then trng:NextNumber(KERB.pine[1], KERB.pine[2]) else trng:NextNumber(KERB.scale[1], KERB.scale[2])
				local foot = V3(k.x, top - (L.EMBED[proto.Name] or 0.5) * sc, k.z)
				local yaw = trng:NextNumber(0, math.pi * 2)
				local m = L.place(proto, foot, yaw, sc, pf)
				-- crowns as L.fallTree colours them (a pine keeps its own snowy look)
				local pal = if #PINES > 0 then nil elseif proto.Name == "Palm" then GREENS else L.C.Fall
				local base = if pal then pal[trng:NextInteger(1, #pal)] else nil
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") then
						d.CastShadow = false
						if base and d.Name == "Foliage" then
							local j = trng:NextNumber(-0.08, 0.08)
							d.Color = Color3.new(math.clamp(base.R + j, 0, 1), math.clamp(base.G + j * 0.8, 0, 1), math.clamp(base.B + j * 0.5, 0, 1))
						end
					end
				end
				-- none of its solid parts over its street's lanes at a car's height (KERB.lanes / along / up: rays at the tree
				-- alone, so its real geometry counts, not its trunk mesh's box, which holds every branch up to the crown);
				-- else turned square to the grid both ways and at 45 degrees before it is given up
				local probe = RaycastParams.new()
				probe.FilterType = Enum.RaycastFilterType.Include
				probe.FilterDescendantsInstances = { m }
				local road = top - KERB.rise
				local function reaches(): boolean
					local inX, inZ = k.x + k.ax * (KERB.inset + KERB.lanes), k.z + k.az * (KERB.inset + KERB.lanes)
					local back = V3(-k.ax, 0, -k.az) * KERB.lanes
					for a = -KERB.along, KERB.along, 2 do
						for _, h in KERB.up do
							if workspace:Raycast(V3(inX - k.az * a, road + h, inZ + k.ax * a), back, probe) then return true end
						end
					end
					return false
				end
				local reach = reaches()
				for _, turn in { 0, math.pi / 2, math.pi / 4, 3 * math.pi / 4 } do
					if not reach then break end
					m:PivotTo(CFrame.new(foot) * CFrame.Angles(0, turn, 0))
					reach = reaches()
				end
				if reach then
					m:Destroy()
					drop("it reaches over its street's lanes")
				else
					m:SetAttribute("MX", true)
					m:SetAttribute("Kerb", true)
					planted += 1
				end
			end
		end
		state.done = before + n
		if os.clock() - t0 > 0.02 then
			task.wait()
			t0 = os.clock()
		end
	end
	return ("%d kerb trees planted of %d planned; dropped at planting: %s"):format(planted, #kerb, whyText(why))
end
if TREES then
	_G.MX_FillKerb = kerb
	if mode == "dry-trees" then return "DRY RUN (nothing planted)\n" .. NAME .. " (" .. styleName .. ") " .. kerbLine end
	local tstate = { done = 0, total = #kerb, finished = false, err = nil, report = nil }
	_G.MX_Fill = tstate
	task.spawn(function()
		local ok, err = pcall(function()
			C.waypoint("Before MX kerb trees " .. PALMS)
			tstate.report = NAME .. " (" .. styleName .. ") " .. kerbLine .. "\n" .. plantKerb(tstate, 0)
			C.waypoint("MX kerb trees " .. PALMS)
		end)
		if not ok then tstate.err = tostring(err) end
		tstate.finished = true
	end)
	return "kerb trees started: " .. #kerb .. " planned; poll _G.MX_Fill"
end

local CAT = {}
local function add(folder: Instance, set: any, extra: any?)
	for _, n in set.names do
		local p = folder:FindFirstChild(n)
		if p then table.insert(CAT, { proto = p, s0 = set.s0, s1 = set.s1, weight = set.weight, big = set.big, isPack = folder == BL.Pack }) end
	end
end
add(BL.Pack, ST.pack)
add(BL.Prefab, ST.small)
if ST.tallNames then add(BL.Prefab, { names = ST.tallNames, s0 = 0.8, s1 = 0.95, weight = ST.tallWeight }) end
-- THE HOUSE (towns): the house of the user's reference map "New Hampshire.rbxl" (its 1SG_House1: "new hampshire build
-- open also has good builds"), brought over as a shell: its furniture, lights and seats out (268 parts of 540), no
-- script; ServerStorage.MXKit.House, its pivot at the foot, looking out of its front. At most ST.houses a grid.
local MXKIT = game:GetService("ServerStorage"):FindFirstChild("MXKit")
local HOUSE = MXKIT and MXKIT:FindFirstChild("House")
local houses = 0
if ST.houses and HOUSE then
	table.insert(CAT, { proto = HOUSE, s0 = 0.8, s1 = 0.8, weight = 9, isHouse = true }) -- (x0.8: 50 x 59, a town lot's depth)
end
for _, c in CAT do
	local p = c.proto
	local _, size = p:GetBoundingBox()
	c.w, c.d, c.h = p:GetAttribute("Width") or size.X, p:GetAttribute("Depth") or size.Z, p:GetAttribute("Height") or size.Y
	c.parts = C.count(p)
end
local SETBACK, GAP = 6, 14
-- the grid's lines: xs (north-south streets) and zs (east-west), each { at, wide }; where the grid's box reaches past
-- its outermost street (a town's main street has open ends) the box's edge counts as a line with no street on it
local xs, zs = {}, {}
if grid.runs then
	local a, b = grid.runs, grid.crosses
	if grid.axis ~= "z" then a, b = b, a end
	for _, r in a do table.insert(xs, { at = r.at, wide = r.wide == true }) end
	for _, r in b do table.insert(zs, { at = r.at, wide = r.wide == true }) end
else
	for i, x in grid.xs do table.insert(xs, { at = x, wide = grid.wideX[i] == true }) end
	for k, z in grid.zs do table.insert(zs, { at = z, wide = grid.wideZ[k] == true }) end
end
if grid.box then
	local bx0, bx1 = math.min(grid.box[1], grid.box[3]), math.max(grid.box[1], grid.box[3])
	local bz0, bz1 = math.min(grid.box[2], grid.box[4]), math.max(grid.box[2], grid.box[4])
	local function edge(list: { any }, at: number)
		for _, l in list do
			if math.abs(l.at - at) < 60 then return end
		end
		table.insert(list, { at = at, wide = false, open = true })
	end
	edge(xs, bx0)
	edge(xs, bx1)
	edge(zs, bz0)
	edge(zs, bz1)
end
local function uniq(list: { any }): { any }
	table.sort(list, function(p, q) return p.at < q.at end)
	local out = {}
	for _, l in list do
		if #out == 0 or l.at - out[#out].at > 1 then table.insert(out, l) elseif l.wide then out[#out].wide = true end
	end
	return out
end
xs, zs = uniq(xs), uniq(zs)
local function half(l: any): number
	return if l.open then 0 elseif l.wide then grid.widths.wide / 2 else grid.widths.narrow / 2
end
local function inset(l: any): number
	return if l.open then 8 else half(l) + (if l.wide then grid.sidewalk.wide else grid.sidewalk.narrow) + SETBACK
end
local park = grid.park
local rng = Random.new(5701 + #tag * 97 + string.byte(tag, 1) + (string.byte(tag, 2) or 0) * 13) -- (the second letter too: EW and EE must not come out as twins)
local function choose(maxW: number, maxD: number, tall: number, big: boolean): any?
	local options, total = {}, 0
	for _, c in CAT do
		local s = rng:NextNumber(c.s0, c.s1) * (if big and c.big then c.big else 1)
		local w, d, h = c.w * s, c.d * s, c.h * s
		if w <= maxW and d <= maxD and h <= ST.maxH and not (c.isHouse and houses >= ST.houses) then
			local wt = c.weight * (if h > 110 then 0.3 + 2.5 * tall else 1.2 - tall * 0.6)
			table.insert(options, { c = c, s = s, w = w, d = d, h = h, wt = wt })
			total += wt
		end
	end
	if #options == 0 then return nil end
	local r = rng:NextNumber(0, total)
	for _, o in options do
		r -= o.wt
		if r <= 0 then return o end
	end
	return options[#options]
end
-- THE PLAN: per block, along each of its street sides, buildings side by side (GAP apart), fronts to the street
local plan, skipped = {}, 0
-- (LOTS TAKEN: TAKEN above, with the kerb trees)
local dummy = Instance.new("Model")
local function side(x0: number, z0: number, ux: number, uz: number, len: number, front: Vector3, maxD: number, tall: number, big: boolean)
	local at = 0
	while at < len - 30 do
		local o = choose(len - at, maxD, tall, big)
		if not o then break end
		local a = at + o.w / 2
		local cx, cz = x0 + ux * a - front.X * o.d / 2, z0 + uz * a - front.Z * o.d / 2
		local r = kit.rect(cx, cz, ux, uz, o.w, o.d)
		r.gap = 10
		local ok = kit.free(r)
		if ok and park and cx > park.x0 and cx < park.x1 and cz > park.z0 and cz < park.z1 then ok = false end
		-- (lots taken by another session's buildings: never filled)
		for _, t in TAKEN[tag] or {} do
			local hw, hd = (math.abs(ux) * o.w + math.abs(uz) * o.d) / 2 + 10, (math.abs(uz) * o.w + math.abs(ux) * o.d) / 2 + 10
			if ok and cx + hw > t[1] and cx - hw < t[2] and cz + hd > t[3] and cz - hd < t[4] then ok = false end
		end
		if ok then
			table.insert(plan, { o = o, r = r, front = front, big = big })
			if o.c.isHouse then houses += 1 end
			kit.remember(dummy, r)
			at += o.w + GAP + rng:NextNumber(0, if styleName == "town" then 40 else 18)
		else
			skipped += 1
			at += 24
		end
	end
end
-- (2026-11-22, contract U1) A RING STREET (grid.ringStreet: its closed centre line running clockwise, the inside on its right):
-- first, buildings along its inside, chord by chord, fronts to it, set back as from any street (its half width + its
-- sidewalk + SETBACK), as deep as RING_DEPTH at most, the taller ones a boulevard's; the grid's blocks then fill in round
-- them (kit.free keeps every building clear of the others and of every deck). A grid with no ring: as before.
local RING_DEPTH = 90
if grid.ringStreet then
	local R = grid.ringStreet
	local off = R.width / 2 + R.walk + SETBACK
	for i = 2, #R.pts do
		local a, b = R.pts[i - 1], R.pts[i]
		local d = V3(b.X - a.X, 0, b.Z - a.Z)
		local u = d.Unit
		local inward = u:Cross(Vector3.yAxis)
		local s = V3(a.X, 0, a.Z) + inward * off
		side(s.X, s.Z, u.X, u.Z, d.Magnitude, -inward, RING_DEPTH, math.max(ST.tall, 0.6), true)
	end
end
for i = 1, #xs - 1 do
	for k = 1, #zs - 1 do
		local a, b, c, d = xs[i], xs[i + 1], zs[k], zs[k + 1]
		local bx0, bx1, bz0, bz1 = a.at + inset(a), b.at - inset(b), c.at + inset(c), d.at - inset(d)
		local w, h = bx1 - bx0, bz1 - bz0
		if w > 60 and h > 60 then
			local share = if styleName == "town" then 0.48 else 0.42
			local dz, dx = math.min(170, h * share), math.min(170, w * share)
			local T = ST.tall
			local sides = {
				{ l = c, f = function() side(bx0, bz0, 1, 0, w, V3(0, 0, -1), dz, if c.wide then math.max(T, 0.6) else T * 0.5, c.wide) end },
				{ l = d, f = function() side(bx0, bz1, 1, 0, w, V3(0, 0, 1), dz, if d.wide then math.max(T, 0.6) else T * 0.5, d.wide) end },
				{ l = a, f = function() side(bx0, bz0, 0, 1, h, V3(-1, 0, 0), dx, if a.wide then math.max(T, 0.6) else T * 0.5, a.wide) end },
				{ l = b, f = function() side(bx1, bz0, 0, 1, h, V3(1, 0, 0), dx, if b.wide then math.max(T, 0.6) else T * 0.5, b.wide) end },
			}
			-- the sides on a boulevard first (they get the room); none along an edge with no street
			table.sort(sides, function(p, q) return (p.l.wide and 1 or 0) > (q.l.wide and 1 or 0) end)
			for _, s in sides do
				if not s.l.open then s.f() end
			end
		end
	end
end
dummy:Destroy()
-- (the kerb trees: planned above, from the sidewalks; contract T)
local parts, pack, prefab, tallest = 0, 0, 0, 0
for _, p in plan do
	parts += p.o.c.parts
	if p.o.c.isPack then pack += 1 else prefab += 1 end
	tallest = math.max(tallest, p.o.h)
end
local head = ("%s (%s): %d buildings (%d City Building Pack, %d Modular Kit prefabs), about %d parts, the tallest %.0f; %d tries had no room; %d x %d lines; %d kerb trees")
	:format(NAME, styleName, #plan, pack, prefab, parts, tallest, skipped, #xs, #zs, #kerb) .. "\n" .. kerbLine
if mode == "dry" then
	_G.MX_FillKerb = kerb
	return "DRY RUN (nothing built)\n" .. head
end
-- the style's look on one building
local function dress(m: Model, p: any)
	local wall = ST.walls[rng:NextInteger(1, #ST.walls)]
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Material ~= Enum.Material.Glass and d.Material ~= Enum.Material.Neon then
			local n = string.lower(d.Name)
			if string.find(n, "wall", 1, true) then
				local k = rng:NextNumber(-0.03, 0.03)
				d.Color = Color3.new(math.clamp(wall.R + k, 0, 1), math.clamp(wall.G + k, 0, 1), math.clamp(wall.B + k, 0, 1))
			elseif string.find(n, "trim", 1, true) or string.find(n, "divider", 1, true) or string.find(n, "cap", 1, true) then
				d.Color = ST.trim
			end
		end
	end
	if ST.neon then
		local r = p.r
		-- soft neon (the user: "make the glow look less \"ai\" ... more smooth"): the colour a little toward white and
		-- dimmer, the part part see-through, the strips thin: under the game's bloom it glows without burning out
		local function soft(c: Color3): Color3
			return c:Lerp(Color3.new(1, 1, 1), 0.22):Lerp(Color3.new(0, 0, 0), 0.18)
		end
		local col = soft(ST.neon[rng:NextInteger(1, #ST.neon)])
		local cf, size = m:GetBoundingBox()
		local top = cf.Position.Y + size.Y / 2
		local along = CFrame.fromMatrix(V3(r.cx, 0, r.cz), V3(r.ux, 0, r.uz), Vector3.yAxis)
		local base = { Material = Enum.Material.Neon, Color = col, Transparency = 0.3, Anchored = true, CanCollide = false, CanTouch = false, CanQuery = false, CastShadow = false,
			TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth }
		-- the band: four thin strips round the roof's edge (a slab would show as a glowing roof from the air)
		for _, e in { { 0, r.hd + 0.3, r.hw * 2 + 1.2, 0.6 }, { 0, -r.hd - 0.3, r.hw * 2 + 1.2, 0.6 }, { r.hw + 0.3, 0, 0.6, r.hd * 2 + 1.2 }, { -r.hw - 0.3, 0, 0.6, r.hd * 2 + 1.2 } } do
			local band = Instance.new("Part")
			for k, v in base do (band :: any)[k] = v end
			band.Name = "NeonBand"
			band.Size = V3(e[3], 0.8, e[4])
			band.CFrame = along * CFrame.new(e[1], top - 2.5, e[2])
			band.Parent = m
		end
		if p.o.h > 120 then
			local sign = Instance.new("Part")
			for k, v in base do (sign :: any)[k] = v end
			sign.Name = "NeonSign"
			sign.Color = soft(ST.neon[rng:NextInteger(1, #ST.neon)])
			sign.Transparency = 0.4
			local hgt = math.min(p.o.h * 0.5, 90)
			sign.Size = V3(math.min(9, r.hw * 0.6), hgt, 0.5)
			-- on the front face, toward one end, its top a storey under the roof
			local f = V3(p.front.X, 0, p.front.Z)
			local frontHalf = if math.abs(f:Dot(V3(r.ux, 0, r.uz))) > 0.5 then r.hw else r.hd
			local sideDir = V3(-f.Z, 0, f.X)
			local sideHalf = if frontHalf == r.hw then r.hd else r.hw
			sign.CFrame = CFrame.lookAt(V3(r.cx, top - 14 - hgt / 2, r.cz) + f * (frontHalf + 0.6) + sideDir * (sideHalf * 0.55), V3(r.cx, top - 14 - hgt / 2, r.cz) + f * (frontHalf + 50) + sideDir * (sideHalf * 0.55))
			sign.Parent = m
		end
	end
end
local state = { done = 0, total = #plan + #kerb, finished = false, err = nil, report = nil }
_G.MX_Fill = state
task.spawn(function()
	local ok, err = pcall(function()
		local folder = L.folder(L.folder(map, "MXBuildings"), NAME)
		local t0 = os.clock()
		local built, real, lights = 0, 0, 0
		for n, p in plan do
			local r = p.r
			local lo, hi = kit.span(r)
			local base = V3(r.cx, hi - kit.SINK, r.cz)
			local m
			if p.o.c.isHouse then
				m = p.o.c.proto:Clone()
				if p.o.s ~= 1 then m:ScaleTo(p.o.s) end
				m:PivotTo(CFrame.lookAt(base, base + V3(p.front.X, 0, p.front.Z)))
				m.Parent = folder
				-- its siding in one of the town's colours
				local siding = m:FindFirstChild("Color")
				local col = ST.walls[rng:NextInteger(1, #ST.walls)]
				for _, q in (if siding then siding:GetDescendants() else {}) do
					if q:IsA("BasePart") then q.Color = col end
				end
			else
				m = L.realBuilding(p.o.c.proto, base, p.front, p.o.s, folder, rng, if styleName == "strip" then 0.3 else 0.1)
			end
			m.Name = ("%s_%03d"):format(tag, n)
			m:SetAttribute("Height", p.o.h)
			m:SetAttribute("MX", true)
			m:SetAttribute("Style", styleName)
			if not p.o.c.isHouse then kit.foundation(m, r, lo, hi) end
			m:SetAttribute("C2Rect", ("%.1f,%.1f,%.4f,%.4f,%.1f,%.1f"):format(r.cx, r.cz, r.ux, r.uz, r.hw, r.hd))
			if not p.o.c.isHouse then dress(m, p) end
			built += 1
			local a, b = C.count(m)
			real += a
			lights += b
			state.done = n
			if os.clock() - t0 > 0.02 then
				task.wait()
				t0 = os.clock()
			end
		end
		-- the kerb trees (contract T): on the sidewalks, after every building stands
		local trees = plantKerb(state, #plan)
		C.waypoint("MX fill " .. NAME)
		state.report = ("%s\nbuilt %d: %d parts, %d lights; %s"):format(head, built, real, lights, trees)
	end)
	if not ok then state.err = tostring(err) end
	state.finished = true
end)
return "fill started: " .. #plan .. " buildings, " .. #kerb .. " kerb trees; poll _G.MX_Fill"
