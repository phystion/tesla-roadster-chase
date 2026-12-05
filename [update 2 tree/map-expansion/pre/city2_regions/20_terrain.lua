-- city2/20_terrain.lua: the new land east of the old slab (x 4000 on) and the sea round it. The old slab is never
-- written, except that tiles west of W.MergeX (where the old mountains overhang the old edge) keep every existing solid
-- voxel. Land = W.sdf <= 0 (the land bridge + City 2's round shore), a sand beach sloping to the old sea's floor, the
-- old sea's water level. Runs in the background: progress in _G.C2_Terrain.
--   mode "apply" | "undo" (tiles east of W.MergeX back to nothing) | "count" (how the tiles would be laid)
-- (2026-11-21, for map-expansion/20_terrain.lua: W.Slabs = several slabs, a slab's last tiles cut to its edge;
-- W.TerrainRecord = a name: NEW terrain only: a tile that holds terrain today is kept as it is, the tiles written are
-- recorded in C.removed(W.TerrainRecord) and "undo" clears exactly those; "count" also says how many tiles hold
-- terrain today and estimates the heights' cost; C.job / C.label name the progress table and the waypoints.)
local C, mode = ...
local W = C.world()
local T = workspace.Terrain
local MAT = Enum.Material
local V3 = Vector3.new
local TILE = 256
local Y0 = -32
local LABEL = C.label or "City 2"
local state = { phase = mode, done = 0, total = 0, sea = 0, land = 0, shaped = 0, merged = 0, kept = 0, err = nil, finished = false, report = nil }
_G[(C.job or "C2") .. "_Terrain"] = state
local MATS = { Grass = MAT.Grass, Sand = MAT.Sand, Ground = MAT.Ground, Pavement = MAT.Pavement, Rock = MAT.Rock }
local record = W.TerrainRecord
local tiles = {}
for _, S in W.Slabs or { W.Slab } do
	for x = S.x0, S.x1 - 1, TILE do
		for z = S.z0, S.z1 - 1, TILE do
			local x1, z1 = math.min(x + TILE, S.x1), math.min(z + TILE, S.z1)
			-- classify from a 9 x 9 lattice of the land's signed distance
			local dmin, dmax = math.huge, -math.huge
			for i = 0, 8 do
				for k = 0, 8 do
					local d = W.sdf(x + (x1 - x) * i / 8, z + (z1 - z) * k / 8)
					dmin, dmax = math.min(dmin, d), math.max(dmax, d)
				end
			end
			-- (every land tile is "shaped" since the platform: hills, benches and road beds almost everywhere, and a shaped
			-- tile also writes the water out of what was sea)
			local kind = "shaped"
			if x >= W.MergeX and dmin > 190 then kind = "sea" end
			table.insert(tiles, { x, z, kind, x1, z1 })
			state[kind] += 1
		end
	end
end
-- (new terrain) a tile holds terrain today when the voxel layer at the sea floor's level has any: every terrain of the
-- map, land or sea, has some there
local function holds(t): boolean
	local v = T:ReadVoxelChannels(Region3.new(V3(t[1], W.FLOOR - 4, t[2]), V3(t[4], W.FLOOR + 4, t[5])):ExpandToGrid(4), 4, { "SolidOccupancy", "LiquidOccupancy" })
	for _, channel in { v.SolidOccupancy, v.LiquidOccupancy } do
		for _, plane in channel do
			for _, row in plane do
				for _, o in row do
					if o > 0 then return true end
				end
			end
		end
	end
	return false
end
local function recordList(): ModuleScript
	local f = C.removed(record)
	local m = f:FindFirstChild("Tiles")
	if not m then
		m = Instance.new("ModuleScript")
		m.Name = "Tiles"
		m.Source = "return {}"
		m.Parent = f
	end
	return m
end
if mode == "undo" and record then
	tiles = loadstring(recordList().Source)()
end
state.total = #tiles
if mode == "count" then
	state.finished = true
	local text = ("%d tiles: sea %d, flat land %d, shaped %d"):format(#tiles, state.sea, state.land, state.shaped)
	if record then
		local held, sample = 0, nil
		for _, t in tiles do
			if holds(t) then held += 1 end
			if t[3] == "shaped" then sample = sample or t end
		end
		local secs = 0
		if sample then
			local c0 = os.clock()
			for x = sample[1] + 2, sample[4], 4 do
				for z = sample[2] + 2, sample[5], 4 do W.height(x, z) end
			end
			secs = (os.clock() - c0) * state.shaped
		end
		text ..= ("; %d hold terrain today (kept as they are); the shaped tiles' heights take about %.0f s, then their voxel writes"):format(held, secs)
	end
	return text
end
C.waypoint("Before " .. LABEL .. " terrain (" .. mode .. ")")
task.spawn(function()
	local written = {}
	local ok, err = pcall(function()
		local t0 = os.clock()
		for n, t in tiles do
			local x0, z0, kind, x1, z1 = t[1], t[2], t[3], t[4], t[5]
			local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
			if mode == "undo" then
				if record or x0 >= W.MergeX then
					for y = -40, 24, 32 do
						T:FillBlock(CFrame.new(cx, y + 16, cz), V3(x1 - x0, 32, z1 - z0), MAT.Air)
					end
				end
			elseif record and holds(t) then
				state.kept += 1
			elseif kind == "sea" then
				T:FillBlock(CFrame.new(cx, -26, cz), V3(x1 - x0, 8, z1 - z0), MAT.Sand)
				T:FillBlock(CFrame.new(cx, -12.5, cz), V3(x1 - x0, 19, z1 - z0), MAT.Water)
				table.insert(written, t)
			elseif kind == "land" then
				T:FillBlock(CFrame.new(cx, (Y0 - 2.2) / 2, cz), V3(x1 - x0, -2.2 - Y0, z1 - z0), MAT.Grass)
				table.insert(written, t)
			else
				local nx, nz = (x1 - x0) / 4, (z1 - z0) / 4
				local hs, ms, top = table.create(nx), table.create(nx), 0
				for i = 1, nx do
					local hr, mr = table.create(nz), table.create(nz)
					local x = x0 + 4 * i - 2
					for k = 1, nz do
						local h, m = W.height(x, z0 + 4 * k - 2)
						hr[k], mr[k] = h, MATS[m]
						if h > top then top = h end
					end
					hs[i], ms[i] = hr, mr
				end
				-- (west of x 6400 the island of the first build stood up to 32 high where the land may now be lower: written
				-- to 44 at least there, so nothing of it is left in the air; the mountain is as tall as it was. New terrain
				-- has no first build under it.)
				local ny = math.ceil((math.max(top + 6, if x0 < 6400 and not record then 44 else 0) - Y0) / 4)
				local region = Region3.new(V3(x0, Y0, z0), V3(x1, Y0 + 4 * ny, z1))
				local old = if x0 < W.MergeX then T:ReadVoxelChannels(region, 4, { "SolidMaterial", "SolidOccupancy" }) else nil
				local mats, occs, liq = table.create(nx), table.create(nx), table.create(nx)
				for i = 1, nx do
					local mi, oi, li = table.create(ny), table.create(ny), table.create(ny)
					local hr, mr = hs[i], ms[i]
					for j = 1, ny do
						local yc = Y0 + 4 * j - 2
						local mj, oj, lj = table.create(nz), table.create(nz), table.create(nz)
						local water = math.clamp((W.SEA - (yc - 2)) / 4, 0, 1)
						for k = 1, nz do
							local h = hr[k]
							local o = math.clamp((h - yc) / 4, 0, 1)
							local m = if o > 0 then mr[k] else MAT.Air
							local l = if h < W.SEA + 0.4 and o < 1 then water else 0
							-- the old mountains reach to x ~4158 at most: only columns west of 4160 keep what is there
							if old and x0 + 4 * i - 2 < 4160 then
								local eo = old.SolidOccupancy[i][j][k]
								local em = old.SolidMaterial[i][j][k]
								-- (the old slab has no sand or bare ground east of x 4000: those are an earlier run's, never kept)
								if eo > o and em ~= MAT.Sand and em ~= MAT.Ground then
									o, m, l = eo, em, 0
									state.merged += 1
								end
							end
							oj[k], mj[k], lj[k] = o, m, l
						end
						mi[j], oi[j], li[j] = mj, oj, lj
					end
					mats[i], occs[i], liq[i] = mi, oi, li
				end
				T:WriteVoxelChannels(region, 4, { SolidMaterial = mats, SolidOccupancy = occs, LiquidOccupancy = liq })
				table.insert(written, t)
			end
			state.done = n
			if os.clock() - t0 > 0.15 then
				task.wait()
				t0 = os.clock()
			end
		end
	end)
	state.err = if ok then nil else tostring(err)
	if record then
		-- (also after an error: the record holds exactly what is written and not yet cleared)
		local m = recordList()
		local list = if mode == "undo" then table.move(tiles, state.done + 1, #tiles, 1, {}) else loadstring(m.Source)()
		if mode ~= "undo" then table.move(written, 1, #written, #list + 1, list) end
		if #list == 0 then
			m:Destroy()
		else
			local rows = {}
			for _, t in list do table.insert(rows, ('{ %d, %d, "%s", %d, %d }'):format(t[1], t[2], t[3], t[4], t[5])) end
			m.Source = "return {\n" .. table.concat(rows, ",\n") .. "\n}\n"
		end
	end
	state.report = ("terrain %s: %d of %d tiles done, %d kept as they were"):format(mode, state.done, #tiles, state.kept)
	state.finished = true
	C.waypoint(LABEL .. " terrain (" .. mode .. ")")
end)
return ("terrain %s started: %d tiles (sea %d, flat land %d, shaped %d); poll _G.%s_Terrain"):format(mode, #tiles, state.sea, state.land, state.shaped, C.job or "C2")
