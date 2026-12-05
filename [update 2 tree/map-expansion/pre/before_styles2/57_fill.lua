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
--   Owns Map.MXBuildings.Fill<tag> and Map.MXLand.Palms<tag>. "apply" again replaces them. Progress: _G.MX_Fill.
local C, mode, tag = ...
assert(mode == "dry" or mode == "apply" or mode == "undo", "mode: dry | apply | undo")
local map = C.map
local W = C.world()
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
local kit = C.city2("55_buildings.lua", "kit")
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
	town = {
		pack = { names = PACK9, s0 = 0.3, s1 = 0.4, weight = 3 }, small = { names = { "M", "G" }, s0 = 0.75, s1 = 0.9, weight = 0.12 },
		maxH = 70, tall = 0, trees = 150, houses = 14,
		walls = { RGB(196, 120, 96), RGB(214, 190, 150), RGB(160, 128, 104), RGB(226, 214, 196), RGB(150, 160, 150), RGB(190, 150, 110) },
		trim = RGB(236, 230, 220),
	},
}
local styleName = if tag == "C" then "beach" elseif tag == "J" then "strip" else "town"
local ST = STYLES[styleName]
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
local rng = Random.new(5701 + #tag * 97 + string.byte(tag, 1))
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
-- palms / trees along the kerbs: on the sidewalk's road edge, every ST.palms (ST.trees) studs, none at a crossing
local kerb = {}
local step = ST.palms or ST.trees
if step then
	local function line(l: any, ew: boolean, others: { any }, lo: number, hi: number)
		if l.open then return end
		for _, s in { -1, 1 } do
			local off = half(l) + 4
			for t = lo + step / 2, hi - step / 2, step do
				local clear = true
				for _, o in others do
					if not o.open and math.abs(o.at - t) < half(o) + 34 then clear = false end
				end
				local x, z = if ew then t else l.at + s * off, if ew then l.at + s * off else t
				if clear and W.roadGap(x, z) >= 2 and W.sdf(x, z) < -20 and not (park and x > park.x0 and x < park.x1 and z > park.z0 and z < park.z1) then
					table.insert(kerb, { x = x, z = z })
				end
			end
		end
	end
	for _, l in xs do line(l, false, zs, zs[1].at, zs[#zs].at) end
	for _, l in zs do line(l, true, xs, xs[1].at, xs[#xs].at) end
end
local parts, pack, prefab, tallest = 0, 0, 0, 0
for _, p in plan do
	parts += p.o.c.parts
	if p.o.c.isPack then pack += 1 else prefab += 1 end
	tallest = math.max(tallest, p.o.h)
end
local head = ("%s (%s): %d buildings (%d City Building Pack, %d Modular Kit prefabs), about %d parts, the tallest %.0f; %d tries had no room; %d x %d lines; %d kerb trees")
	:format(NAME, styleName, #plan, pack, prefab, parts, tallest, skipped, #xs, #zs, #kerb)
if mode == "dry" then return "DRY RUN (nothing built)\n" .. head end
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
		local trees = 0
		if #kerb > 0 then
			local pf = L.folder(land, PALMS)
			for n, k in kerb do
				local proto = if ST.palms and FALL:FindFirstChild("Palm") then FALL.Palm elseif rng:NextNumber() < 0.6 then FALL.Tree1 else FALL.Tree3
				local m = L.fallTree(proto, V3(k.x, 2, k.z), rng, rng:NextNumber(0.95, 1.35), pf, if proto.Name == "Palm" then GREENS else nil)
				m:SetAttribute("MX", true)
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") then d.CastShadow = false end
				end
				trees += 1
				state.done = #plan + n
				if os.clock() - t0 > 0.02 then
					task.wait()
					t0 = os.clock()
				end
			end
		end
		C.waypoint("MX fill " .. NAME)
		state.report = ("%s\nbuilt %d: %d parts, %d lights; %d kerb trees"):format(head, built, real, lights, trees)
	end)
	if not ok then state.err = tostring(err) end
	state.finished = true
end)
return "fill started: " .. #plan .. " buildings, " .. #kerb .. " kerb trees; poll _G.MX_Fill"
