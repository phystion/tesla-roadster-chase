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
-- v5 (2026-11-14, after the user's drive: "remove floating things from skatepark. fix invisible barriers, fix clipping and
-- make ramps double sided. fix gaps too", "if you cant make it double sided at least add a wall players can climb up on
-- other side of ramp", and their own hand placement in Studio: "adjusted skatepark positioning so its much better"):
--   * THE USER'S LAYOUT IS THE LAYOUT: both loops gone, the two big wooden ramps at the ends of the front straight facing
--     the mega jump, the big bowl 2.4 west. Read from their Studio edit; change these numbers only on their word.
--   * the reference pieces are PRECISE copies now (real collision: the old ones had rough hulls, the "invisible barriers"
--     and the sinking in) and drawn on both sides (a single-sided mesh is solid but unseen from behind)
--   * each bowl's rim sits level with the floor (it stood 0.6 - 1 stud proud: a kerb), the floor runs under the rim's flat
--     top, and no floor piece can stand over a bowl's inside any more (11 did: rays slipped through the rough hulls)
--   * a climbable concrete wall (tag RideWall, the game's own wall ride) on the back of each wooden ramp
--   * graffiti lies ON a bank strip (it hovered 0.7 over the curve)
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
C.waypoint("Before skate park v5")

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
-- PRECISE copies of the reference pieces. A MeshPart's collision can't be changed by a script (the old pcall did nothing:
-- the pieces kept the rough Default hulls), but a new MeshPart can be made with it. Made once per piece, kept in
-- ServerStorage.MT2Assets.SkateparkPrecise. Both sides drawn.
local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local preciseF = L.folder(assets, "SkateparkPrecise")
local function precise(name: string): MeshPart
	local have = preciseF:FindFirstChild(name)
	if have then return have :: MeshPart end
	local o = ref:FindFirstChild(name) :: MeshPart
	local m = (AssetService :: any):CreateMeshPartAsync(o.MeshId, {
		CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition, RenderFidelity = Enum.RenderFidelity.Precise })
	m.Name = name
	m.Size = o.Size
	m.CFrame = o.CFrame
	m.TextureID = o.TextureID
	m.Material = o.Material
	m.MaterialVariant = o.MaterialVariant
	m.Color = o.Color
	m.Reflectance = o.Reflectance
	m.DoubleSided = true
	m.Anchored = true
	for _, ch in o:GetChildren() do ch:Clone().Parent = m end
	m.Parent = preciseF
	return m
end
local function refPart(name: string, scale: number, x: number, z: number, yaw: number, level: number, share: number): MeshPart
	local o = precise(name)
	local c = o:Clone()
	c.Size = o.Size * scale
	c.Anchored = true
	c.CanCollide = true
	-- share = how far up the piece its "ground level" is (the bowl sits mostly below it, a ramp stands on it)
	local y = level - share * c.Size.Y + c.Size.Y / 2
	c.CFrame = CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw), 0) * o.CFrame.Rotation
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
local RIM = 0.08 -- a bowl's rim stands this far over the floor (level to drive over; never in one plane with it)
local rimMoved = {}
-- a piece's box on the ground plane (+ its top): a part, or a model of parts
local function footOf(inst: Instance): (number, number, number, number, number)
	if inst:IsA("BasePart") then
		local x0, x1, z0, z1 = boxOf(inst)
		return x0, x1, z0, z1, inst.Position.Y + inst.Size.Y / 2
	end
	local x0, x1, z0, z1, top = math.huge, -math.huge, math.huge, -math.huge, -math.huge
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") then
			local sz, cf = d.Size, d.CFrame
			local a0, a1, c0, c1 = boxOf(d)
			local ey = math.abs(cf.RightVector.Y) * sz.X + math.abs(cf.UpVector.Y) * sz.Y + math.abs(cf.LookVector.Y) * sz.Z
			x0 = math.min(x0, a0); x1 = math.max(x1, a1); z0 = math.min(z0, c0); z1 = math.max(z1, c1)
			top = math.max(top, d.Position.Y + ey / 2)
		end
	end
	return x0, x1, z0, z1, top
