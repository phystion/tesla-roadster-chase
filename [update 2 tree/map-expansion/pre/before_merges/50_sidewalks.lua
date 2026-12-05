-- map-expansion/50_sidewalks.lua: Downtown's sidewalk standard on City C's grid (W.CityC). Every block between two
-- neighbouring avenues and two neighbouring streets gets ONE ring, from its streets' deck edges inwards, of four
-- rectangles: the two along its streets run the block's whole width, corners included, the two along its avenues fit
-- between them. Four parts instead of four sides and four corners: nothing overlaps and every joint is square, where
-- Downtown's separate Corner parts lay on its slabs and had to be lifted 0.03 .. 0.05 off them. The grid's outside (the
-- outermost streets' far side, facing the ring's verge) gets the same, broken where the links run out to the ring, so
-- pedestrians walk both sides of every street that has one in the road data. 14 wide beside a boulevard, 12 beside a
-- street. As Downtown's (build/map/city.lua): named Sidewalk, 0.4 over the road's top, cobble paving in the Path
-- variant and the sidewalk grey, no shadow and the tag PerfNoRoadShadow its flat ground pieces carry. The blocks'
-- middles stay terrain.
--   "dry": the count; "apply": builds (re-running replaces); "undo": the folder gone. Owns Map.MXLand.SidewalksC.
local C, mode = ...
local W = C.world()
local L = C.lib()
local CC = W.CityC
local V3 = Vector3.new
local RISE = 0.4 -- over the road's top: Downtown's 0.8 on its 0.4 road
local PAVE = { Name = "Sidewalk", Material = Enum.Material.Cobblestone, MaterialVariant = L.MV.Path, Color = L.C.Sidewalk,
	CastShadow = false, Tags = { "PerfNoRoadShadow" } }

if mode == "undo" then
	local land = C.map:FindFirstChild("MXLand")
	local f = land and land:FindFirstChild("SidewalksC")
	C.waypoint("Before MX sidewalks (undo)")
	if f then f:Destroy() end
	C.waypoint("MX sidewalks (undo)")
	return if f then "Map.MXLand.SidewalksC removed" else "nothing to remove"
end
assert(mode == "dry" or mode == "apply", "mode: dry | apply | undo")

local roadTop
for _, ch in W.Chains do
	if ch.district == "CityC" then
		roadTop = ch.pts[1].Y + W.TOP -- (City C is level: every street at one height)
		break
	end
end
assert(roadTop, "layout: no chain with district CityC")
local top, bottom = roadTop + RISE, CC.ground - 1 -- (a stud into the ground: no gap under its outer edge)

local xs, zs = CC.xs, CC.zs
local function half(wide: { [number]: boolean }, k: number): number
	return (if wide[k] then CC.widths.wide else CC.widths.narrow) / 2
end
local function walk(wide: { [number]: boolean }, k: number): number
	return if wide[k] then CC.sidewalk.wide else CC.sidewalk.narrow
end
local rects = {} -- { x0, x1, z0, z1 }
local function add(x0: number, x1: number, z0: number, z1: number)
	assert(x1 - x0 > 0.1 and z1 - z0 > 0.1 and math.max(x1 - x0, z1 - z0) <= 2048, "a sidewalk out of a part's size range")
	table.insert(rects, { x0, x1, z0, z1 })
end
for i = 1, #xs - 1 do
	for j = 1, #zs - 1 do
		local x0, x1 = xs[i] + half(CC.wideX, i), xs[i + 1] - half(CC.wideX, i + 1)
		local z0, z1 = zs[j] + half(CC.wideZ, j), zs[j + 1] - half(CC.wideZ, j + 1)
		local n, s = z0 + walk(CC.wideZ, j), z1 - walk(CC.wideZ, j + 1)
		add(x0, x1, z0, n)
		add(x0, x1, s, z1)
		add(x0, x0 + walk(CC.wideX, i), n, s)
		add(x1 - walk(CC.wideX, i + 1), x1, n, s)
	end
end
-- the grid's outside: every boulevard runs on to the ring as a link of its own width, both ends
local function pieces(lo: number, hi: number, wide: { [number]: boolean }, at: { number }): { { number } }
	local links = {}
	for k in wide do table.insert(links, at[k]) end
	table.sort(links)
	local out, from = {}, lo
	for _, c in links do
		table.insert(out, { from, c - CC.widths.wide / 2 })
		from = c + CC.widths.wide / 2
	end
	table.insert(out, { from, hi })
	return out
end
local X0, X1 = xs[1] - half(CC.wideX, 1), xs[#xs] + half(CC.wideX, #xs)
local Z0, Z1 = zs[1] - half(CC.wideZ, 1), zs[#zs] + half(CC.wideZ, #zs)
local wW, wE = walk(CC.wideX, 1), walk(CC.wideX, #xs)
local wN, wS = walk(CC.wideZ, 1), walk(CC.wideZ, #zs)
for _, p in pieces(X0 - wW, X1 + wE, CC.wideX, xs) do
	add(p[1], p[2], Z0 - wN, Z0)
	add(p[1], p[2], Z1, Z1 + wS)
end
for _, p in pieces(Z0, Z1, CC.wideZ, zs) do
	add(X0 - wW, X0, p[1], p[2])
	add(X1, X1 + wE, p[1], p[2])
end

local blocks = (#xs - 1) * (#zs - 1)
local what = ("%d sidewalk parts (%d blocks x 4, %d round the grid), top %.2f on a %.2f road"):format(#rects, blocks, #rects - 4 * blocks, top, roadTop)
if mode == "dry" then
	local area = 0
	for _, r in rects do area += (r[2] - r[1]) * (r[4] - r[3]) end
	return ("dry: %s, %.0f square studs"):format(what, area)
end
C.waypoint("Before MX sidewalks")
local f = C.own(C.landRoot(), "SidewalksC")
for _, r in rects do
	L.part(C.with(PAVE, { Size = V3(r[2] - r[1], top - bottom, r[4] - r[3]),
		CFrame = CFrame.new((r[1] + r[2]) / 2, (top + bottom) / 2, (r[3] + r[4]) / 2), Parent = f }))
end
C.waypoint("MX sidewalks")
return what .. " in Map.MXLand.SidewalksC"
