-- mt2/skate3.lua: the skate park, version 4 (local copy maptest2).
-- User, 2026-11-14 (v3): "for skate part remove walls ... the skatepark should be more space in its own dedicated spot
-- with the crevis indent in ground have more of them instead of just one and overall a larger one it should be the
-- entire size, and more jumps too ... add graphiti paint too for this area".
-- User, later that day (v4): "the skatepark shouldnt be next to the soccer field, as for the skatepark are the gaps in
-- the actual game, also your placement of assets is poor they are over each other", then "move the skate park, not
-- the soccer field".
-- v4: (1) it stands in the WEST slot now (between the Western Viaduct and the suburbs' west road, south of the South
-- Link), nowhere near the soccer field; (2) no holes: the ground is cut in the basin's own rounded shape, a concrete
-- collar runs round the rim, and the floor follows each bowl's real outline (found by rays; v3 cut the floor round the
-- bowl's BOX and the ground as a rectangle: both left open sky); (3) nothing stands in anything else: the layout is
-- made from the pieces' measured footprints, and the AUDIT at the end proves it (pairwise boxes + a ray grid for holes).
-- THE BASIN: one big dip, 20 deep, a curved bank all the way round (no walls). In its floor: four of the Midnight
-- Skatepark's bowls, the front straight (loop -> wooden mega jump -> loop), the reference's wooden ramps, six wooden
-- kickers; graffiti on the floor and on the bank.
-- Needs mt2/skatepark_ref.rbxm imported under Workspace.Map once (kept after that in ServerStorage.MT2Assets).
-- Owns Map.MidPark.SkatePark. Re-running rebuilds it.
local C, cfg = ...
cfg = cfg or {}
local L = C.lib()
local map = C.map
local T = workspace.Terrain
local V3 = Vector3.new
local UP = Vector3.yAxis
local ServerStorage = game:GetService("ServerStorage")
local src = map.StuntPark
local X0, X1, Z0, Z1 = cfg.X0 or -1900, cfg.X1 or -950, cfg.Z0 or 1304, cfg.Z1 or 2032 -- the basin's rim
local DEPTH = 20
local FLOOR = -DEPTH -- the floor's surface
local BANK_R, BANK_DEG, STRIPS = 56, 50, 5
local RUN = BANK_R * math.sin(math.rad(BANK_DEG)) -- 42.9: the bank's reach inward
local CORNER = 70 -- the rim's corner radius
local COLLAR = 9 -- the concrete collar round the rim: it covers the seam between the bank and the ground
local U0, V0 = X0 + RUN, Z0 + RUN -- the floor's corner: every piece below is placed from here (u = east, v = south)
local CONC = { Material = Enum.Material.Concrete, MaterialVariant = L.MV.Concrete, Color = Color3.fromRGB(146, 142, 136) }
local DARK = { Material = Enum.Material.Concrete, MaterialVariant = "DP Road Wet", Color = Color3.fromRGB(70, 70, 73) }
C.waypoint("Before skate park v4")

-- the reference pieces, kept unscaled in ServerStorage
local assets = L.folder(ServerStorage, "MT2Assets")
local ref = assets:FindFirstChild("SkateparkRef")
local fresh = map:FindFirstChild("SkateparkExport")
if fresh then
	if ref then ref:Destroy() end
	fresh.Name = "SkateparkRef"
	fresh.Parent = assets
	ref = fresh
end
assert(ref, "import mt2/skatepark_ref.rbxm under Workspace.Map first")
local mp = L.folder(map, "MidPark")
local old = mp:FindFirstChild("SkatePark")
if old then old:Destroy() end
local park = Instance.new("Folder")
park.Name = "SkatePark"
park.Parent = mp