end
-- { scale, u, v, yaw } = the reference's bowl; { "own", u, v, scale } = THE GAME'S OWN BOWL (Map.StuntPark.Bowl: round,
-- 124 across, coping, its walls tagged Stick). The west and the south-west bowls are the game's own since 2026-11-14:
-- the user wanted the reference bowl's raised wall ("the bench sticking out") gone from those two, it is part of that
-- bowl's one mesh and can't be cut off (EditableMesh: no permission; CSG: non-manifold), and asked for the swap
-- ("Swap those two"). Scales 1.3 / 1.12: 161 and 139 across, 37 and 32 deep (the lowest point stays above y -60).
for _, b in { { 4, 433.58, 366, 0 }, { "own", 126.5, 314, 1.3 }, { 3, 740.5, 314, 270 }, { "own", 129, 544.5, 1.12 } } do
	local p: Instance
	if b[1] == "own" then
		local m = src.Bowl:Clone()
		m:ScaleTo(b[4])
		local ax0, ax1, az0, az1, top = footOf(m)
		-- its coping stands over the floor as it does over its own plaza at home (0.4 there), scaled
		m:PivotTo(m:GetPivot() + V3(U0 + b[2] - (ax0 + ax1) / 2, FLOOR + 0.4 * b[4] - top, V0 + b[3] - (az0 + az1) / 2))
		m.Parent = park
		p = m
	else
		local mesh = refPart("Bowl", b[1], U0 + b[2], V0 + b[3], b[4], FLOOR, 0.596)
		p = mesh
		local x0, x1, z0, z1 = boxOf(mesh)
		-- its rim's flat top, found by walking in from the west and the east on every third row
		local rpR = RaycastParams.new()
		rpR.FilterType = Enum.RaycastFilterType.Include
		rpR.FilterDescendantsInstances = { mesh }
		local tops = {}
		for z = z0 + 2, z1 - 2, 3 do
			for _, side in { { x0, 1 }, { x1, -1 } } do
				for k = 0, (x1 - x0) / 2 do
					local hit = workspace:Raycast(V3(side[1] + side[2] * k, 80, z), V3(0, -200, 0), rpR)
					if hit then
						if hit.Normal.Y > 0.95 and math.abs(hit.Position.Y - FLOOR) < 4 then table.insert(tops, hit.Position.Y) end
						break
					end
				end
			end
		end
		table.sort(tops)
		local rim = tops[math.max(1, #tops // 2)] or FLOOR
		mesh.CFrame += V3(0, FLOOR + RIM - rim, 0)
		table.insert(rimMoved, ("%.2f"):format(FLOOR + RIM - rim))
	end
	local x0, x1, z0, z1 = footOf(p)
	table.insert(bowls, { x0 - 1.5, x1 + 1.5, z0 - 1.5, z1 + 1.5 }) -- (its box and 1.5 round it: the grid's edge is surely outside the bowl)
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
-- ... and inside each bowl's box the floor follows the bowl's REAL outline (a bowl is a rounded shape, not its box).
-- One ray down per 1.5-stud cell, against the bowl alone. A cell is HIGH (the ray meets the bowl at floor level or
-- over it: the rim's flat top, the raised wall), LOW (it meets the bowl below the floor) or EMPTY. OUTSIDE the bowl =
-- every cell reached from the box's edge without crossing a HIGH cell (the rim is a closed ring): those are floor,
-- also where the bowl's underside bulges out below them (v4 left those open: sky showed in a slit beside the rim).
local fills, unders = 0, 0
do
	local rpB = RaycastParams.new()
	rpB.FilterType = Enum.RaycastFilterType.Include
	local CELL = 1.5
	local EMPTY, LOW, HIGH = 0, 1, 2
	for bi, bp in bowlParts do
		rpB.FilterDescendantsInstances = { bp }
		local b = bowls[bi]
		local nx, nz = math.ceil((b[2] - b[1]) / CELL), math.ceil((b[4] - b[3]) / CELL)
		local sx, sz = (b[2] - b[1]) / nx, (b[4] - b[3]) / nz
		local cls = table.create(nx * nz, EMPTY)
		for j = 0, nz - 1 do
			for i = 0, nx - 1 do
				local hit = workspace:Raycast(V3(b[1] + (i + 0.5) * sx, 80, b[3] + (j + 0.5) * sz), V3(0, -200, 0), rpB)
				cls[j * nx + i + 1] = if not hit then EMPTY elseif hit.Position.Y > FLOOR - 0.1 then HIGH else LOW
			end
		end
		-- outside: from the box's edge, never through a HIGH cell
		local outside = table.create(nx * nz, false)
		local stack = {}
		local count = 0
		local function push(i: number, j: number)
			if i >= 0 and i < nx and j >= 0 and j < nz then
				local k = j * nx + i + 1
				if cls[k] ~= HIGH and not outside[k] then
					outside[k] = true
					count += 1
					table.insert(stack, k)
				end
			end
		end
		for i = 0, nx - 1 do push(i, 0); push(i, nz - 1) end
		for j = 0, nz - 1 do push(0, j); push(nx - 1, j) end
		while #stack > 0 do
			local k = table.remove(stack) :: number
			local i, j = (k - 1) % nx, (k - 1) // nx
			push(i + 1, j); push(i - 1, j); push(i, j + 1); push(i, j - 1)
		end
		assert(count < nx * nz * 0.6, ("bowl %d: the outside ran into the bowl (%d of %d cells): its rim is not a closed ring at this cell size"):format(bi, count, nx * nz))
		-- the floor also takes the first HIGH cell beside it (it lies under the rim's flat top, which stands 0.08 over the
		-- floor: the floor's edge is hidden there, no hairline beside the rim), unless that cell also touches the bowl's
		-- inside (a rim one cell wide: the floor would poke into the bowl)
		local ring = {}
		for j = 0, nz - 1 do
			for i = 0, nx - 1 do
				local k = j * nx + i + 1
				if cls[k] == HIGH then
					local out, inner = false, false
					for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
						local ii, jj = i + d[1], j + d[2]
						if ii >= 0 and ii < nx and jj >= 0 and jj < nz then
							local kk = jj * nx + ii + 1
							if outside[kk] then out = true elseif cls[kk] ~= HIGH then inner = true end
						end
					end
					-- (the game's own bowl: its coping is one cell wide all round, and a wall slab's thickness lies under it:
					-- the floor may go under every coping cell, or a hairline stays open beside the coping)
					if out and (not inner or bp:IsA("Model")) then table.insert(ring, k) end
				end
			end
		end
		for _, k in ring do outside[k] = true end
		-- cells into slabs: first the big blocks (8 x 8 cells), merged; then what is left along the outline, merged.
		-- (Merging the fine cells alone started a new strip right across the box at every row: the floor looked raked.)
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
		local function slabs(grid: { boolean }, name: string, top: number): number
			local n = 0
			local function slab(i: number, j: number, w: number, h: number)
				local thick = 1.2 - (FLOOR - top)
				L.part(C.with(DARK, { Name = name, Size = V3(w * sx, thick, h * sz), CastShadow = false,
					CFrame = CFrame.new(b[1] + (i + w / 2) * sx, top - thick / 2, b[3] + (j + h / 2) * sz), Parent = park }))
				n += 1
			end
			local B = 8
			local cw, ch = nx // B, nz // B
			local coarse = table.create(cw * ch, false)
			for cj = 0, ch - 1 do
				for ci = 0, cw - 1 do
					local all = true
					for j = cj * B, cj * B + B - 1 do
						for i = ci * B, ci * B + B - 1 do
							if not grid[j * nx + i + 1] then all = false; break end
						end
						if not all then break end
					end
					coarse[cj * cw + ci + 1] = all
				end
			end
			merge(coarse, cw, ch, function(ci: number, cj: number, w: number, h: number)
				for j = cj * B, (cj + h) * B - 1 do
					for i = ci * B, (ci + w) * B - 1 do grid[j * nx + i + 1] = false end
				end
				slab(ci * B, cj * B, w * B, h * B)
			end)
			merge(grid, nx, nz, slab)
			return n
		end
		fills += slabs(outside, "FloorFill", FLOOR)
	end
end

-- SEAMS IN A BOWL'S COLLISION. The bowl looks whole, but its (precise) collision is made of convex pieces with small
-- openings between them (up to 7 x 4 studs: 38 of them over the four bowls; a ray, or a wheel, goes through). Under
-- every opening goes an unseen patch lying in the bowl's own surface there (fitted to the surface round the opening,
-- 0.35 under it), so nothing can drop in or catch.
local patches = 0
do
	local rpP = RaycastParams.new()
	rpP.FilterType = Enum.RaycastFilterType.Include
	rpP.FilterDescendantsInstances = { park }
	local function surface(x: number, z: number): number?
		local hit = workspace:Raycast(V3(x, 80, z), V3(0, -200, 0), rpP)
		return if hit then hit.Position.Y else nil
	end
	for _, bp in bowlParts do
		local bx0, bx1, bz0, bz1 = footOf(bp)
		local x0, z0 = math.floor(bx0), math.floor(bz0)
		local nx, nz = math.ceil(bx1 - x0) + 1, math.ceil(bz1 - z0) + 1
		local miss: { [number]: boolean } = {}
		for j = 0, nz - 1 do
			for i = 0, nx - 1 do
				if not surface(x0 + i + 0.5, z0 + j + 0.5) then miss[j * nx + i] = true end
			end
		end
		local seen: { [number]: boolean } = {}
		for k in miss do
			if not seen[k] then
				seen[k] = true
				local stack = { k }
				local i0, i1, j0, j1 = math.huge, -math.huge, math.huge, -math.huge
				while #stack > 0 do
					local c = table.remove(stack) :: number
					local i, j = c % nx, c // nx
					i0 = math.min(i0, i); i1 = math.max(i1, i); j0 = math.min(j0, j); j1 = math.max(j1, j)
					for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
						local ii, jj = i + d[1], j + d[2]
						if ii >= 0 and ii < nx and jj >= 0 and jj < nz then
							local kk = jj * nx + ii
							if miss[kk] and not seen[kk] then
								seen[kk] = true
								table.insert(stack, kk)
							end
						end
					end
				end
				-- the surface round it: the four corners of its box grown by 2
				local ax, bx = x0 + i0 - 2, x0 + i1 + 3
				local az, bz = z0 + j0 - 2, z0 + j1 + 3
				local h00, h10, h01, h11 = surface(ax, az), surface(bx, az), surface(ax, bz), surface(bx, bz)
				local n, sum = 0, 0
				for _, h in { h00, h10, h01, h11 } do
					if h then n += 1; sum += h end
				end
				if n >= 3 then
					local mean = sum / n
					local a, b2, c2, d2 = h00 or mean, h10 or mean, h01 or mean, h11 or mean
					local gx = ((b2 + d2) - (a + c2)) / 2 / (bx - ax)
					local gz = ((c2 + d2) - (a + b2)) / 2 / (bz - az)
					local normal = V3(-gx, 1, -gz).Unit
					local xAxis = V3(1, gx, 0).Unit
					xAxis = (xAxis - normal * xAxis:Dot(normal)).Unit
					local centre = V3((ax + bx) / 2, mean, (az + bz) / 2) - normal * (0.5 + 0.35)
					L.part({ Name = "BowlPatch", Size = V3(bx - ax + 1, 1, bz - az + 1), CFrame = CFrame.fromMatrix(centre, xAxis, normal),
						Transparency = 1, CastShadow = false, Material = Enum.Material.Concrete, Parent = park })
					patches += 1
				end
			end
		end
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
-- THE FRONT STRAIGHT along the north side, as the user placed it in Studio (2026-11-14): no loops; the wooden mega jump
-- in the middle, one of the reference's big wooden ramps at each end facing it
local ZF = V0 + 101
group(1259, 595, 112, 1259, 595.5, math.pi / 2, U0 + 432, ZF, "MegaJump")
local woods = {
	refPart("DoubleRamp", 4, U0 + 786.14, V0 + 87.56, 90, FLOOR, 0),
	refPart("DoubleRamp", 4, U0 + 121.08, V0 + 87.09, -90, FLOOR, 0),
	refPart("InclineRamp", 4, U0 + 788, V0 + 530, 90, FLOOR, 0),
}
-- THE OTHER SIDE OF A RAMP: a concrete wall on its tall back, tagged RideWall: the game's own wall ride takes a car
-- up it (20+ studs/s into the wall) and onto the ramp's top (user: "at least add a wall players can climb up on other
-- side of ramp"). The back = the side of the piece's box where it stands tallest.
local backs = 0
for _, p in woods do
	local x0, x1, z0, z1 = boxOf(p)
	local rpw = RaycastParams.new()
	rpw.FilterType = Enum.RaycastFilterType.Include
	rpw.FilterDescendantsInstances = { p }
	local function height(x: number, z: number): number
		local hit = workspace:Raycast(V3(x, 140, z), V3(0, -220, 0), rpw)
		return if hit then hit.Position.Y - FLOOR else 0
	end
	local N = 16
	local best, bestMean = nil, 0
	-- { fixed x or nil, fixed z or nil, outward x, outward z }
	for _, e in { { x0 + 2.5, nil, -1, 0 }, { x1 - 2.5, nil, 1, 0 }, { nil, z0 + 2.5, 0, -1 }, { nil, z1 - 2.5, 0, 1 } } do
		local hs, sum = {}, 0
		for i = 1, N do
			local t = (i - 0.5) / N
			hs[i] = height(e[1] or (x0 + (x1 - x0) * t), e[2] or (z0 + (z1 - z0) * t))
			sum += hs[i]
		end
		if sum / N > bestMean then
			bestMean = sum / N
			best = { e, hs }
		end
	end
	if best and bestMean >= 9 then
		local e, hs = best[1], best[2]
		local m = Instance.new("Model")
		m.Name = "RampBack"
		local i = 1
		while i <= N do
			if hs[i] >= 9 then
				local j, low = i, hs[i]
				while j + 1 <= N and math.abs(hs[j + 1] - hs[i]) < 3 do
					j += 1
					low = math.min(low, hs[j])
				end
				local t0, t1 = (i - 1) / N, j / N
				local tall = low + 0.4
				local size, pos
				if e[1] then -- the back runs along z
					local edge = if e[3] < 0 then x0 else x1
					size = V3(2, tall, (z1 - z0) * (t1 - t0))
					pos = V3(edge + e[3] * 0.5, FLOOR - 0.5 + tall / 2, z0 + (z1 - z0) * (t0 + t1) / 2)
				else
					local edge = if e[4] < 0 then z0 else z1
					size = V3((x1 - x0) * (t1 - t0), tall, 2)
					pos = V3(x0 + (x1 - x0) * (t0 + t1) / 2, FLOOR - 0.5 + tall / 2, edge + e[4] * 0.5)
				end
				L.part(C.with(CONC, { Name = "Wall", Size = size, CFrame = CFrame.new(pos), Parent = m }))
				i = j + 1
			else
				i += 1
			end
		end
		if #m:GetChildren() > 0 then
			CollectionService:AddTag(m, "RideWall")
			m.Parent = park
			backs += 1
		else
			m:Destroy()
		end
	end
end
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
	-- on the bank: flat on its fourth strip (30 .. 40 degrees up the curve), five along the north side and five along
	-- the south. A strip is flat, so the paint lies on it (a 16-wide panel over the curve hovered 0.7).
	local a0, a1 = math.rad(BANK_DEG * 3 / STRIPS), math.rad(BANK_DEG * 4 / STRIPS)
	local am = (a0 + a1) / 2
	local r, h = BANK_R * math.sin(am), BANK_R * (1 - math.cos(am))
	local chord = 2 * BANK_R * math.sin((a1 - a0) / 2)
	for _, side in { { Z0, 1 }, { Z1, -1 } } do
		for i = 1, 5 do
			local inward = V3(0, 0, side[2])
			local normal = (inward * math.sin(am) + UP * math.cos(am)).Unit
			local pos = V3(X0 + (X1 - X0) * i / 6, FLOOR + h, side[1]) + inward * (RUN - r) + normal * 0.04
			local panel = L.deco({ Name = "Graffiti", Size = V3(96, 0.05, chord - 0.4), CFrame = CFrame.fromMatrix(pos, inward:Cross(UP), normal), Transparency = 1, Parent = park })
			local tex = Instance.new("Texture")
			tex.Face = Enum.NormalId.Top
			tex.Texture = wallRef.TextureID
			tex.StudsPerTileU = 48
			tex.StudsPerTileV = chord - 0.4
			tex.Parent = panel
			murals += 1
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
C.waypoint("Skate park v5")

-- THE AUDIT. (1) No jump, ramp, loop or bowl may stand in another's box (2 studs apart at least) or off the floor.
local items = {}
for _, d in park:GetChildren() do
	if d:IsA("Model") and d.Name ~= "StreetLamp" and d.Name ~= "RampBack" then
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
	if d:IsA("BasePart") then
		local sz, cf = d.Size, d.CFrame
		local ey = math.abs(cf.RightVector.Y) * sz.X + math.abs(cf.UpVector.Y) * sz.Y + math.abs(cf.LookVector.Y) * sz.Z
		lowest = math.min(lowest, d.Position.Y - ey / 2)
	end
end
return ("AUDIT: %d pieces, %d clashes%s; nearest two are %.1f apart. %d rays: %d holes, %d with ground showing inside the basin%s\n"):format(
	#items, #clashes, if #clashes > 0 then ": " .. table.concat(clashes, " | ") else "", nearest, rays, holes, grass,
	if #where > 0 then " at " .. table.concat(where, " ") else "")
	.. ("skate park v5: basin x %d..%d z %d..%d (%d x %d), %d deep; bank + collar %d parts, floor %d slabs + %d fills round the bowls + %d under the rims, 4 bowls (2 the reference's, 2 the game's own), %d murals, %d lamps; %d parts in all, %d lights; lowest point y %.1f; %d trees moved out; rims moved by %s; %d ramp back walls; %d patches under seams in the bowls' collision"):format(
		X0, X1, Z0, Z1, X1 - X0, Z1 - Z0, DEPTH, bankParts, floorParts, fills, unders, murals, lamps, parts, lights, lowest, cut, table.concat(rimMoved, " "), backs, patches)
