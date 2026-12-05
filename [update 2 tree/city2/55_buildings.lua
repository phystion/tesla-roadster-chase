-- city2/55_buildings.lua: City 2's buildings and the Spire, from the game's own building kit only:
--   * the 12 PACK buildings (ServerStorage.MapProps.Buildings.Pack, 11..44 parts each; Downtown uses them at x0.61) through
--     L.realBuilding, here at x0.58..0.95: footprints up to 197 wide, up to 232 tall;
--   * L.building, the lib's one-body glass tower / concrete block with fins (41..49 parts): the core's towers.
-- Where (all measured from the streets in layout.lua; a building stands 12+ studs from every deck's edge, raised ones
-- included, 46+ inside the waterline, 14+ from the next building; its base stands AT the HIGHEST ground under it (and 3 round it),
-- on a plain concrete Foundation part down to 1 under the lowest, so no side of it is buried on the hill. Until 2026-11-18
-- the base was at the LOWEST ground: on the terraces the uphill side was up to 11 studs underground; the user: "a lot of
-- the buildings are clipped into the ground"):
--   core     between the Spire ring and the Orbit: in the three whole blocks a tall glass tower and a glass slab; in the
--            three blocks a skyway crosses, twin glass towers either side of it (the skyway runs between them)
--   market   between the Orbit and the Halo: one low concrete block per boulevard
--   lower    between the Halo and Shore Drive: two pack buildings each side of every boulevard (the tall ones next to it)
--   shore    outside Shore Drive: one low pack building each side of every boulevard
--   spire    the SPIRE in the middle: a plaza, a glass drum 88 tall with a helix ramp round it (4 turns, 8 %) up to a
--            level deck 112 across with one open side to the west, and a needle on to 420
-- Owns Map.City2Buildings.<Core | Market | Lower | Shore | Spire>.
--   outer    THE OUTER CITY (since the platform, 2026-11-14): pack buildings in lots along both sides of every outer
--            street (the main boulevard's arms, the radial boulevards, the Outer Avenue, the cross avenues, the short
--            streets, the links): the taller ones at x0.7..0.95 on the boulevards, the lower at x0.55..0.8 on the
--            streets; 16 back from the kerb, 34..80 between lots, about one lot in seven left open. Runs in the
--            background (progress in _G.C2_Outer); never part of "all".
--   lift     the buildings that STAND, put right in place (nothing rebuilt): each raised to the rule above with its
--            crown line (Landmarks.Crown_<name>), its Foundation made, its ride faces measured again. Safe to run twice.
--            "liftdry" only lists what it would do.
--   kit      builds nothing: returns the placing pieces (rect, free, span, foundation, remember, tower, pack, SIZE,
--            SINK) to another city's builder (map-expansion/55_buildings.lua), so its buildings stand as City 2's do.
--            tower / pack return the model they placed (false: no room); a rect's `gap` = its own clearance from the
--            others (default 14).
--   mode "all" | "core" | "market" | "lower" | "shore" | "spire" | "outer" | "lift" | "liftdry" | "undo" | "kit"
local C, mode = ...
local W = C.world()
local L = C.lib()
local V3 = Vector3.new
local UP = Vector3.yAxis
local MAT = Enum.Material
local map = C.map
local root = L.folder(map, "City2Buildings")
if mode == "undo" then
	root:Destroy()
	return "Map.City2Buildings removed"
end
local PACK = game:GetService("ServerStorage").MapProps.Buildings.Pack
local function ang(k: number): number
	return math.pi + k * math.pi / 3
end
local out = {}
-- footprints already taken (every folder's, so one mode can run alone)
local placed = {}
local function inside(r: any, x: number, z: number, grow: number): boolean
	local dx, dz = x - r.cx, z - r.cz
	return math.abs(dx * r.ux + dz * r.uz) <= r.hw + grow and math.abs(-dx * r.uz + dz * r.ux) <= r.hd + grow
end
local function pointOf(r: any, a: number, b: number): (number, number)
	return r.cx + a * r.ux - b * r.uz, r.cz + a * r.uz + b * r.ux
end
local function free(r: any): (boolean, string)
	local gap = r.gap or 14
	for i = -2, 2 do
		for j = -2, 2 do
			local x, z = pointOf(r, r.hw * i / 2, r.hd * j / 2)
			if W.sdf(x, z) > -46 then return false, "shore" end
			if W.roadGap(x, z) < 12 then return false, "road" end
			for _, o in placed do
				if inside(o, x, z, gap) then return false, "building" end
			end
		end
	end
	for _, o in placed do
		for i = -1, 1, 2 do
			for j = -1, 1, 2 do
				local x, z = pointOf(o, o.hw * i, o.hd * j)
				if inside(r, x, z, gap) then return false, "building" end
			end
		end
	end
	return true, "ok"
end
-- the ground under a footprint: the lowest and the highest of a 9 x 9 grid
-- SINK 0 since 2026-11-18 (the user, after the lift: "a lot of buildings still need to be raised a few px"): the old cities' buildings
-- stand with their base AT the ground (Downtown 0.0), City 2's stood 0.6 in it. The grid reaches MARGIN past the footprint (a terrace
-- riser just beside a tower stood 1.2 over its base).
local SINK, FOUND_MIN, MARGIN = 0, 0.05, 3 -- the base under the highest ground; less ground difference than this needs no foundation
-- KIT_LIFT (2026-11-18, the user selected two Market blocks: "theres still buildings you missed ... still in ground"). They stood ON
-- the ground: the lib's kit building (L.building: Core + Market, the ones with a part "Body") has a ground floor only 9 studs high with
-- a 4-stud shop window, under 9-stud upper floors, so from the street and from above it reads as a building sunk half a floor. A kit
-- building stands KIT_LIFT higher: its Foundation is then the body carried down (the Body's own look and outline) and the ground
-- floor's glass is stretched down by the same, so the ground floor is 14 high. Model attribute C2KitLift = the lift already given.
local KIT_LIFT = 5
local function kitLift(m: Model): number
	return if m:FindFirstChild("Body") then KIT_LIFT else 0
end
-- the ground floor's glass of a kit building (the shop window, the 6-high panes) reaches down by what the building was lifted
local function stretchGround(m: Model)
	local given = m:GetAttribute("C2KitLift") or 0
	local more = kitLift(m) - given
	if math.abs(more) < 0.01 then return end
	for _, d in m:GetChildren() do
		if d:IsA("BasePart") and (d.Name == "ShopWindow" or (d.Name == "Glass" and d.Size.Y <= 6.01 + given)) then
			d.Size += V3(0, more, 0)
			d.CFrame *= CFrame.new(0, -more / 2, 0)
		end
	end
	m:SetAttribute("C2KitLift", kitLift(m))
end
local function span(r: any): (number, number)
	local lo, hi = math.huge, -math.huge
	for i = -4, 4 do
		for j = -4, 4 do
			local x, z = pointOf(r, (r.hw + MARGIN) * i / 4, (r.hd + MARGIN) * j / 4)
			local y = C.groundY(x, z) or 0
			lo, hi = math.min(lo, y), math.max(hi, y)
		end
	end
	return lo, hi
end
-- a building's own parts (not its Foundation) in its footprint's frame: lowest point, and the outline of its foot
-- (every part 10+ studs long that reaches the lowest 3 studs)
local function footOf(m: Model, r: any): (number, number, number, number, number)
	local rows, minY = {}, math.huge
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "Foundation" then
			local s = d.Size / 2
			local yb, a0, a1, b0, b1 = math.huge, math.huge, -math.huge, math.huge, -math.huge
			for sx = -1, 1, 2 do
				for sy = -1, 1, 2 do
					for sz = -1, 1, 2 do
						local p = d.CFrame * V3(s.X * sx, s.Y * sy, s.Z * sz)
						local dx, dz = p.X - r.cx, p.Z - r.cz
						local a, b = dx * r.ux + dz * r.uz, -dx * r.uz + dz * r.ux
						yb = math.min(yb, p.Y)
						a0, a1, b0, b1 = math.min(a0, a), math.max(a1, a), math.min(b0, b), math.max(b1, b)
					end
				end
			end
			minY = math.min(minY, yb)
			table.insert(rows, { yb, a0, a1, b0, b1, d })
		end
	end
	local a0, a1, b0, b1 = math.huge, -math.huge, math.huge, -math.huge
	local body = m:FindFirstChild("Body") -- a kit building: its Body alone is the outline (its glass stands 0.1 proud of it)
	for _, p in rows do
		if (body and p[6] == body) or (not body and p[1] < minY + 3 and math.max(p[3] - p[2], p[5] - p[4]) >= 10) then
			if body then minY = p[1] end -- (its base is the Body's: the stretched ground glass hangs under nothing)
			a0, a1, b0, b1 = math.min(a0, p[2]), math.max(a1, p[3]), math.min(b0, p[4]), math.max(b1, p[5])
		end
	end
	if a0 > a1 then a0, a1, b0, b1 = -r.hw, r.hw, -r.hd, r.hd end
	return minY, a0, a1, b0, b1
end
-- the Foundation: one concrete block under the building's foot, from 0.04 under its base down to 1 under the lowest
-- ground, flush with its walls (a car riding up it rides on up the wall). None on level ground.
local function foundation(m: Model, r: any, lo: number, hi: number): boolean
	local old = m:FindFirstChild("Foundation")
	if old then old:Destroy() end
	if hi - lo < FOUND_MIN and kitLift(m) == 0 then return false end
	local minY, a0, a1, b0, b1 = footOf(m, r)
	local top, bottom = minY - 0.04, lo - 1
	if top - bottom < 0.2 then return false end
	local x, z = pointOf(r, (a0 + a1) / 2, (b0 + b1) / 2)
	local body = m:FindFirstChild("Body")
	local look = if body then { Material = body.Material, MaterialVariant = body.MaterialVariant, Color = body.Color, Reflectance = body.Reflectance } else C.WALL
	L.part(C.with(look, { Name = "Foundation", Size = V3(a1 - a0, top - bottom, b1 - b0), CastShadow = false,
		CFrame = CFrame.fromMatrix(V3(x, (top + bottom) / 2, z), V3(r.ux, 0, r.uz), UP), Parent = m }))
	return true
end
-- a rectangle: centre, the unit vector its WIDTH runs along (ux, uz), half width, half depth; front = which way it faces
local function rect(cx: number, cz: number, ux: number, uz: number, w: number, d: number): any
	return { cx = cx, cz = cz, ux = ux, uz = uz, hw = w / 2, hd = d / 2 }
end
for _, f in root:GetChildren() do
	for _, m in f:GetChildren() do
		local fp = m:GetAttribute("C2Rect")
		if typeof(fp) == "string" and mode ~= "all" and string.lower(f.Name) ~= mode then
			local t = string.split(fp, ",")
			table.insert(placed, rect(tonumber(t[1]), tonumber(t[2]), tonumber(t[3]), tonumber(t[4]), tonumber(t[5]) * 2, tonumber(t[6]) * 2))
		end
	end
end
local function remember(m: Model, r: any)
	m:SetAttribute("C2Rect", ("%.1f,%.1f,%.4f,%.4f,%.1f,%.1f"):format(r.cx, r.cz, r.ux, r.uz, r.hw, r.hd))
	m:SetAttribute("City2", true)
	table.insert(placed, r)
end
local rng = Random.new(5576)
local stats = { built = 0, skipped = {} }
local function tower(folder: Instance, r: any, front: Vector3, h: number, style: string?, name: string): Model | false
	local ok, why = free(r)
	if not ok then
		table.insert(stats.skipped, name .. " (" .. why .. ")")
		return false
	end
	local lo, hi = span(r)
	local base = V3(r.cx, hi - SINK + KIT_LIFT, r.cz)
	local m = L.building(folder, CFrame.lookAt(base, base + front), r.hw * 2, r.hd * 2, h, rng, { style = style, name = name, back = true })
	stretchGround(m)
	foundation(m, r, lo, hi)
	remember(m, r)
	stats.built += 1
	return m
end
local function pack(folder: Instance, r: any, front: Vector3, proto: string, scale: number, name: string): Model | false
	local ok, why = free(r)
	if not ok then return false end
	local lo, hi = span(r)
	local base = V3(r.cx, hi - SINK, r.cz)
	local m = L.realBuilding(PACK[proto], base, front, scale, folder, rng, 0.1)
	m.Name = name
	foundation(m, r, lo, hi)
	remember(m, r)
	stats.built += 1
	return m
end
local SIZE = {} -- pack footprints: width (source X), depth (source Z), height
for _, p in PACK:GetChildren() do
	SIZE[p.Name] = { w = p:GetAttribute("Width"), d = p:GetAttribute("Depth"), h = p:GetAttribute("Height") }
	if not SIZE[p.Name].w then
		local _, s = p:GetBoundingBox()
		SIZE[p.Name] = { w = s.X, d = s.Z, h = s.Y }
	end
end
if mode == "kit" then
	return { rect = rect, free = free, span = span, foundation = foundation, remember = remember, tower = tower, pack = pack, SIZE = SIZE, SINK = SINK }
end
local CX, CZ = W.City.x, W.City.z

local function core()
	local f = C.own(root, "Core")
	for k = 0, 5 do
		local b = ang(k) + math.pi / 6 -- the block's middle
		local eu, ev = V3(math.cos(b), 0, math.sin(b)), V3(-math.sin(b), 0, math.cos(b))
		if k % 2 == 1 then
			-- a whole block: a tall tower towards the Spire, a slab along the Orbit
			local c = V3(CX, 0, CZ) + eu * 172
			tower(f, rect(c.X, c.Z, ev.X, ev.Z, 58, 58), eu, ({ 330, 280, 300 })[(k + 1) / 2], "glass", "CoreTower" .. k)
			c = V3(CX, 0, CZ) + eu * 238
			tower(f, rect(c.X, c.Z, ev.X, ev.Z, 138, 40), eu, ({ 170, 150, 190 })[(k + 1) / 2], "glass", "CoreSlab" .. k)
		else
			-- a skyway runs down the block's middle: a tower each side of it
			for i, s in { -1, 1 } do
				local c = V3(CX, 0, CZ) + eu * 238 + ev * (s * 51)
				tower(f, rect(c.X, c.Z, ev.X, ev.Z, 40, 40), eu, if i == 1 then 290 else 250, "glass", ("GateTower%d%s"):format(k, if s < 0 then "a" else "b"))
			end
		end
	end
	local parts = C.count(f)
	table.insert(out, ("core: %d buildings, %d parts"):format(#f:GetChildren(), parts))
end

local function market()
	local f = C.own(root, "Market")
	for k = 0, 5 do
		local a = ang(k)
		local eu, ev = V3(math.cos(a), 0, math.sin(a)), V3(-math.sin(a), 0, math.cos(a))
		local s = if k % 2 == 0 then -1 else 1 -- (the corner with no skyway)
		for _, v in { 100, 112, 124 } do
			local c = V3(CX, 0, CZ) + eu * 356.5 + ev * (s * v)
			if tower(f, rect(c.X, c.Z, ev.X, ev.Z, 118, 48), -eu, ({ 70, 96, 82 })[k % 3 + 1], "block", "MarketBlock" .. k) then break end
		end
	end
	local parts = C.count(f)
	table.insert(out, ("market: %d buildings, %d parts"):format(#f:GetChildren(), parts))
end

-- a band beside every boulevard: per spoke and side, a list of wishes; each tries a few places along the band
local function band(folder: Instance, u0: number, u1: number, wishes: { { any } }, frontSign: number, label: string)
	local n = 0
	for k = 0, 5 do
		local a = ang(k)
		local eu, ev = V3(math.cos(a), 0, math.sin(a)), V3(-math.sin(a), 0, math.cos(a))
		for si, s in { 1, -1 } do
			local nextV = 40 -- the next free place along the band, from the boulevard outwards
			for wi, wish in wishes[(k * 2 + si - 1) % #wishes + 1] do
				local proto, rot = wish[1], wish[3]
				local sz = SIZE[proto]
				local front = if rot then -ev * s else eu * frontSign
				local wAxis = if rot then eu else ev
				local done = false
				for _, scale in { wish[2], wish[2] * 0.88, wish[2] * 0.76 } do
					local w, d = sz.w * scale, sz.d * scale
					local alongV, alongU = if rot then d else w, if rot then w else d
					for _, uc in { (u0 + u1) / 2, (u0 + u1) / 2 + 8, (u0 + u1) / 2 - 8 } do
						if uc - alongU / 2 < u0 or uc + alongU / 2 > u1 then continue end
						for dv = 0, 120, 8 do
							local vc = nextV + alongV / 2 + dv
							local c = V3(CX, 0, CZ) + eu * uc + ev * (s * vc)
							local r = rect(c.X, c.Z, wAxis.X, wAxis.Z, w, d)
							if pack(folder, r, front, proto, scale, ("%s%d%s%d"):format(label, k, if s > 0 then "a" else "b", wi)) then
								nextV = vc + alongV / 2 + 16
								done = true
								n += 1
								break
							end
						end
						if done then break end
					end
					if done then break end
				end
				if not done then table.insert(stats.skipped, ("%s %s spoke %d side %d"):format(label, proto, k, s)) end
			end
		end
	end
	return n
end

local function lower()
	local f = C.own(root, "Lower")
	-- { proto, scale, turned (its front to the boulevard) }: the tall one next to the boulevard, a broad one beyond it
	-- (a side has ~250 studs of band from the boulevard to the block's corner)
	local wishes = {
		{ { "building_08", 0.66, true }, { "building_01", 0.76 } },
		{ { "building_05", 0.8 }, { "building_02", 0.5 } },
		{ { "building_07", 0.66, true }, { "building_03", 0.62 } },
		{ { "building_08", 0.6, true }, { "building_02", 0.78 } },
		{ { "building_05", 0.72 }, { "building_01", 0.5 } },
		{ { "building_07", 0.7, true }, { "building_12", 0.5 } },
	}
	local n = band(f, 474, 596, wishes, 1, "Lower")
	local parts = C.count(f)
	table.insert(out, ("lower: %d buildings, %d parts"):format(n, parts))
end

local function shore()
	local f = C.own(root, "Shore")
	local wishes = {
		{ { "building_02", 0.6 } }, { { "building_03", 0.7 } }, { { "building_12", 0.58 } }, { { "building_09", 0.56 } }, { { "building_01", 0.58 } },
	}
	local n = 0
	for k = 0, 5 do
		local a = ang(k)
		local eu, ev = V3(math.cos(a), 0, math.sin(a)), V3(-math.sin(a), 0, math.cos(a))
		for si, s in { 1, -1 } do
			local wish = wishes[(k * 2 + si) % #wishes + 1][1]
			local sz = SIZE[wish[1]]
			local done = false
			for _, scale in { wish[2], wish[2] * 0.85, wish[2] * 0.72 } do
				local w, d = sz.w * scale, sz.d * scale
				for _, v in { 120, 140, 100, 160, 180, 80 } do
					local c = V3(CX, 0, CZ) + eu * (650 + d / 2) + ev * (s * v)
					if pack(f, rect(c.X, c.Z, ev.X, ev.Z, w, d), -eu, wish[1], scale, ("Shore%d%s"):format(k, if s > 0 then "a" else "b")) then
						done = true
						n += 1
						break
					end
				end
				if done then break end
			end
			if not done then table.insert(stats.skipped, ("shore %s spoke %d side %d"):format(wish[1], k, s)) end
		end
	end
	local parts = C.count(f)
	table.insert(out, ("shore: %d buildings, %d parts"):format(n, parts))
end

local function spire()
	local f = C.own(root, "Spire")
	local Y0 = W.Terraces.top + W.TOP -- the Spire ring's road level
	local SEG, TURNS, RISE = 8, 4, 22 -- segments a turn, turns, studs up a turn
	local RC, WIDE, BODY = 44, 24, 31.5 -- the ramp's centre radius and width, the drum's radius
	local top = Y0 + TURNS * RISE
	local CONC = { Material = MAT.Concrete, MaterialVariant = "DP Wall", Color = Color3.fromRGB(176, 176, 172) }
	local GLASS = { Material = MAT.Glass, Color = Color3.fromRGB(14, 18, 26), Reflectance = 0.14 }
	local DARK = { Material = MAT.Metal, Color = L.C.DarkMetal }
	local CYAN = Color3.fromRGB(70, 226, 255)
	local function cyl(props: { [string]: any }, x: number, y0: number, y1: number, z: number, radius: number): BasePart
		return L.part(C.with(props, { Shape = Enum.PartType.Cylinder, Size = V3(y1 - y0, radius * 2, radius * 2),
			CFrame = CFrame.new(x, (y0 + y1) / 2, z) * CFrame.Angles(0, 0, math.pi / 2), Parent = f }))
	end
	local function at(a: number, r: number, y: number): Vector3
		return V3(CX + r * math.cos(a), y, CZ + r * math.sin(a))
	end
	-- the plaza inside the Spire ring (the ring's inner edge is 82 from the middle), 0.04 under the road
	cyl(C.with(CONC, { Name = "Plaza" }), CX, Y0 - 3, Y0 - 0.04, CZ, 80)
	-- the drum the ramp winds round, and the needle
	cyl(C.with(GLASS, { Name = "Drum" }), CX, Y0 - 2, top, CZ, BODY)
	cyl(C.with(DARK, { Name = "Needle" }), CX, top, top + 300, CZ, 8)
	for i, y in { top + 70, top + 150, top + 230 } do
		local ring = cyl({ Name = "NeedleGlow", Material = MAT.Neon, Color = CYAN, CanCollide = false, CastShadow = false }, CX, y, y + 1.6, CZ, 11 - i)
		ring.CanQuery = false
	end
	L.deco({ Name = "Beacon", Shape = Enum.PartType.Ball, Size = V3(7, 7, 7), CFrame = CFrame.new(CX, top + 302, CZ), Material = MAT.Neon, Color = CYAN, Parent = f })
	-- the helix: SEG flat pieces a turn, each along its chord, wide enough to meet the next at the outer edge; an outer rail
	local step = 2 * math.pi / SEG
	local chord = 2 * RC * math.sin(step / 2)
	local outer = 2 * (RC + WIDE / 2) * math.sin(step / 2)
	local ramp = C.with(CONC, { Name = "HelixRamp", Parent = f, Tags = { "Ramp" } })
	local rail = C.with(C.BARRIER, { Name = "HelixRail", Parent = f })
	local n = SEG * TURNS
	for i = 0, n + SEG - 1 do
		local level = i >= n -- the last turn is the deck: level, at the top
		local a0, a1 = i * step, (i + 1) * step
		local y0 = if level then top else Y0 + RISE * i / SEG
		local y1 = if level then top else Y0 + RISE * (i + 1) / SEG
		local p = L.beam(at(a0, RC, y0), at(a1, RC, y1), WIDE, 2, UP, if level then C.with(ramp, { Name = "Deck", Tags = {} }) else ramp, outer - chord + 1.2)
		-- the rail on the outer edge; the deck's west side is open (a launch towards the highway)
		local mid = (a0 + a1) / 2 % (2 * math.pi)
		local open = level and math.abs(mid - math.pi) < step * 0.6
		if not open then
			local r = RC + WIDE / 2 + 0.4
			L.beam(at(a0, r, y0 + 3.6), at(a1, r, y1 + 3.6), 1.6, 4.2, UP, rail, 1.2)
		end
	end
	-- a cyan line under the deck's rim
	for i = 0, SEG - 1 do
		local a0, a1 = i * step, (i + 1) * step
		local r = RC + WIDE / 2 + 1.3
		L.beam(at(a0, r, top - 0.6), at(a1, r, top - 0.6), 0.5, 0.8, UP, { Name = "DeckGlow", Material = MAT.Neon, Color = CYAN, CanCollide = false, CanQuery = false, CastShadow = false, Parent = f }, 0.6)
	end
	local parts = C.count(f)
	table.insert(out, ("spire: plaza 160 across, drum %.0f tall, helix %d turns of %d pieces (%.1f %% on its centre line), deck at %.1f (%.0f above the plaza, 112 across, open to the west), needle to %.0f: %d parts"):format(
		top - Y0, TURNS, SEG, RISE / (2 * math.pi * RC) * 100, top, top - Y0, top + 300, parts))
end

local function outer()
	local f = C.own(root, "Outer")
	local names = {}
	for nm in SIZE do table.insert(names, nm) end
	table.sort(names, function(a, b)
		if SIZE[a].h ~= SIZE[b].h then return SIZE[a].h > SIZE[b].h end
		return a < b
	end)
	local rngO = Random.new(8900576)
	local state = { done = 0, total = 0, built = 0, finished = false, err = nil, report = "" }
	_G.C2_Outer = state
	local list = {}
	for _, ch in W.Chains do
		local nm = ch.name
		local kind = if string.match(nm, "^Aero") or string.match(nm, "^Radial") then "bv"
			elseif string.match(nm, "^Outer") or string.match(nm, "^Av%d") or string.match(nm, "^St%d") or string.match(nm, "^Link") then "st" else nil
		if kind then table.insert(list, { ch, kind }) end
	end
	state.total = #list
	task.spawn(function()
		local ok, err = pcall(function()
			for _, e in list do
				local ch, kind = e[1], e[2]
				local arc = { 0 }
				for i = 2, #ch.pts do arc[i] = arc[i - 1] + (ch.pts[i] - ch.pts[i - 1]).Magnitude end
				local total = arc[#arc]
				local function along(dist: number): (Vector3, Vector3)
					for i = 2, #ch.pts do
						if dist <= arc[i] or i == #ch.pts then
							local a, b = ch.pts[i - 1], ch.pts[i]
							local t = V3(b.X - a.X, 0, b.Z - a.Z).Unit
							return a + (b - a) * ((dist - arc[i - 1]) / (arc[i] - arc[i - 1])), t
						end
					end
					error("along")
				end
				for _, side in { 1, -1 } do
					local s = 46 + rngO:NextNumber(0, 30)
					local k = 0
					while s + 60 < total - 46 do
						if rngO:NextNumber() < 0.14 then
							s += rngO:NextNumber(90, 150) -- an open lot
							continue
						end
						local proto = if kind == "bv" then names[rngO:NextInteger(1, 6)] else names[rngO:NextInteger(5, #names)]
						local scale = if kind == "bv" then rngO:NextNumber(0.7, 0.95) else rngO:NextNumber(0.55, 0.8)
						local w, dp = SIZE[proto].w * scale, SIZE[proto].d * scale
						if s + w > total - 30 then
							s += 40
							continue
						end
						local pos, t = along(s + w / 2)
						local right = t:Cross(UP)
						local c = pos + right * (side * (ch.width / 2 + 16 + dp / 2))
						k += 1
						if pack(f, rect(c.X, c.Z, t.X, t.Z, w, dp), -right * side, proto, scale, ("Outer_%s_%s%d"):format(ch.name, if side > 0 then "a" else "b", k)) then
							s += w + rngO:NextNumber(34, 80)
							state.built += 1
						else
							s += 36
						end
					end
				end
				state.done += 1
				task.wait()
			end
		end)
		state.err = if ok then nil else tostring(err)
		local parts = C.count(f)
		state.report = ("outer: %d buildings, %d parts"):format(state.built, parts)
		state.finished = true
		C.waypoint("City 2 buildings (outer)")
	end)
	table.insert(out, ("outer started: %d streets; poll _G.C2_Outer"):format(#list))
end

-- the standing buildings put right in place: see "lift" in the header
local function lift(dry: boolean)
	local CollectionService = game:GetService("CollectionService")
	local WallFaces, B
	if not dry then
		local function load(path: string)
			return assert(loadstring(C.fetch(C.ROOT .. path), "=" .. path))()
		end
		B = load("src/Shared/DriveConfig.lua").AChassis.BuildingRide
		WallFaces = load("src/Shared/AChassis/WallFaces.lua")
	end
	local marks = root:FindFirstChild("Landmarks")
	local seen, moved, founded, crowns, faces, worst = 0, 0, 0, 0, 0, 0
	local rows = {}
	for _, fname in { "Core", "Market", "Lower", "Shore", "Outer" } do
		local f = root:FindFirstChild(fname)
		for _, m in (f and f:GetChildren() or {}) do
			local t = string.split(m:GetAttribute("C2Rect") or "", ",")
			if m:IsA("Model") and #t == 6 then
				seen += 1
				local r = rect(tonumber(t[1]), tonumber(t[2]), tonumber(t[3]), tonumber(t[4]), tonumber(t[5]) * 2, tonumber(t[6]) * 2)
				local lo, hi = span(r)
				local bottom = footOf(m, r)
				local kit = kitLift(m)
				local given = m:GetAttribute("C2KitLift") or 0
				local dy = (hi - SINK + kit) - bottom
				local need, has = hi - lo >= FOUND_MIN or kit > 0, m:FindFirstChild("Foundation") ~= nil
				if math.abs(dy) > 0.05 or need ~= has or given ~= kit then
					worst = math.max(worst, dy)
					table.insert(rows, ("%s/%s %+.1f%s"):format(fname, m.Name, dy, if need then (" on %.1f"):format(hi - lo + 1 - SINK) else ""))
					if not dry then
						if math.abs(dy) > 0.05 then
							m:PivotTo(m:GetPivot() + V3(0, dy, 0))
							moved += 1
							local crown = marks and marks:FindFirstChild("Crown_" .. m.Name)
							if crown and crown:IsA("Model") then
								crown:PivotTo(crown:GetPivot() + V3(0, dy, 0))
								crowns += 1
							end
						end
						stretchGround(m)
						if foundation(m, r, lo, hi) then founded += 1 end
						if CollectionService:HasTag(m, B.Tag) then
							local res = WallFaces.analyse(m, B)
							m:SetAttribute(WallFaces.ATTR, if res then WallFaces.encode(res) else nil)
							if res then
								for _, face in res.faces do
									if face.rideable then faces += 1 end
								end
							end
						end
					end
				end
			end
		end
	end
	table.sort(rows)
	table.insert(out, ("lift%s: %d buildings looked at, %d to change (the most +%.1f); moved %d, foundations %d, crowns moved %d, ride faces on the changed ones %d\n%s"):format(
		if dry then " (dry)" else "", seen, #rows, worst, moved, founded, crowns, faces, table.concat(rows, "; ")))
end

C.waypoint("Before City 2 buildings (" .. mode .. ")")
if mode == "lift" or mode == "liftdry" then lift(mode == "liftdry") end
if mode == "core" or mode == "all" then core() end
if mode == "market" or mode == "all" then market() end
if mode == "lower" or mode == "all" then lower() end
if mode == "shore" or mode == "all" then shore() end
if mode == "spire" or mode == "all" then spire() end
if mode == "outer" then outer() end
C.waypoint("City 2 buildings (" .. mode .. ")")
table.insert(out, ("built %d; could not place %d: %s"):format(stats.built, #stats.skipped, table.concat(stats.skipped, "; ")))
return table.concat(out, "\n")