-- inside the rounded rim, grown by `grow` studs?
local function inside(x: number, z: number, grow: number): boolean
	local cx = math.clamp(x, X0 + CORNER, X1 - CORNER)
	local cz = math.clamp(z, Z0 + CORNER, Z1 - CORNER)
	local dx, dz = x - cx, z - cz
	if dx == 0 or dz == 0 then
		return x > X0 - grow and x < X1 + grow and z > Z0 - grow and z < Z1 + grow
	end
	return dx * dx + dz * dz < (CORNER + grow) ^ 2
end

-- trees out
local removed = C.removed("Mid")
local cut = 0
for _, t in map.Forest:GetDescendants() do
	if t:IsA("Model") then
		local p = t:GetPivot().Position
		if p.X > X0 - 34 and p.X < X1 + 34 and p.Z > Z0 - 34 and p.Z < Z1 + 34 then
			t:SetAttribute("MT2Parent", t.Parent:GetFullName())
			t.Parent = removed
			cut += 1
		end
	end
end
-- the ground out, in the basin's own ROUNDED shape (2 past the rim: the collar covers that): the two straight
-- bands in tiles of 64 at most (bigger air fills fail without a word), the four corners cell by cell
local function cutRect(ax: number, bx: number, az: number, bz: number)
	for x = ax, bx - 0.01, 64 do
		for z = az, bz - 0.01, 64 do
			local x1, z1 = math.min(x + 64, bx), math.min(z + 64, bz)
			T:FillBlock(CFrame.new((x + x1) / 2, -9, (z + z1) / 2), V3(x1 - x, 26, z1 - z), Enum.Material.Air)
		end
	end
end
cutRect(X0 - 2, X1 + 2, Z0 + CORNER, Z1 - CORNER)
cutRect(X0 + CORNER, X1 - CORNER, Z0 - 2, Z1 + 2)
for _, c in { { X0 - 4, Z0 - 4 }, { X1 - CORNER, Z0 - 4 }, { X1 - CORNER, Z1 - CORNER }, { X0 - 4, Z1 - CORNER } } do
	for x = math.floor(c[1] / 4) * 4 + 2, c[1] + CORNER + 4, 4 do
		for z = math.floor(c[2] / 4) * 4 + 2, c[2] + CORNER + 4, 4 do
			if inside(x, z, 2) then
				T:FillBlock(CFrame.new(x, -9, z), V3(4, 26, 4), Enum.Material.Air)
			end
		end
	end
end

-- THE BANK: a curve from the floor (level) up to the rim (50 degrees), all the way round
local bankF = Instance.new("Folder")
bankF.Name = "Bank"
bankF.Parent = park
local bankParts = 0
-- one strip of the profile at a place on the rim: foot = where the curve meets the rim line at ground level,
-- inward = toward the basin, along = the rim's direction, length along it
local function strips(foot: Vector3, inward: Vector3, length: number, radiusAt: ((number) -> number)?)
	local along = inward:Cross(UP)
	for k = 1, STRIPS do
		local a0, a1 = math.rad(BANK_DEG * (k - 1) / STRIPS), math.rad(BANK_DEG * k / STRIPS)
		local am = (a0 + a1) / 2
		-- measured from the floor's edge outward: reach r = R sin a, height h = R (1 - cos a)
		local r, h = BANK_R * math.sin(am), BANK_R * (1 - math.cos(am))
		local pos = foot + inward * (RUN - r) + UP * (FLOOR + h)
		local normal = (inward * math.sin(am) + UP * math.cos(am)).Unit
		local chord = 2 * BANK_R * math.sin((a1 - a0) / 2) + 0.15
		local len = if radiusAt then radiusAt(RUN - r) else length
		L.part(C.with(CONC, { Name = "BankStrip", Size = V3(len, 1.4, chord),
			CFrame = CFrame.fromMatrix(pos - normal * 0.7, along, normal), Parent = bankF, Tags = { "Ramp" } }))
		bankParts += 1
	end
