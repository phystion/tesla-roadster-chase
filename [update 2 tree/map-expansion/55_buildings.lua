-- map-expansion/55_buildings.lua: CITY C's buildings, and first the SAMPLE block for the user's look (gate G4).
-- The user: the reference maps' "buildings themselves are 2d images, not 3d models which is important because the car
-- needs to climb on buildings and fly "not through" the buildings". So every building here is ONE solid, anchored body a
-- car drives up and lands on, tagged RideWall (80_ridewalls.lua measures its faces), and nothing in it is a picture
-- standing in for geometry. Three kinds, all placed the way City 2 places its own (city2/55_buildings.lua "kit": the
-- footprint clear of the roads, the shore and the other buildings; the base AT the highest ground under it, a
-- Foundation only where that ground is not level; the footprint kept as attribute C2Rect):
--   night  the NIGHT TOWER (below): Night City's look on a solid box
--   pack   a pack building (ServerStorage.MapProps.Buildings.Pack, the ones of PACK_PARTS parts), scaled down to fit its
--          lot, the one whose height then comes closest to the lot's
--   kit    L.building's glass tower or concrete block, by City 2's tower (5 over the ground on its own Foundation)
-- THE LOTS: along each street side of every block of W.CityC, end to end between the block's four corner lots: frontage
-- 90 .. 160, depth 80 .. 130, 6 apart, 2 back from the sidewalk; the block's middle stays open ground. A Random of the
-- block's own (seeded from its indexes) picks each lot's kind (about 55 % night, 25 % pack, 20 % kit) and height (60 ..
-- 420: tallest beside the boulevards and on the island's middle line, lowest by the ring).
-- THE BUDGET (every mode: "dry" fails on it): at most 6,500 parts and 150 lights (Point / Spot / SurfaceLights) within
-- 1,024 studs of any block's centre, the roads there counted as 1,300 parts and 110 lights (the measured share). Where
-- it breaks, that block's pack buildings become night towers, the heaviest first: never fewer buildings.
--   "dry"          the plan and the budget; nothing made
--   "apply"        City C, in the background (_G.MX_Buildings); refused while the sample stands. Owns Map.MXBuildings.CityC
--   "undo"         Map.MXBuildings.CityC gone
--   "sample"       ONE block as planned (avenues 4-5, streets 2-3: north-east of the crossing of the boulevard avenue 4
--                  and the Strip), its south row one night tower of each variant. Owns Map.MXBuildings.Sample
--   "sample-undo"  Map.MXBuildings.Sample gone
local C, mode = ...
local MODES = { dry = true, apply = true, undo = true, sample = true, ["sample-undo"] = true }
assert(MODES[mode], "mode: dry | apply | undo | sample | sample-undo")
local map = C.map
if mode == "undo" or mode == "sample-undo" then
	local name = if mode == "undo" then "CityC" else "Sample"
	local root = map:FindFirstChild("MXBuildings")
	local f = root and root:FindFirstChild(name)
	C.waypoint("Before MX buildings (" .. mode .. ")")
	if f then f:Destroy() end
	C.waypoint("MX buildings (" .. mode .. ")")
	return if f then "Map.MXBuildings." .. name .. " removed" else "nothing to remove"
end
local standing = map:FindFirstChild("MXBuildings")
assert(not (mode == "apply" and standing and standing:FindFirstChild("Sample")), "the sample stands on a City C block: \"sample-undo\" first")
assert(not (mode == "sample" and standing and standing:FindFirstChild("CityC")), "City C stands: the sample would stand inside it")
local CollectionService = game:GetService("CollectionService")
local W = C.world()
local L = C.lib()
local CC = W.CityC
local kit = C.city2("55_buildings.lua", "kit")
local V3 = Vector3.new
local MAT = Enum.Material

----------------------------------------------------------------------------------------
-- THE NIGHT TOWER: nightTower(parent, cf, w, d, h, rng, opts) -> Model; cf = the bottom centre, LookVector = the street
-- front; opts.variant = one of VARIANTS, opts.lit = the faces on a street (NormalIds, at most 3), opts.name. One solid
-- body w x h x d (near-black glass or dark concrete) and a low solid roof box: a car lands on either. On each lit face a
-- window grid dark by day and lit at night; thin light lines (0.6 wide, 0.3 proud) up its vertical edges or round its
-- crown. At most 10 parts and 3 SurfaceGuis.
-- DayNightController switches only NightLight-tagged Lights and BaseParts (setNightLight), never a SurfaceGui: so the
-- grid is a SurfaceGui lit at all hours (LightInfluence 0) on the body's face, behind a thin NightLight panel that is
-- dark glass by day (finish.lua's day look for a lit window) and gone at night (Transparency 1): one part a lit face.
-- Built, as the game's lamps are, in the night look; the attributes give the day look.
-- The game has no image of windows (no tiled image anywhere in src or the builders), so a face's grid is at most 12
-- Frames: bays across by storeys up, each cut by a UIGradient into four floor ribbons, each lit or dark; and over them
-- up to 14 dark uprights (plain Frames) that cut the ribbons into windows.
----------------------------------------------------------------------------------------
local WINDOW_DAY = Color3.fromRGB(28, 34, 44) -- build/map/finish.lua: a lit window's (and a Crown's) day colour, on Glass
local LAMP_DAY = Color3.fromRGB(190, 190, 184) -- finish.lua and C.lamp: a light fitting's day colour, on SmoothPlastic
local GLASS = { Material = MAT.Glass, Color = L.C.Glass, Reflectance = 0.14 } -- L.building's glass body
local DARK = { Material = MAT.Concrete, MaterialVariant = L.MV.DarkConcrete, Color = L.C.Stucco[3] } -- the dark facades' palette
local ROOF = { Material = MAT.Metal, MaterialVariant = L.MV.MetalSheet, Color = L.C.Metal } -- L.building's plant room
local VARIANTS = {
	{ name = "Edges", body = GLASS, window = L.C.WindowCool, line = L.C.LampCool, edges = { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } },
	{ name = "Crown", body = DARK, window = L.C.WindowWarm, line = L.C.Cyan, edges = {}, crown = true },
	{ name = "Twin", body = GLASS, window = L.C.WindowWarm, line = L.C.Cyan, edges = { { 1, -1 }, { -1, -1 } } }, -- the front two
}
local LINE, CROWN_DROP = 0.6, 1.5 -- a line's section (centred on its edge or face plane); the crown line under the roof's edge
local SIDE, HEAD, FOOT = 2, 4, 9 -- the window grid off the face's sides, under the roof, over the ground (the lobby)
local BAY_GAP, LIT_SHARE = 1.5, 0.6
local MULLION_STEP, MULLION_W, MULLION = 11, 2.2, Color3.fromRGB(14, 17, 24) -- an upright every 11 studs, in the body's dark
local COVER_OUT, COVER_T = 0.3, 0.2 -- the panel off the face, and its thickness
local ROOF_H, ROOF_SHARE = 2.6, 0.5 -- (under 3: 92_solid_check wants the roof within 3 of Height)
local function nightParts(v: any, lit: number): number
	return 2 + #v.edges + (if v.crown then 4 else 0) + lit
end
-- a part the day / night switch drives, built in its night look
local function nightLit(p: BasePart, day: { [string]: any })
	CollectionService:AddTag(p, "NightLight")
	p:SetAttribute("NightMaterial", p.Material.Name)
	p:SetAttribute("NightColor", p.Color)
	p:SetAttribute("NightTransparency", p.Transparency)
	for k, value in day do p:SetAttribute(k, value) end
end
local function windows(body: BasePart, face: Enum.NormalId, faceW: number, h: number, wa: number, ha: number, color: Color3, rng: Random)
	local g = Instance.new("SurfaceGui")
	g.Name = "Windows"
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 4
	g.LightInfluence = 0
	g.Brightness = L.LIT_BRIGHTNESS
	g.MaxDistance = 1200 -- (L.litFinish's: a lit face reads from across the streamed city)
	-- about 10 studs a storey, four storeys a Frame; the Frames to spare go across as bays, 14+ wide
	local rows = math.clamp(math.round(ha / 40), 1, 12)
	local bays = math.clamp(math.floor(wa / 14), 1, 12 // rows)
	local bw = (wa - BAY_GAP * (bays - 1)) / bays
	local other = if color == L.C.WindowWarm then L.C.WindowCool else L.C.WindowWarm
	for r = 0, rows - 1 do
		for b = 0, bays - 1 do
			local keys = { NumberSequenceKeypoint.new(0, 1) }
			for k = 0, 3 do
				if rng:NextNumber() < LIT_SHARE then
					local t0, t1, lit = (k + 0.25) / 4, (k + 0.8) / 4, rng:NextNumber(0, 0.25)
					table.insert(keys, NumberSequenceKeypoint.new(t0, 1))
					table.insert(keys, NumberSequenceKeypoint.new(t0 + 0.001, lit))
					table.insert(keys, NumberSequenceKeypoint.new(t1, lit))
					table.insert(keys, NumberSequenceKeypoint.new(t1 + 0.001, 1))
				end
			end
			if #keys > 1 then
				table.insert(keys, NumberSequenceKeypoint.new(1, 1))
				local f = Instance.new("Frame")
				f.BorderSizePixel = 0
				f.BackgroundColor3 = if rng:NextNumber() < 0.2 then other else color
				f.Position = UDim2.fromScale((SIDE + b * (bw + BAY_GAP)) / faceW, (HEAD + r * ha / rows) / h)
				f.Size = UDim2.fromScale(bw / faceW, ha / rows / h)
				local gr = Instance.new("UIGradient")
				gr.Rotation = 90 -- (its keypoints run from the top down)
				gr.Transparency = NumberSequence.new(keys)
				gr.Parent = f
				f.Parent = g
			end
		end
	end
	-- mullions: dark uprights over the ribbons, so each floor reads as a row of windows and not one band (seen 2026-11-21
	-- on the first sample: tall towers get one Frame a row and came out striped)
	local bars = math.min(math.floor(wa / MULLION_STEP) - 1, 14)
	for k = 1, bars do
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.BackgroundColor3 = MULLION
		f.ZIndex = 2
		f.Position = UDim2.fromScale((SIDE + k * wa / (bars + 1) - MULLION_W / 2) / faceW, HEAD / h)
		f.Size = UDim2.fromScale(MULLION_W / faceW, ha / h)
		f.Parent = g
	end
	g.Parent = body
end
local function nightTower(parent: Instance, cf: CFrame, w: number, d: number, h: number, rng: Random, opts: { [string]: any }): Model
	local v = opts.variant
	assert(#opts.lit <= 3, "a night tower lights at most 3 faces")
	local m = L.model(parent, opts.name)
	L.tag(m, "RideWall")
	local body = L.part(C.with(v.body, { Name = "Shaft", Size = V3(w, h, d), CFrame = cf * CFrame.new(0, h / 2, 0), Parent = m }))
	L.part(C.with(ROOF, { Name = "RoofBox", Size = V3(w * ROOF_SHARE, ROOF_H, d * ROOF_SHARE), CFrame = cf * CFrame.new(0, h + ROOF_H / 2, 0), Parent = m }))
	local line = { Material = MAT.SmoothPlastic, Color = v.line, Parent = m }
	for _, e in v.edges do
		-- (0.04 short of the ground and the roof: no face of it lies in the body's top or bottom)
		nightLit(L.deco(C.with(line, { Name = "TowerLight", Size = V3(LINE, h - 0.08, LINE), CFrame = cf * CFrame.new(e[1] * w / 2, h / 2, e[2] * d / 2) })),
			{ DayMaterial = "SmoothPlastic", DayColor = LAMP_DAY })
	end
	if v.crown then
		-- the front and back lines run on over the corners, the side ones stop at them: nothing overlaps
		local y = h - CROWN_DROP
		for _, c in { { V3(0, y, -d / 2), V3(w + LINE, LINE, LINE) }, { V3(0, y, d / 2), V3(w + LINE, LINE, LINE) },
			{ V3(-w / 2, y, 0), V3(LINE, LINE, d - LINE) }, { V3(w / 2, y, 0), V3(LINE, LINE, d - LINE) } } do
			nightLit(L.deco(C.with(line, { Name = "Crown", Size = c[2], CFrame = cf * CFrame.new(c[1]) })), { DayMaterial = "Glass", DayColor = WINDOW_DAY })
		end
	end
	for _, face in opts.lit do
		local n = Vector3.FromNormalId(face)
		local faceW = math.abs(n.Z) * w + math.abs(n.X) * d
		local out = math.abs(n.Z) * d / 2 + math.abs(n.X) * w / 2
		local wa, ha = faceW - 2 * SIDE, h - HEAD - FOOT
		local panel = L.deco({ Name = "WindowCover", Size = V3(wa, ha, COVER_T), Material = MAT.Glass, Color = WINDOW_DAY, Reflectance = 0.2, Transparency = 1,
			CFrame = cf * CFrame.new(n * (out + COVER_OUT + COVER_T / 2) + V3(0, FOOT + ha / 2, 0)) * CFrame.lookAt(Vector3.zero, n), Parent = m })
		nightLit(panel, { DayMaterial = "Glass", DayColor = WINDOW_DAY })
		windows(body, face, faceW, h, wa, ha, v.window, rng)
	end
	m.WorldPivot = cf
	m:SetAttribute("Height", h)
	return m
end
-- the body face that looks along a world direction
local function faceOf(cf: CFrame, dir: Vector3): Enum.NormalId
	local v = cf:VectorToObjectSpace(dir)
	if math.abs(v.X) > math.abs(v.Z) then
		return if v.X > 0 then Enum.NormalId.Right else Enum.NormalId.Left
	end
	return if v.Z < 0 then Enum.NormalId.Front else Enum.NormalId.Back
end

----------------------------------------------------------------------------------------
-- THE PLAN
----------------------------------------------------------------------------------------
local GAP, SETBACK = 6, 2
local F0, F1, D0, D1 = 90, 160, 80, 130 -- a lot's frontage and depth
local H0, H1 = 60, 420
local SHARE_NIGHT, SHARE_PACK = 0.55, 0.25 -- the rest kit towers
-- (the Pack holds 12 designs of 11 .. 44 parts, measured 2026-11-21; the contract's 26 .. 29 let only two of them in,
-- and the budget below is planned from each design's real count)
local PACK_PARTS = { 11, 44 }
local SAMPLE = { i = 4, j = 2 }
local REACH, MAX_PARTS, MAX_LIGHTS, ROAD_PARTS, ROAD_LIGHTS = 1024, 6500, 150, 1300, 110
local xs, zs = CC.xs, CC.zs
local PACK = game:GetService("ServerStorage").MapProps.Buildings.Pack
local packs, packNames = {}, {}
for name in kit.SIZE do
	local parts, lights = C.count(PACK[name])
	if parts >= PACK_PARTS[1] and parts <= PACK_PARTS[2] then
		packs[name] = { parts = parts, lights = lights }
		table.insert(packNames, name)
	end
end
table.sort(packNames)
assert(#packNames > 0, ("no pack building of %d..%d parts in ServerStorage.MapProps.Buildings.Pack"):format(PACK_PARTS[1], PACK_PARTS[2]))
-- the pack building that, scaled down to fit (never up), stands closest to the wished height (nil: none stands 60+ there)
local function packFor(f: number, dd: number, h: number): (string?, number?)
	local best, scale, off = nil, nil, math.huge
	for _, name in packNames do
		local s = kit.SIZE[name]
		local k = math.min(1, f / s.w, dd / s.d)
		local hk = s.h * k
		if hk >= H0 and hk <= H1 and math.abs(hk - h) < off then
			best, scale, off = name, k, math.abs(hk - h)
		end
	end
	return best, scale
end
-- a kit tower's part count depends on its size: one is built off the place and counted (+1: City 2's tower gives every
-- kit tower a Foundation). L.building makes no lights.
local probe = Instance.new("Folder")
local function kitParts(f: number, dd: number, h: number): number
	local m = L.building(probe, CFrame.identity, f, dd, h, Random.new(0), { name = "Probe", back = true })
	local parts = C.count(m)
	m:Destroy()
	return parts + 1
end
-- a street's centre line to its lots: half its deck, its sidewalk, the setback
local function inset(wide: { [number]: boolean }, k: number): number
	return (if wide[k] then CC.widths.wide / 2 + CC.sidewalk.wide else CC.widths.narrow / 2 + CC.sidewalk.narrow) + SETBACK
end
-- n frontages of F0 .. F1 that fill `len` exactly with GAP between them
local function split(len: number, n: number, rng: Random): { number }
	local extra, out = len - GAP * (n - 1) - F0 * n, {}
	for k = 1, n do
		local e = rng:NextNumber(math.max(0, extra - (F1 - F0) * (n - k)), math.min(F1 - F0, extra))
		extra -= e
		out[k] = F0 + e
	end
	return out
end
-- the lot counts that can fill a length between lo and hi exactly: { n, the shortest, the longest } each
local function fits(lo: number, hi: number): { { number } }
	local out = {}
	for n = 1, 8 do
		local a, b = math.max(lo, (F0 + GAP) * n - GAP), math.min(hi, (F1 + GAP) * n - GAP)
		if a <= b then table.insert(out, { n, a, b }) end
	end
	return out
end
local RING = CC.ring
local MX, MZ = (RING.x0 + RING.x1) / 2, (RING.z0 + RING.z1) / 2
local HX, HZ = (RING.x1 - RING.x0) / 2, (RING.z1 - RING.z0) / 2
local function wish(x: number, z: number, wide: boolean, rng: Random): number
	local mid = math.clamp(math.min(1 - math.abs(x - MX) / HX, 1 - math.abs(z - MZ) / HZ), 0, 1) -- 0 at the ring, 1 on the middle line
	return math.clamp((H0 + (H1 - H0) * mid) * (if wide then 1 else 0.7) * rng:NextNumber(0.8, 1.2), H0, H1)
end
local function rectOf(cx: number, cz: number, front: Vector3, w: number, dd: number): any
	local u = front:Cross(Vector3.yAxis)
	local r = kit.rect(cx, cz, u.X, u.Z, w, dd)
	r.gap = GAP - 0.5 -- (the kit's clearance check: a little under the gap the lots keep)
	return r
end
local function night(l: any, v: any)
	l.kind, l.variant, l.parts, l.lights = "night", v, nightParts(v, #l.streets), 0
end
local function plan(i: number, j: number): any
	local rng = Random.new(i * 100 + j)
	local b = { name = ("C%d_%d"):format(i, j), rng = rng, lots = {}, centre = V3((xs[i] + xs[i + 1]) / 2, 0, (zs[j] + zs[j + 1]) / 2) }
	local x0, x1 = xs[i] + inset(CC.wideX, i), xs[i + 1] - inset(CC.wideX, i + 1)
	local z0, z1 = zs[j] + inset(CC.wideZ, j), zs[j + 1] - inset(CC.wideZ, j + 1)
	local X, Z = x1 - x0, z1 - z0
	-- a street side's frontages, corner to corner
	local function streetFrontages(): { number }
		local o = fits(X, X)
		assert(#o > 0, b.name .. ": too narrow for its lots")
		return split(X, o[rng:NextInteger(1, #o)][1], rng)
	end
	-- an avenue side's frontages between the corner lots, and those two corner lots' depths: chosen together, so that
	-- the side fills exactly
	local function avenueFrontages(): ({ number }, number, number)
		local o = fits(Z - 2 * GAP - 2 * D1, Z - 2 * GAP - 2 * D0)
		assert(#o > 0, b.name .. ": too shallow for its side lots")
		local pick = o[rng:NextInteger(1, #o)]
		local span = rng:NextNumber(pick[2], pick[3])
		local sum = Z - 2 * GAP - span
		local dA = rng:NextNumber(math.max(D0, sum - D1), math.min(D1, sum - D0))
		return split(span, pick[1], rng), dA, sum - dA
	end
	local north, south = streetFrontages(), streetFrontages()
	local west, dNW, dSW = avenueFrontages()
	local east, dNE, dSE = avenueFrontages()
	local own = { N = CC.wideZ[j], S = CC.wideZ[j + 1], W = CC.wideX[i], E = CC.wideX[i + 1] }
	-- corner: -1 / 1 = the lot also fronts the west / east avenue
	local function add(row: string, k: number, cx: number, cz: number, front: Vector3, f: number, dd: number, corner: number)
		local streets, wide = { front }, own[row]
		if corner ~= 0 then
			table.insert(streets, V3(corner, 0, 0))
			wide = wide or own[if corner < 0 then "W" else "E"]
		end
		local l = { name = ("%s_%s%d"):format(b.name, row, k), row = row, cx = cx, cz = cz, front = front, f = f, dd = dd,
			streets = streets, rect = rectOf(cx, cz, front, f, dd), h = wish(cx, cz, wide == true, rng) }
		local roll = rng:NextNumber()
		if roll < SHARE_NIGHT then
			night(l, VARIANTS[rng:NextInteger(1, #VARIANTS)])
		elseif roll < SHARE_NIGHT + SHARE_PACK then
			local proto, scale = packFor(f, dd, l.h)
			if proto and scale then
				local s = kit.SIZE[proto]
				local c = V3(cx, 0, cz) + front * ((dd - s.d * scale) / 2) -- (its front on the lot's)
				l.kind, l.proto, l.scale, l.parts, l.lights = "pack", proto, scale, packs[proto].parts, packs[proto].lights
				l.packRect = rectOf(c.X, c.Z, front, s.w * scale, s.d * scale)
			else
				night(l, VARIANTS[rng:NextInteger(1, #VARIANTS)])
				l.unfit = true
			end
		else
			l.kind, l.parts, l.lights = "kit", kitParts(f, dd, l.h), 0
		end
		table.insert(b.lots, l)
	end
	-- a street side, west corner to east corner
	local function streetSide(name: string, list: { number }, front: Vector3, edge: number, dWest: number, dEast: number)
		local at = x0
		for k, f in list do
			local corner = if k == 1 then -1 elseif k == #list then 1 else 0
			local dd = if k == 1 then dWest elseif k == #list then dEast else rng:NextNumber(D0, D1)
			add(name, k, at + f / 2, edge - front.Z * dd / 2, front, f, dd, corner)
			at += f + GAP
		end
	end
	-- an avenue side, between its corner lots: no deeper than their frontages, so 6+ from each row's second lot too
	local function avenueSide(name: string, list: { number }, front: Vector3, edge: number, from: number, deepest: number)
		local at = from
		for k, f in list do
			local e = rng:NextNumber(D0, deepest)
			add(name, k, edge - front.X * e / 2, at + f / 2, front, f, e, 0)
			at += f + GAP
		end
	end
	streetSide("N", north, V3(0, 0, -1), z0, dNW, dNE)
	streetSide("S", south, V3(0, 0, 1), z1, dSW, dSE)
	avenueSide("W", west, V3(-1, 0, 0), x0, z0 + dNW + GAP, math.min(D1, north[1], south[1]))
	avenueSide("E", east, V3(1, 0, 0), x1, z0 + dNE + GAP, math.min(D1, north[#north], south[#south]))
	return b
end

----------------------------------------------------------------------------------------
-- PLACING
----------------------------------------------------------------------------------------
local function place(folder: Instance, l: any, rng: Random): (Model | false, string?)
	if l.kind == "kit" then
		return kit.tower(folder, l.rect, l.front, l.h, nil, l.name)
	elseif l.kind == "pack" then
		local m = kit.pack(folder, l.packRect, l.front, l.proto, l.scale, l.name)
		if m then m:SetAttribute("Height", kit.SIZE[l.proto].h * l.scale) end -- (the clone carries its unscaled height)
		return m
	end
	local r = l.rect
	local ok, why = kit.free(r)
	if not ok then return false, why end
	local lo, hi = kit.span(r)
	local base = V3(r.cx, hi - kit.SINK, r.cz)
	local cf = CFrame.lookAt(base, base + l.front)
	local lit = {}
	for _, s in l.streets do table.insert(lit, faceOf(cf, s)) end
	local m = nightTower(folder, cf, l.f, l.dd, l.h, rng, { variant = l.variant, lit = lit, name = l.name })
	kit.foundation(m, r, lo, hi)
	kit.remember(m, r)
	return m
end

local state = { phase = "plan", done = 0, total = 0, finished = false, err = nil, report = "" }
_G.MX_Buildings = state
task.spawn(function()
	local ok, err = pcall(function()
		local clock = os.clock()
		local function breathe()
			if os.clock() - clock > 0.15 then
				task.wait()
				clock = os.clock()
			end
		end
		local blocks, sample = {}, nil
		for i = 1, #xs - 1 do
			for j = 1, #zs - 1 do
				local b = plan(i, j)
				table.insert(blocks, b)
				if i == SAMPLE.i and j == SAMPLE.j then sample = b end
				breathe()
			end
		end
		local function load(b: any): (number, number)
			local parts, lights = ROAD_PARTS, ROAD_LIGHTS
			for _, o in blocks do
				for _, l in o.lots do
					if (V3(l.cx, 0, l.cz) - b.centre).Magnitude <= REACH then
						parts += l.parts
						lights += l.lights
					end
				end
			end
			return parts, lights
		end
		-- over budget: the block most over that still has a pack building swaps its heaviest one, until none is over
		local swapped = 0
		while true do
			local pick, most = nil, 1
			for _, b in blocks do
				local p, li = load(b)
				local over = math.max(p / MAX_PARTS, li / MAX_LIGHTS)
				if over > most then
					local heaviest
					for _, l in b.lots do
						if l.kind == "pack" and (not heaviest or l.lights > heaviest.lights or (l.lights == heaviest.lights and l.parts > heaviest.parts)) then
							heaviest = l
						end
					end
					if heaviest then pick, most = { b, heaviest }, over end
				end
			end
			if not pick then break end
			night(pick[2], VARIANTS[pick[1].rng:NextInteger(1, #VARIANTS)])
			swapped += 1
		end
		local maxP, maxPAt, maxL, maxLAt = 0, "", 0, ""
		for _, b in blocks do
			local p, li = load(b)
			assert(p <= MAX_PARTS and li <= MAX_LIGHTS, ("budget broken round %s with no pack building left to swap: %d parts, %d lights within %d studs (roads counted as %d / %d)")
				:format(b.name, p, li, REACH, ROAD_PARTS, ROAD_LIGHTS))
			if p > maxP then maxP, maxPAt = p, b.name end
			if li > maxL then maxL, maxLAt = li, b.name end
		end
		if mode == "sample" then
			local k = 0
			for _, l in sample.lots do
				if l.row == "S" and k < #VARIANTS then
					k += 1
					night(l, VARIANTS[k])
				end
			end
			assert(k == #VARIANTS, "the sample block's south row has fewer lots than there are night tower variants")
		end
		local count, variants, unfit, parts, lights, hLo, hHi = { night = 0, pack = 0, kit = 0 }, {}, 0, 0, 0, math.huge, 0
		for _, b in (if mode == "sample" then { sample } else blocks) do
			for _, l in b.lots do
				count[l.kind] += 1
				if l.kind == "night" then variants[l.variant.name] = (variants[l.variant.name] or 0) + 1 end
				if l.unfit then unfit += 1 end
				parts += l.parts
				lights += l.lights
				hLo, hHi = math.min(hLo, l.h), math.max(hHi, l.h)
			end
		end
		local out = {}
		local function say(fmt: string, ...)
			table.insert(out, fmt:format(...))
		end
		local vText, pText = {}, {}
		for _, v in VARIANTS do
			table.insert(vText, ("%s %d (%d..%d parts, 1..3 SurfaceGuis)"):format(v.name, variants[v.name] or 0, nightParts(v, 1), nightParts(v, 3)))
		end
		for _, name in packNames do
			table.insert(pText, ("%s (%d parts, %d lights)"):format(name, packs[name].parts, packs[name].lights))
		end
		say("%s: %d lots: %d night towers (%s), %d pack, %d kit; wished heights %.0f..%.0f", if mode == "sample" then "sample block " .. sample.name else #blocks .. " blocks",
			count.night + count.pack + count.kit, count.night, table.concat(vText, ", "), count.pack, count.kit, hLo, hHi)
		say("pack buildings of %d..%d parts: %s; %d lots wished one and none fitted (night towers); %d swapped for night towers by the budget",
			PACK_PARTS[1], PACK_PARTS[2], table.concat(pText, ", "), unfit, swapped)
		say("planned: %d parts, %d lights; within %d studs of a block centre at most %d parts (%s) and %d lights (%s), roads counted as %d / %d (limits %d / %d)",
			parts, lights, REACH, maxP, maxPAt, maxL, maxLAt, ROAD_PARTS, ROAD_LIGHTS, MAX_PARTS, MAX_LIGHTS)
		if mode == "dry" then
			state.report = table.concat(out, "\n")
			return
		end
		state.phase = "build"
		local todo = if mode == "sample" then { sample } else blocks
		for _, b in todo do state.total += #b.lots end
		C.waypoint("Before MX buildings (" .. mode .. ")")
		local folder = C.own(L.folder(map, "MXBuildings"), if mode == "sample" then "Sample" else "CityC")
		local missed = {}
		for _, b in todo do
			for _, l in b.lots do
				local m, why = place(folder, l, b.rng)
				if m then
					m:SetAttribute("MXKind", l.kind)
				else
					table.insert(missed, ("%s (%s%s)"):format(l.name, l.kind, if why then ", " .. why else ""))
				end
				state.done += 1
				breathe()
			end
		end
		C.waypoint("MX buildings (" .. mode .. ")")
		local p, li, g = C.count(folder)
		say("built %d of %d into Map.MXBuildings.%s: %d parts, %d lights, %d SurfaceGuis; not placed %d%s", state.total - #missed, state.total, folder.Name, p, li, g,
			#missed, if #missed > 0 then ": " .. table.concat(missed, ", ", 1, math.min(#missed, 20)) else "")
		state.report = table.concat(out, "\n")
	end)
	state.err = if ok then nil else tostring(err)
	state.finished = true
end)
return ("buildings (%s) started; poll _G.MX_Buildings"):format(mode)
