-- city2/58_landmarks.lua: City 2's district landmarks, compact ones for the free pockets the buildings left (a pocket ~100
-- long on each block's corner line outside the Halo, measured before writing this), plus dressing on what stands:
--   Gate      the WEST GATE: two dark pylons 150 tall with cyan lines either side of the road between the highway's end and
--             Shore Drive (x 4840), an arch across at 62
--   Bridges   a sky bridge between each pair of twin towers, 150 over the ground, across the skyway (land on it)
--   Port      block 0 (towards the highway): the BALLOON PORT mast, 100 tall, a round dock 48 across at 96
--   Arcade    block 1 (north): the NEON ARCADE, three light arches over a paved lane (nothing solid: drive through)
--   Launch    block 2 (north-east): the LABS LAUNCH, a 16-high kicker facing the city
--   Docks     block 3 (south-east): the SKY DOCKS, one mast with three round pads round it at 18 / 36 / 54
--   Garden    block 4 (south): the GARDEN DECK, a ramp up to a deck at 12 with two of the game's trees in planters
-- The five pocket pieces look for their own free spot in their block (nearest the middle first), so they move if the
-- buildings do.
--   Crowns    a cyan line round the roof of each of the 12 core towers
-- Every piece is checked against the roads (10+ from any deck's edge), the buildings' footprints and the edge wall; one
-- that finds no room is left out and named. Owns Map.City2Buildings.Landmarks.
--   mode "apply" | "undo"
local C, mode = ...
local W = C.world()
local L = C.lib()
local V3 = Vector3.new
local UP = Vector3.yAxis
local MAT = Enum.Material
local map = C.map
local root = L.folder(map, "City2Buildings")
local old = root:FindFirstChild("Landmarks")
if old then old:Destroy() end
if mode == "undo" then return "landmarks removed" end
local f = Instance.new("Folder")
f.Name = "Landmarks"
local CX, CZ = W.City.x, W.City.z
local CYAN, PINK, AMBER = Color3.fromRGB(70, 226, 255), Color3.fromRGB(240, 120, 255), Color3.fromRGB(255, 196, 70)
local CONC = { Material = MAT.Concrete, MaterialVariant = "DP Wall", Color = Color3.fromRGB(176, 176, 172) }
local DARK = { Material = MAT.Metal, Color = L.C.DarkMetal }
local out, skipped = {}, {}

local rects = {}
for _, g in root:GetChildren() do
	for _, m in g:GetChildren() do
		local t = string.split(m:GetAttribute("C2Rect") or "", ",")
		if #t == 6 then table.insert(rects, { cx = tonumber(t[1]), cz = tonumber(t[2]), ux = tonumber(t[3]), uz = tonumber(t[4]), hw = tonumber(t[5]), hd = tonumber(t[6]) }) end
	end
end
local function freeAt(x: number, z: number, gap: number?): boolean
	if W.sdf(x, z) > -34 or W.roadGap(x, z) < (gap or 10) then return false end
	for _, r in rects do
		local dx, dz = x - r.cx, z - r.cz
		if math.abs(dx * r.ux + dz * r.uz) <= r.hw + 10 and math.abs(-dx * r.uz + dz * r.ux) <= r.hd + 10 then return false end
	end
	return true
end
-- a block's frame: its corner line's direction (out from the middle) and the direction across it
local function frame(k: number): (Vector3, Vector3)
	local b = math.pi + k * math.pi / 3 + math.pi / 6
	return V3(math.cos(b), 0, math.sin(b)), V3(-math.sin(b), 0, math.cos(b))
end
local function at(k: number, r: number, t: number?): Vector3
	local er, et = frame(k)
	return V3(CX, 0, CZ) + er * r + et * (t or 0)
end
local function roomFor(name: string, k: number, r0: number, r1: number, half: number): boolean
	for r = r0, r1, 6 do
		for _, t in { -half, 0, half } do
			local p = at(k, r, t)
			if not freeAt(p.X, p.Z) then
				table.insert(skipped, ("%s (no room at r %d, %+d across)"):format(name, r, t))
				return false
			end
		end
	end
	return true
end
local function ground(p: Vector3): number
	return C.groundY(p.X, p.Z) or W.SURF
end
local function cyl(parent: Instance, name: string, p: Vector3, y0: number, y1: number, radius: number, props: { [string]: any }): BasePart
	return L.part(C.with(props, { Name = name, Shape = Enum.PartType.Cylinder, Size = V3(y1 - y0, radius * 2, radius * 2),
		CFrame = CFrame.new(p.X, (y0 + y1) / 2, p.Z) * CFrame.Angles(0, 0, math.pi / 2), Parent = parent }))
end
local function glow(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3): BasePart
	return L.deco({ Name = name, Size = size, CFrame = cf, Material = MAT.Neon, Color = color, Parent = parent })
end
local function model(name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m:SetAttribute("City2", true)
	m.Parent = f
	return m
end

C.waypoint("Before City 2 landmarks")

-- the WEST GATE
do
	local m = model("WestGate")
	local x, half = CX - 660, 52 -- (40 outside Shore Drive, on the west arm of the main boulevard; until the city moved: x 4840)
	local g = W.SURF
	if W.roadGap(x, W.AxisZ - half + 7) >= 10 and W.roadGap(x, W.AxisZ + half - 7) >= 10 then
		for _, s in { -1, 1 } do
			local z = W.AxisZ + s * half
			L.part(C.with(DARK, { Name = "Pylon", Size = V3(14, 152, 14), CFrame = CFrame.new(x, g + 75, z), Parent = m }))
			for _, dx in { -7.2, 7.2 } do
				glow(m, "PylonGlow", V3(0.5, 140, 1.2), CFrame.new(x + dx, g + 78, z), CYAN)
			end
		end
		L.part(C.with(DARK, { Name = "Arch", Size = V3(10, 7, half * 2 - 14), CFrame = CFrame.new(x, g + 65.5, W.AxisZ), Parent = m }))
		glow(m, "ArchGlow", V3(1.2, 0.6, half * 2 - 16), CFrame.new(x, g + 61.7, W.AxisZ), CYAN)
		table.insert(out, ("gate: pylons 150 tall 104 apart at x %d, arch at 62 over the road (58 clear)"):format(x))
	else
		table.insert(skipped, "gate (road too close)")
	end
end

-- sky bridges between the twin towers
do
	local n = 0
	for k = 0, 4, 2 do
		local er, et = frame(k)
		local c = V3(CX, 0, CZ) + er * 238
		local y = ground(c) + 150
		local m = model("SkyBridge" .. k)
		local a, b = c - et * 31, c + et * 31
		L.part(C.with(CONC, { Name = "Deck", Size = V3(62, 2.4, 16), CFrame = CFrame.fromMatrix(V3(c.X, y - 1.2, c.Z), et, UP), Parent = m }))
		for _, s in { -1, 1 } do
			L.part(C.with(DARK, { Name = "Rail", Size = V3(62, 3.2, 0.8), CFrame = CFrame.fromMatrix(V3(c.X, y + 1.6, c.Z) + er * (s * 7.6), et, UP), Parent = m }))
			glow(m, "BridgeGlow", V3(62, 0.5, 0.5), CFrame.fromMatrix(V3(c.X, y - 2.6, c.Z) + er * (s * 7.6), et, UP), PINK)
		end
		m:SetAttribute("DeckTop", V3(c.X, y, c.Z))
		n += 1
	end
	table.insert(out, ("sky bridges: %d, 62 x 16, 150 over the ground between each pair of twin towers"):format(n))
end

-- a place in block k for a footprint `hl` (half, along the line out from the middle) x `ht` (half, across): the free
-- spot nearest the middle, within 14 degrees of the block's corner line; `over` = more room (half) that must be clear of
-- BUILDINGS only (a deck high over the ground). Returns its centre, the outward direction there and the one across.
local function overClear(x: number, z: number, grow: number): boolean
	for _, r in rects do
		local dx, dz = x - r.cx, z - r.cz
		if math.abs(dx * r.ux + dz * r.uz) <= r.hw + grow and math.abs(-dx * r.uz + dz * r.ux) <= r.hd + grow then return false end
	end
	return true
end
local function findSpot(name: string, k: number, hl: number, ht: number, over: number?): (Vector3?, Vector3, Vector3)
	local b0 = math.pi + k * math.pi / 3 + math.pi / 6
	for r = 540, 750, 6 do
		for _, da in { 0, -3, 3, -6, 6, -9, 9, -12, 12, -14, 14 } do
			local a = b0 + math.rad(da)
			local er, et = V3(math.cos(a), 0, math.sin(a)), V3(-math.sin(a), 0, math.cos(a))
			local c = V3(CX, 0, CZ) + er * r
			local ok = true
			for i = -2, 2 do
				for j = -2, 2 do
					local q = c + er * (hl * i / 2) + et * (ht * j / 2)
					if not freeAt(q.X, q.Z) then ok = false break end
				end
				if not ok then break end
			end
			if ok and over and not overClear(c.X, c.Z, over) then ok = false end
			if ok then
				table.insert(rects, { cx = c.X, cz = c.Z, ux = et.X, uz = et.Z, hw = ht, hd = hl }) -- (the next landmark keeps clear of it)
				return c, er, et
			end
		end
	end
	table.insert(skipped, name .. " (no free spot in block " .. k .. ")")
	return nil, UP, UP
end

-- block 0: the BALLOON PORT mast (its dock is 96 up: only the buildings need to be clear of it)
do
	local p = findSpot("port", 0, 13, 13, 30)
	if p then
		local m = model("BalloonPort")
		local g = ground(p)
		cyl(m, "Base", p, g - 1, g + 3, 11, CONC)
		cyl(m, "Mast", p, g + 3, g + 100, 3.5, DARK)
		cyl(m, "Dock", p, g + 93.6, g + 96, 24, CONC)
		local rim = cyl(m, "DockGlow", p, g + 94.2, g + 95, 24.6, { Material = MAT.Neon, Color = AMBER, CanCollide = false, CastShadow = false })
		rim.CanQuery = false
		glow(m, "Beacon", V3(4, 6, 4), CFrame.new(p.X, g + 103, p.Z), AMBER)
		m:SetAttribute("DeckTop", V3(p.X, g + 96, p.Z))
		table.insert(out, ("balloon port: a mast at (%.0f, %.0f), its dock 48 across at %.0f"):format(p.X, p.Z, g + 96))
	end
end

-- block 1: the NEON ARCADE (light only: nothing to hit)
do
	local p, er, et = findSpot("arcade", 1, 24, 17)
	if p then
		local m = model("NeonArcade")
		local g = ground(p)
		L.part(C.with({ Material = MAT.Concrete, MaterialVariant = "DP Asphalt", Color = Color3.fromRGB(74, 74, 78) }, { Name = "Lane", Size = V3(32, 1, 48),
			CFrame = CFrame.lookAt(V3(p.X, g + 0.1, p.Z), V3(p.X, g + 0.1, p.Z) + er), Parent = m }))
		for i, d in { -18, 0, 18 } do
			local c = p + er * d
			local col = if i % 2 == 1 then PINK else CYAN
			for _, s2 in { -1, 1 } do
				glow(m, "ArchPost", V3(1, 26, 1), CFrame.new(c.X + et.X * s2 * 15, g + 13.4, c.Z + et.Z * s2 * 15), col)
			end
			glow(m, "ArchTop", V3(31, 1, 1), CFrame.fromMatrix(V3(c.X, g + 26.4, c.Z), et, UP), col)
		end
		table.insert(out, ("neon arcade at (%.0f, %.0f): three light arches 30 wide, 26 high, 18 apart over a paved lane"):format(p.X, p.Z))
	end
end

-- block 2: the LABS LAUNCH, a kicker facing the city (its lip towards the middle)
do
	local p, er, et = findSpot("launch", 2, 24, 17)
	if p then
		local m = model("LabsLaunch")
		local g = ground(p)
		local H, LEN = 16, 46
		local centre = V3(p.X, g + H / 2, p.Z)
		L.part(C.with(CONC, { Name = "Kicker", Size = V3(32, H, LEN), CFrame = CFrame.lookAt(centre, centre + er), Tags = { "Ramp" }, Parent = m }), "WedgePart")
		local up = (-er * LEN + V3(0, H, 0)).Unit
		for _, s2 in { -1, 1 } do
			local q = centre + et * (s2 * 16.4) + V3(0, 0.5, 0)
			glow(m, "KickerGlow", V3(0.6, 0.6, math.sqrt(LEN * LEN + H * H)), CFrame.lookAt(q, q + up), CYAN)
		end
		local lip = p - er * (LEN / 2)
		table.insert(out, ("labs launch at (%.0f, %.0f): a kicker 32 wide, %d long, %d high, its lip %.0f from the middle, facing the city"):format(p.X, p.Z, LEN, H, (lip - V3(CX, 0, CZ)).Magnitude))
	end
end

-- block 3: the SKY DOCKS: one mast, three round pads round it at 18 / 36 / 54
do
	local p, er, et = findSpot("docks", 3, 38, 38)
	if p then
		local m = model("SkyDocks")
		local g = ground(p)
		cyl(m, "Mast", p, g - 1, g + 58, 3.2, DARK)
		local list = {}
		for i = 1, 3 do
			local a = (i - 1) * 2 * math.pi / 3
			local c = p + (er * math.cos(a) + et * math.sin(a)) * 21
			local y = g + 18 * i
			cyl(m, "Pad", c, y - 2.4, y, 16, CONC)
			local rim = cyl(m, "PadGlow", c, y - 1.7, y - 0.9, 16.6, { Material = MAT.Neon, Color = CYAN, CanCollide = false, CastShadow = false })
			rim.CanQuery = false
			L.part(C.with(DARK, { Name = "Arm", Size = V3(1.6, 1.6, 21), CFrame = CFrame.lookAt(V3((p.X + c.X) / 2, y - 3.2, (p.Z + c.Z) / 2), V3(c.X, y - 3.2, c.Z)), Parent = m }))
			table.insert(list, ("%.0f"):format(y))
		end
		table.insert(out, ("sky docks at (%.0f, %.0f): a mast with three round pads 32 across round it, tops at %s"):format(p.X, p.Z, table.concat(list, " / ")))
	end
end

-- block 4: the GARDEN DECK
do
	local p, er, et = findSpot("garden", 4, 30, 20)
	if p then
		local m = model("GardenDeck")
		local g = ground(p)
		local H = 12
		local rc = V3(p.X, g + H / 2, p.Z) - er * 15
		L.part(C.with(CONC, { Name = "Ramp", Size = V3(36, H, 30), CFrame = CFrame.lookAt(rc, rc - er), Tags = { "Ramp" }, Parent = m }), "WedgePart")
		local dc = V3(p.X, g + H / 2, p.Z) + er * 15
		L.part(C.with(CONC, { Name = "Deck", Size = V3(36, H, 30), CFrame = CFrame.lookAt(dc, dc + er), Parent = m }))
		local FALL = game:GetService("ServerStorage").MapProps.Fall
		local rng = Random.new(41)
		for _, s2 in { -1, 1 } do
			local q = dc + et * (s2 * 11) + er * 7
			L.part(C.with({ Material = MAT.Concrete, MaterialVariant = "DP Curb", Color = Color3.fromRGB(150, 150, 150) }, { Name = "Planter", Size = V3(9, 1.6, 9), CFrame = CFrame.new(q.X, g + H + 0.8, q.Z), Parent = m }))
			local tree = L.fallTree(FALL.Tree1, V3(q.X, g + H + 1.6, q.Z), rng, 0.8, m)
			tree:SetAttribute("City2", true)
		end
		local e = dc + er * 15.3
		glow(m, "DeckGlow", V3(36, 0.5, 0.5), CFrame.fromMatrix(V3(e.X, g + H - 0.6, e.Z), et, UP), AMBER)
		table.insert(out, ("garden deck at (%.0f, %.0f): a 30-long ramp up to a deck 36 x 30 at %d, two trees in planters"):format(p.X, p.Z, H))
	end
end

-- a cyan line round each core tower's roof
do
	local n = 0
	local core = root:FindFirstChild("Core")
	for _, b in (core and core:GetChildren() or {}) do
		local t = string.split(b:GetAttribute("C2Rect") or "", ",")
		local body = b:FindFirstChild("Body")
		if #t == 6 and body then
			local cx, cz, ux, uz, hw, hd = tonumber(t[1]), tonumber(t[2]), tonumber(t[3]), tonumber(t[4]), tonumber(t[5]), tonumber(t[6])
			local y = body.Position.Y + body.Size.Y / 2 - 3
			local u, v = V3(ux, 0, uz), V3(-uz, 0, ux)
			local m = model("Crown_" .. b.Name)
			for _, s in { -1, 1 } do
				glow(m, "Crown", V3(hw * 2 + 0.8, 1.4, 0.5), CFrame.fromMatrix(V3(cx, y, cz) + v * (s * (hd + 0.3)), u, UP), CYAN)
				glow(m, "Crown", V3(hd * 2 + 0.8, 1.4, 0.5), CFrame.fromMatrix(V3(cx, y, cz) + u * (s * (hw + 0.3)), v, UP), CYAN)
			end
			n += 1
		end
	end
	table.insert(out, ("crowns: a cyan line round the roof of %d core towers"):format(n))
end

f.Parent = root
C.waypoint("City 2 landmarks")
local parts = C.count(f)
return ("%s\nlandmarks: %d parts; left out: %s"):format(table.concat(out, "\n"), parts, if #skipped > 0 then table.concat(skipped, "; ") else "none")