end
-- the collar: a flat concrete band on the ground just outside the rim (levels alternate: no two tops in one plane)
local function collar(rimPoint: Vector3, out: Vector3, length: number, level: number)
	local along = out:Cross(UP)
	L.part(C.with(CONC, { Name = "RimCollar", Size = V3(length, 1.2, COLLAR), CastShadow = false,
		CFrame = CFrame.fromMatrix(rimPoint + out * (COLLAR / 2 - 0.5) + UP * (level - 0.6), along, UP), Parent = bankF }))
	bankParts += 1
end
-- straight sides (between the rounded corners)
for _, s in {
	{ V3((X0 + X1) / 2, 0, Z0), V3(0, 0, 1), X1 - X0 - CORNER * 2 },
	{ V3((X0 + X1) / 2, 0, Z1), V3(0, 0, -1), X1 - X0 - CORNER * 2 },
	{ V3(X0, 0, (Z0 + Z1) / 2), V3(1, 0, 0), Z1 - Z0 - CORNER * 2 },
	{ V3(X1, 0, (Z0 + Z1) / 2), V3(-1, 0, 0), Z1 - Z0 - CORNER * 2 },
} do
	strips(s[1], s[2], s[3])
	collar(s[1], -s[2], s[3], 0.02)
end
-- rounded corners: the same profile swept round a quarter turn
local SEG = 6
for _, c in { { X0 + CORNER, Z0 + CORNER, 180 }, { X1 - CORNER, Z0 + CORNER, 270 }, { X1 - CORNER, Z1 - CORNER, 0 }, { X0 + CORNER, Z1 - CORNER, 90 } } do
	for s = 1, SEG do
		local phi = math.rad(c[3] + 90 * (s - 0.5) / SEG)
		local out = V3(math.cos(phi), 0, math.sin(phi))
		local step = math.rad(90 / SEG)
		strips(V3(c[1], 0, c[2]) + out * CORNER, -out, 0, function(inset: number): number
			-- as long as the arc at the strip's OUTER edge (5.2 past its middle): sized at its middle, slits
			-- opened between neighbours toward the rim
			return math.max(0.5, (CORNER - inset + 5.2) * step + 0.6)
		end)
		collar(V3(c[1], 0, c[2]) + out * CORNER, out, (CORNER + COLLAR - 0.5) * step + 0.4, if s % 2 == 0 then 0.06 else 0.1)
	end
end

-- a reference mesh at a scale, its box's centre at (x, z), turned by yaw degrees; level = the floor it stands on
local function refPart(name: string, scale: number, x: number, z: number, yaw: number, level: number, share: number): MeshPart
	local o = ref:FindFirstChild(name) :: MeshPart
	local c = o:Clone()
	c.Size = o.Size * scale
	c.Anchored = true
	c.CanCollide = true
	-- share = how far up the piece its "ground level" is (the bowl sits mostly below it, a ramp stands on it)
	local y = level - share * c.Size.Y + c.Size.Y / 2
	c.CFrame = CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw), 0) * o.CFrame.Rotation
	pcall(function() (c :: any).CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition end)
	c.Parent = park
	return c
end
local function boxOf(p: BasePart): (number, number, number, number)
	local s, cf = p.Size, p.CFrame
	local ex = math.abs(cf.RightVector.X) * s.X + math.abs(cf.UpVector.X) * s.Y + math.abs(cf.LookVector.X) * s.Z
	local ez = math.abs(cf.RightVector.Z) * s.X + math.abs(cf.UpVector.Z) * s.Y + math.abs(cf.LookVector.Z) * s.Z
	return p.Position.X - ex / 2, p.Position.X + ex / 2, p.Position.Z - ez / 2, p.Position.Z + ez / 2
