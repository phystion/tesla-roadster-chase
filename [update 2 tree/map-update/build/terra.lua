-- map-update/build/terra.lua: terrain helpers shared by the terrain and tunnel builders.
--   local Terra = G.load("build/terra.lua", G, W)      -- W = build/world.lua's table (loaded here when not given)
-- Tiles are 128 x 128 studs (32 x 32 voxel columns), tile (tx, tz) covers x tx*128 .. +128, z tz*128 .. +128.
-- Before a builder changes terrain that was there before the map update (the old slab and the 256-stud band round
-- it where its mountains stick out), the tile is copied as it is into
-- ServerStorage.MapUpdateRemoved.TerrainBefore (a TerrainRegion per tile, attributes TX / TZ), once. Terra.restoreAll()
-- pastes every copy back: the old terrain exactly as it was.
--   Terra.kind(tx, tz) -> "old" | "seam" | "new"
--   Terra.keep(tx, tz) -> true when a copy was made now (false: there was one already, or the tile is "new")
--   Terra.restoreAll() -> n tiles pasted back
--   Terra.forget() -> deletes the copies (after an undo)
--   Terra.surface(mats, occs, ix, iz, y0) -> height?, iy   the top of a column read with ReadVoxels (nil: empty or water)
--   Terra.column(mats, occs, ix, iz, y0, h, mat, keepBelow) writes a column so its surface is at h
--   Terra.bore(cf, size, margin?) carves an air box (the terrain bulges 2 studs into a carved box: margin, default 3, is added)
local G, W0 = ...
local ServerStorage = game:GetService("ServerStorage")
local T = workspace.Terrain
local W = W0 or G.load("build/world.lua", G)
local OLD = W.Old

local Terra = {}
Terra.TILE = 128
Terra.YLO, Terra.YHI = -64, 448 -- what a copy holds (studs)
local AIR, WATER = Enum.Material.Air, Enum.Material.Water

local function store(): Folder
	local root = ServerStorage:FindFirstChild("MapUpdateRemoved")
	if not root then
		root = Instance.new("Folder")
		root.Name = "MapUpdateRemoved"
		root.Parent = ServerStorage
	end
	local f = root:FindFirstChild("TerrainBefore")
	if not f then
		f = Instance.new("Folder")
		f.Name = "TerrainBefore"
		f.Parent = root
	end
	return f
end
Terra.store = store

function Terra.kind(tx: number, tz: number): string
	local x0, z0 = tx * 128, tz * 128
	local x1, z1 = x0 + 128, z0 + 128
	if x0 >= OLD.x0 and x1 <= OLD.x1 and z0 >= OLD.z0 and z1 <= OLD.z1 then
		return "old"
	elseif x1 <= OLD.x0 - 256 or x0 >= OLD.x1 + 256 or z1 <= OLD.z0 - 256 or z0 >= OLD.z1 + 256 then
		return "new"
	end
	return "seam"
end

local function cells(tx: number, tz: number): Region3int16
	return Region3int16.new(
		Vector3int16.new(tx * 32, Terra.YLO / 4, tz * 32),
		Vector3int16.new(tx * 32 + 31, Terra.YHI / 4 - 1, tz * 32 + 31)
	)
end

function Terra.region(tx: number, tz: number, y0: number?, y1: number?): Region3
	return Region3.new(Vector3.new(tx * 128, y0 or Terra.YLO, tz * 128), Vector3.new(tx * 128 + 128, y1 or Terra.YHI, tz * 128 + 128))
end

local index: { [string]: TerrainRegion }? = nil
local function copies(): { [string]: TerrainRegion }
	if not index then
		index = {}
		for _, c in store():GetChildren() do
			if c:IsA("TerrainRegion") then
				(index :: any)[c.Name] = c
			end
		end
	end
	return index :: any
end

function Terra.keep(tx: number, tz: number): boolean
	if Terra.kind(tx, tz) == "new" then
		return false
	end
	local name = string.format("T_%d_%d", tx, tz)
	local have = copies()
	if have[name] then
		return false
	end
	local tr = T:CopyRegion(cells(tx, tz))
	tr.Name = name
	tr:SetAttribute("TX", tx)
	tr:SetAttribute("TZ", tz)
	tr.Parent = store()
	have[name] = tr
	return true
end

function Terra.restoreAll(): number
	local n = 0
	for _, tr in copies() do
		local tx, tz = tr:GetAttribute("TX"), tr:GetAttribute("TZ")
		if type(tx) == "number" and type(tz) == "number" then
			T:PasteRegion(tr, Vector3int16.new(tx * 32, Terra.YLO / 4, tz * 32), true)
			n += 1
			if n % 12 == 0 then
				task.wait()
			end
		end
	end
	return n
end

function Terra.forget()
	local f = store()
	f:Destroy()
	index = nil
end

-- The surface of a column of a ReadVoxels result whose first layer's bottom is y0: the top solid voxel's bottom
-- + 2 + 4 x its occupancy (measured: exact on level ground, within 0.3 on slopes). nil when the column is empty
-- or its top is water.
function Terra.surface(mats: any, occs: any, ix: number, iz: number, y0: number): (number?, number)
	local col, ocol = mats[ix], occs[ix]
	for iy = #col, 1, -1 do
		local m = col[iy][iz]
		if m ~= AIR then
			if m == WATER then
				return nil, iy
			end
			local o = ocol[iy][iz]
			if o > 0 then
				return y0 + (iy - 1) * 4 + 2 + 4 * o, iy
			end
		end
	end
	return nil, 0
end

-- Write a column so its surface is at h: full voxels under the top one, the top one's occupancy from h, air above.
-- keepBelow: voxels that are solid already keep their material (only empty ones get `mat`); top2: the two top voxels
-- always take `mat` (grass off a road bed).
function Terra.column(mats: any, occs: any, ix: number, iz: number, y0: number, h: number, mat: Enum.Material, keepBelow: boolean, top2: boolean?, base: number?)
	local col, ocol = mats[ix], occs[ix]
	local k = math.floor((h - 2) / 4)
	local occ = (h - 2 - 4 * k) / 4
	if occ < 0.02 then
		k -= 1
		occ = 1
	end
	local topIy = (4 * k - y0) / 4 + 1
	local baseIy = ((base or -20) - y0) / 4 + 1 -- nothing under this layer is filled (the slab's underside stays)
	for iy = 1, #col do
		if iy > topIy then
			col[iy][iz] = AIR
			ocol[iy][iz] = 0
		elseif iy == topIy then
			if col[iy][iz] == AIR or not keepBelow or top2 then
				col[iy][iz] = mat
			end
			ocol[iy][iz] = occ
		elseif iy >= baseIy then
			if col[iy][iz] == AIR or not keepBelow or (top2 and iy == topIy - 1) then
				col[iy][iz] = mat
			end
			ocol[iy][iz] = 1
		end
	end
end

-- A tunnel bore, voxel by voxel (FillBlock would leave half-filled voxels round the box: holes in a thin roof).
-- a, b = the two portal faces' centres on the road's node level; half = the footprint's half width (the walls' outer
-- faces + 2: terrain bulges 2 studs into a hole); level(t) = the road's node level at t (0 at a, 1 at b);
-- under = how far under that level the terrain floor's surface goes (the deck and walkways cover it);
-- roofTop(t) = the top of the roof part; cover = the least land left over the roof (the land is raised to it where
-- it is thinner: over the portals). Per column: floor at level - under, air up to the first cell 2.5+ over the
-- roof's top, that cell full, the land above as it was. Returns columns bored, columns whose land was raised.
function Terra.tunnel(a: Vector3, b: Vector3, half: number, level: (number) -> number, under: number, roofTop: (number) -> number, cover: number, mat: Enum.Material?): (number, number)
	local dir = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	local len = dir.Magnitude
	dir = dir.Unit
	local lat = dir:Cross(Vector3.yAxis)
	local fill = mat or Enum.Material.Rock
	local minX, maxX = math.min(a.X, b.X) - half - 4, math.max(a.X, b.X) + half + 4
	local minZ, maxZ = math.min(a.Z, b.Z) - half - 4, math.max(a.Z, b.Z) + half + 4
	local bored, raised = 0, 0
	local Y0 = Terra.YLO
	for tx = math.floor(minX / 128), math.floor(maxX / 128) do
		for tz = math.floor(minZ / 128), math.floor(maxZ / 128) do
			-- any column of this tile in the footprint?
			local cols = {}
			for ix = 1, 32 do
				local x = tx * 128 + ix * 4 - 2
				for iz = 1, 32 do
					local z = tz * 128 + iz * 4 - 2
					local rx, rz = x - a.X, z - a.Z
					local along = rx * dir.X + rz * dir.Z
					local side = rx * lat.X + rz * lat.Z
					if along >= 0 and along <= len and math.abs(side) <= half then
						table.insert(cols, { ix, iz, along / len })
					end
				end
			end
			if #cols > 0 then
				Terra.keep(tx, tz)
				local region = Terra.region(tx, tz)
				local mats, occs = T:ReadVoxels(region, 4)
				for _, c in cols do
					local ix, iz, t = c[1], c[2], c[3]
					local col, ocol = mats[ix], occs[ix]
					local ny = #col
					local floorH = level(t) - under
					local k = math.floor((floorH - 2) / 4)
					local occ = (floorH - 2 - 4 * k) / 4
					if occ < 0.02 then
						k -= 1
						occ = 1
					end
					local floorIy = (4 * k - Y0) / 4 + 1
					local ceilY = 4 * math.ceil((roofTop(t) + 2.5) / 4)
					local ceilIy = (ceilY - Y0) / 4 + 1
					-- the land's top here before
					local top = Terra.surface(mats, occs, ix, iz, Y0)
					for iy = floorIy - 1, ceilIy - 1 do
						if iy >= 1 and iy <= ny then
							if iy < floorIy then
								if col[iy][iz] == AIR then
									col[iy][iz] = Enum.Material.Ground
								end
								ocol[iy][iz] = 1
							elseif iy == floorIy then
								col[iy][iz] = Enum.Material.Ground
								ocol[iy][iz] = occ
							else
								col[iy][iz] = AIR
								ocol[iy][iz] = 0
							end
						end
					end
					-- the roof's first cell full; the land over it at least `cover` thick
					if ceilIy <= ny then
						if col[ceilIy][iz] == AIR or col[ceilIy][iz] == WATER then
							col[ceilIy][iz] = fill
						end
						ocol[ceilIy][iz] = 1
					end
					local want = ceilY + cover
					if top == nil or top < want then
						local k2 = math.floor((want - 2) / 4)
						local occ2 = (want - 2 - 4 * k2) / 4
						if occ2 < 0.02 then
							k2 -= 1
							occ2 = 1
						end
						local topIy = (4 * k2 - Y0) / 4 + 1
						for iy = ceilIy + 1, math.min(ny, topIy) do
							if col[iy][iz] == AIR or col[iy][iz] == WATER then
								col[iy][iz] = fill
							end
							ocol[iy][iz] = if iy == topIy then occ2 else 1
						end
						raised += 1
					end
					bored += 1
				end
				T:WriteVoxels(region, 4, mats, occs)
			end
		end
	end
	return bored, raised
end

-- An air box through whatever terrain is there (the copies of the old tiles it touches are made first).
function Terra.bore(cf: CFrame, size: Vector3, margin: number?): number
	local m = margin or 3
	local s = size + Vector3.new(2 * m, 2 * m, 2 * m)
	-- tiles under the box's footprint
	local hx = math.abs(cf.RightVector.X) * s.X / 2 + math.abs(cf.UpVector.X) * s.Y / 2 + math.abs(cf.LookVector.X) * s.Z / 2
	local hz = math.abs(cf.RightVector.Z) * s.X / 2 + math.abs(cf.UpVector.Z) * s.Y / 2 + math.abs(cf.LookVector.Z) * s.Z / 2
	local kept = 0
	for tx = math.floor((cf.X - hx - 4) / 128), math.floor((cf.X + hx + 4) / 128) do
		for tz = math.floor((cf.Z - hz - 4) / 128), math.floor((cf.Z + hz + 4) / 128) do
			if Terra.keep(tx, tz) then
				kept += 1
			end
		end
	end
	T:FillBlock(cf, s, AIR)
	return kept
end

return Terra