end
-- THE BOWLS: four, different sizes and turns (the reference's bowl stands 0.596 of its height below its plaza).
-- { scale, u, v, yaw }. Footprints (measured): yaw 0 / 180 = 66 x 79 a unit of scale, yaw 90 / 270 = 79 x 66.
local bowls, bowlParts = {}, {}
for _, b in { { 4, 436, 366, 0 }, { 3, 126.5, 314, 90 }, { 3, 740.5, 314, 270 }, { 2.5, 129, 544.5, 90 } } do
	local p = refPart("Bowl", b[1], U0 + b[2], V0 + b[3], b[4], FLOOR, 0.596)
	local x0, x1, z0, z1 = boxOf(p)
	table.insert(bowls, { x0 + 1, x1 - 1, z0 + 1, z1 - 1 })
	table.insert(bowlParts, p)
end
-- THE FLOOR: dark wet asphalt everywhere inside the bank. Big slabs outside the bowls' boxes ...
local fx0, fx1, fz0, fz1 = X0 + RUN - 1, X1 - RUN + 1, Z0 + RUN - 1, Z1 - RUN + 1
local xs, zs = { fx0, fx1 }, { fz0, fz1 }
for _, b in bowls do
	for _, v in { b[1], b[2] } do if v > fx0 and v < fx1 then table.insert(xs, v) end end
	for _, v in { b[3], b[4] } do if v > fz0 and v < fz1 then table.insert(zs, v) end end
end
table.sort(xs); table.sort(zs)
local floorParts = 0
for j = 1, #zs - 1 do
	local runStart = nil
	for i = 1, #xs do
		local open = false
		if i < #xs then
			local cx, cz = (xs[i] + xs[i + 1]) / 2, (zs[j] + zs[j + 1]) / 2
			open = true
			for _, b in bowls do
				if cx > b[1] and cx < b[2] and cz > b[3] and cz < b[4] then open = false end
			end
		end
		if open and not runStart then
			runStart = xs[i]
		elseif not open and runStart then
			local a, bb = runStart, xs[i]
			if bb - a > 0.5 and zs[j + 1] - zs[j] > 0.5 then
				L.part(C.with(DARK, { Name = "Floor", Size = V3(bb - a, 1.2, zs[j + 1] - zs[j]),
					CFrame = CFrame.new((a + bb) / 2, FLOOR - 0.6, (zs[j] + zs[j + 1]) / 2), Parent = park }))
				floorParts += 1
			end
			runStart = nil
		end
	end
end
-- ... and inside each bowl's box the floor follows the bowl's REAL outline (a bowl is a rounded shape, not its box):
-- rays down on a 2-stud grid; every cell the bowl does not cover is floor; cells are merged into as few slabs as
-- they make
local fills = 0
do
	local rpB = RaycastParams.new()
	rpB.FilterType = Enum.RaycastFilterType.Include
	local CELL = 2
	local SAMPLES = { { 0, 0 }, { -0.49, -0.49 }, { 0.49, -0.49 }, { -0.49, 0.49 }, { 0.49, 0.49 }, { 0, -0.49 }, { 0, 0.49 }, { -0.49, 0 }, { 0.49, 0 } }
	for bi, bp in bowlParts do
		rpB.FilterDescendantsInstances = { bp }
		local b = bowls[bi]
		local nx, nz = math.ceil((b[2] - b[1]) / CELL), math.ceil((b[4] - b[3]) / CELL)
		local sx, sz = (b[2] - b[1]) / nx, (b[4] - b[3]) / nz
		local open = table.create(nx * nz, false)
		for j = 0, nz - 1 do
			for i = 0, nx - 1 do
				-- nine rays a cell (middle, corners, edges): floor wherever ANY of them misses the bowl, so the
				-- floor runs up to 2 studs under the bowl's lip instead of stopping short of it
				local miss = false
				for _, o in SAMPLES do
					if not workspace:Raycast(V3(b[1] + (i + 0.5 + o[1]) * sx, 80, b[3] + (j + 0.5 + o[2]) * sz), V3(0, -200, 0), rpB) then
						miss = true
						break
					end
				end
				open[j * nx + i + 1] = miss
			end
		end
		-- cells into slabs: first the big blocks (8 x 8 cells with no bowl in them), merged; then what is left along
		-- the bowl's edge, merged. (Merging the fine cells alone started a new 2-stud strip right across the box at
		-- every row of the outline: the floor looked raked.)
		local function merge(grid: { boolean }, gw: number, gh: number, emit: (number, number, number, number) -> ())
			for j = 0, gh - 1 do
				for i = 0, gw - 1 do
					if grid[j * gw + i + 1] then
						local w = 1
						while i + w < gw and grid[j * gw + i + w + 1] do w += 1 end
						local h = 1
						while j + h < gh do
							local all = true
							for k = i, i + w - 1 do
								if not grid[(j + h) * gw + k + 1] then all = false; break end
							end
							if not all then break end
							h += 1
						end
						for jj = j, j + h - 1 do
							for k = i, i + w - 1 do grid[jj * gw + k + 1] = false end
						end
						emit(i, j, w, h)
					end
				end
			end
		end
		local function slab(i: number, j: number, w: number, h: number)
			L.part(C.with(DARK, { Name = "FloorFill", Size = V3(w * sx, 1.2, h * sz), CastShadow = false,
				CFrame = CFrame.new(b[1] + (i + w / 2) * sx, FLOOR - 0.6, b[3] + (j + h / 2) * sz), Parent = park }))
			fills += 1
		end
		local B = 8
		local cw, ch = nx // B, nz // B
		local coarse = table.create(cw * ch, false)
		for cj = 0, ch - 1 do
			for ci = 0, cw - 1 do
				local all = true
				for j = cj * B, cj * B + B - 1 do
					for i = ci * B, ci * B + B - 1 do
						if not open[j * nx + i + 1] then all = false; break end
					end
					if not all then break end
				end
				coarse[cj * cw + ci + 1] = all
			end
		end
		merge(coarse, cw, ch, function(ci: number, cj: number, w: number, h: number)
			for j = cj * B, (cj + h) * B - 1 do
				for i = ci * B, (ci + w) * B - 1 do open[j * nx + i + 1] = false end
			end
			slab(ci * B, cj * B, w * B, h * B)
		end)
		merge(open, nx, nz, slab)
	end
end

-- JUMPS. Copies of the game's stunt pieces stand on the floor (their own plaza level is 0.2)
local function piece(name: string, x: number, z: number, yaw: number): Model
	local m = src[name]:Clone()
	local cf = m:GetBoundingBox()
	m:PivotTo(CFrame.new(x, cf.Y + FLOOR - 0.2, z) * CFrame.Angles(0, math.rad(yaw), 0) * cf.Rotation * cf:ToObjectSpace(m:GetPivot()))
	if yaw ~= 0 then
		local rot = CFrame.Angles(0, math.rad(yaw), 0)
		for _, d in m:GetDescendants() do
			local g = d:GetAttribute("GuideAxis")
			if typeof(g) == "Vector3" then d:SetAttribute("GuideAxis", rot:VectorToWorldSpace(g)) end
		end
	end
	m.Parent = park
	return m
end
local ramps = src.Ramps:GetChildren()
local function group(x0: number, z0: number, r: number, sx: number, sz: number, yaw: number, x: number, z: number, name: string)
	local m = Instance.new("Model")
	m.Name = name
	for _, part in ramps do
		if part:IsA("BasePart") and math.abs(part.Position.X - x0) < 30 and math.abs(part.Position.Z - z0) < r then
			local c = part:Clone()
			c.CFrame = CFrame.new(x, FLOOR - 0.2, z) * CFrame.Angles(0, yaw, 0) * CFrame.new(-sx, 0, -sz) * part.CFrame
			c.Parent = m
		end
	end
	m.Parent = park
end
-- the front straight along the north side: loop (310 x 186) -> wooden mega jump (210 x 44) -> loop, 12 between
local ZF = V0 + 101
piece("Loop", U0 + 160, ZF, 90)
group(1259, 595, 112, 1259, 595.5, math.pi / 2, U0 + 432, ZF, "MegaJump")
piece("Loop", U0 + 704, ZF, 90)
-- the reference's wooden ramps (they stand on the floor): DoubleRamp 130 x 105 at yaw 0 / 180, InclineRamp 145 x 137 at yaw 90
refPart("DoubleRamp", 4, U0 + 642, V0 + 500, 180, FLOOR, 0)
refPart("InclineRamp", 4, U0 + 788, V0 + 530, 90, FLOOR, 0)
refPart("DoubleRamp", 4, U0 + 436, V0 + 587, 0, FLOOR, 0)
-- wooden kickers (37 long, 40 wide): { u, v of its middle, heading x, heading z }
for _, k in { { 274.5, 300, 0, 1 }, { 595, 300, 0, 1 }, { 266, 500, 1, 0 }, { 340, 588, 0, -1 }, { 532, 588, 0, -1 }, { 642, 600, -1, 0 } } do
	-- the original climbs toward +z: turned so it climbs along the heading (its own middle is 8 behind its origin)
	local yaw = math.atan2(k[3], k[4])
	group(1160, 466, 14, 1160, 466, yaw, U0 + k[1] + 8 * k[3], V0 + k[2] + 8 * k[4], "Kicker")
end

-- GRAFFITI: the reference wall's paint as murals (thin unseen panels with the picture on top, nothing to hit)
local wallRef = nil
for _, p in ref:GetChildren() do
	if p:IsA("MeshPart") and p.Name == "default" then wallRef = p end
end
local murals = 0
if wallRef and wallRef.TextureID ~= "" then
	local function mural(cf: CFrame, w: number, d: number)
		local panel = L.deco({ Name = "Graffiti", Size = V3(w, 0.1, d), CFrame = cf, Transparency = 1, Parent = park })
		local dec = Instance.new("Decal")
		dec.Face = Enum.NormalId.Top
		dec.Texture = wallRef.TextureID
		dec.Parent = panel
		murals += 1
	end
	-- on the floor, in the open spots between the pieces: { u, v, width, depth }
	for _, g in { { 126.5, 437.5, 200, 34 }, { 795, 622, 120, 30 } } do
		mural(CFrame.new(U0 + g[1], FLOOR + 0.06, V0 + g[2]), g[3], g[4])
	end
	-- on the bank's upper slope, five along the north side and five along the south
	local am = math.rad(38)
	local r, h = BANK_R * math.sin(am), BANK_R * (1 - math.cos(am))
	for _, side in { { Z0, 1 }, { Z1, -1 } } do
		for i = 1, 5 do
			local inward = V3(0, 0, side[2])
			local normal = (inward * math.sin(am) + UP * math.cos(am)).Unit
			local pos = V3(X0 + (X1 - X0) * i / 6, FLOOR + h, side[1]) + inward * (RUN - r) + normal * 0.65
			mural(CFrame.fromMatrix(pos, inward:Cross(UP), normal), 96, 16)
		end
	end
end
-- lamps round the rim, every 160, outside the collar
local lamps = 0
for x = X0 + 75, X1 - 75, 160 do
	C.lamp(park, V3(x, -0.2, Z0 - 11), V3(0, 0, 1), { height = 26, arm = 9, brightness = 5, name = "StreetLamp" })
	C.lamp(park, V3(x, -0.2, Z1 + 11), V3(0, 0, -1), { height = 26, arm = 9, brightness = 5, name = "StreetLamp" })
	lamps += 2
end
C.waypoint("Skate park v4")

-- THE AUDIT. (1) No jump, ramp, loop or bowl may stand in another's box (2 studs apart at least) or off the floor.
local items = {}
for _, d in park:GetChildren() do
	if d:IsA("Model") and d.Name ~= "StreetLamp" then
		local cf, size = d:GetBoundingBox()
		local ex = math.abs(cf.RightVector.X) * size.X + math.abs(cf.UpVector.X) * size.Y + math.abs(cf.LookVector.X) * size.Z
		local ez = math.abs(cf.RightVector.Z) * size.X + math.abs(cf.UpVector.Z) * size.Y + math.abs(cf.LookVector.Z) * size.Z
		table.insert(items, { d.Name, cf.X - ex / 2, cf.X + ex / 2, cf.Z - ez / 2, cf.Z + ez / 2 })
	elseif d:IsA("MeshPart") then
		local a, b2, c2, d2 = boxOf(d)
		table.insert(items, { d.Name, a, b2, c2, d2 })
	end
end
local clashes = {}
local nearest = math.huge
for i = 1, #items do
	local a = items[i]
	if a[2] < fx0 - 0.5 or a[3] > fx1 + 0.5 or a[4] < fz0 - 0.5 or a[5] > fz1 + 0.5 then
		table.insert(clashes, ("%s reaches off the floor (u %.0f..%.0f v %.0f..%.0f)"):format(a[1], a[2] - U0, a[3] - U0, a[4] - V0, a[5] - V0))
	end
	for j = i + 1, #items do
		local b = items[j]
		local gap = math.max(a[2] - b[3], b[2] - a[3], a[4] - b[5], b[4] - a[5])
		nearest = math.min(nearest, gap)
		if gap < 2 then
			table.insert(clashes, ("%s (u %.0f..%.0f v %.0f..%.0f) over %s (u %.0f..%.0f v %.0f..%.0f)"):format(
				a[1], a[2] - U0, a[3] - U0, a[4] - V0, a[5] - V0, b[1], b[2] - U0, b[3] - U0, b[4] - V0, b[5] - V0))
		end
	end
end
-- (2) No holes: rays straight down every 3 studs over the whole basin and 14 past its rim. A hole = nothing under
-- the ray, or only the ground far below. Ground showing INSIDE the basin (3+ in from the rim) counts too.
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Include
rp.FilterDescendantsInstances = { park, T }
local rays, holes, grass = 0, 0, 0
local where = {}
for x = X0 - 14, X1 + 14, 3 do
	for z = Z0 - 14, Z1 + 14, 3 do
		rays += 1
		local hit = workspace:Raycast(V3(x, 60, z), V3(0, -200, 0), rp)
		local bad = false
		if not hit or (hit.Instance == T and hit.Position.Y < -3) then
			holes += 1
			bad = true
		elseif hit.Instance == T and inside(x, z, -3) then
			grass += 1
			bad = true
		end
		if bad and #where < 6 then table.insert(where, ("(%.0f, %.0f)"):format(x, z)) end
	end
end
local parts, lights = C.count(park)
local lowest = math.huge
for _, d in park:GetDescendants() do
	if d:IsA("BasePart") then lowest = math.min(lowest, d.Position.Y - d.Size.Y / 2) end
end
return ("AUDIT: %d pieces, %d clashes%s; nearest two are %.1f apart. %d rays: %d holes, %d with ground showing inside the basin%s\n"):format(
	#items, #clashes, if #clashes > 0 then ": " .. table.concat(clashes, " | ") else "", nearest, rays, holes, grass,
	if #where > 0 then " at " .. table.concat(where, " ") else "")
	.. ("skate park v4: basin x %d..%d z %d..%d (%d x %d), %d deep; bank + collar %d parts, floor %d slabs + %d fills round the bowls, 4 bowls, %d murals, %d lamps; %d parts in all, %d lights; lowest point y %.1f; %d trees moved out"):format(
		X0, X1, Z0, Z1, X1 - X0, Z1 - Z0, DEPTH, bankParts, floorParts, fills, murals, lamps, parts, lights, lowest, cut)
