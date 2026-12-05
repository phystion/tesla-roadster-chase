-- city2/20_terrain.lua: the new land east of the old slab (x 4000 on) and the sea round it. The old slab is never
-- written, except that tiles west of W.MergeX (where the old mountains overhang the old edge) keep every existing solid
-- voxel. Land = W.sdf <= 0 (the land bridge + City 2's round shore), a sand beach sloping to the old sea's floor, the
-- old sea's water level. Runs in the background: progress in _G.C2_Terrain.
--   mode "apply" | "undo" (tiles east of W.MergeX back to nothing) | "count" (how the tiles would be laid)
local C, mode = ...
local W = C.world()
local T = workspace.Terrain
local MAT = Enum.Material
local V3 = Vector3.new
local S = W.Slab
local TILE = 256
local Y0 = -32
local state = { phase = mode, done = 0, total = 0, sea = 0, land = 0, shaped = 0, merged = 0, err = nil, finished = false }
_G.C2_Terrain = state
local MATS = { Grass = MAT.Grass, Sand = MAT.Sand, Ground = MAT.Ground, Pavement = MAT.Pavement, Rock = MAT.Rock }
local tiles = {}
for x = S.x0, S.x1 - 1, TILE do
	for z = S.z0, S.z1 - 1, TILE do
		-- classify from a 9 x 9 lattice of the land's signed distance
		local dmin, dmax = math.huge, -math.huge
		for i = 0, 8 do
			for k = 0, 8 do
				local d = W.sdf(x + TILE * i / 8, z + TILE * k / 8)
				dmin, dmax = math.min(dmin, d), math.max(dmax, d)
			end
		end
		-- (every land tile is "shaped" since the platform: hills, benches and road beds almost everywhere, and a shaped
		-- tile also writes the water out of what was sea)
		local kind = "shaped"
		if x >= W.MergeX and dmin > 190 then kind = "sea" end
		table.insert(tiles, { x, z, kind })
		state[kind] += 1
	end
end
state.total = #tiles
if mode == "count" then
	state.finished = true
	return ("%d tiles: sea %d, flat land %d, shaped %d"):format(#tiles, state.sea, state.land, state.shaped)
end
C.waypoint("Before City 2 terrain (" .. mode .. ")")
task.spawn(function()
	local ok, err = pcall(function()
		local t0 = os.clock()
		for n, t in tiles do
			local x0, z0, kind = t[1], t[2], t[3]
			local x1, z1 = x0 + TILE, z0 + TILE
			local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
			if mode == "undo" then
				if x0 >= W.MergeX then
					for y = -40, 24, 32 do
						T:FillBlock(CFrame.new(cx, y + 16, cz), V3(TILE, 32, TILE), MAT.Air)
					end
				end
			elseif kind == "sea" then
				T:FillBlock(CFrame.new(cx, -26, cz), V3(TILE, 8, TILE), MAT.Sand)
				T:FillBlock(CFrame.new(cx, -12.5, cz), V3(TILE, 19, TILE), MAT.Water)
			elseif kind == "land" then
				T:FillBlock(CFrame.new(cx, (Y0 - 2.2) / 2, cz), V3(TILE, -2.2 - Y0, TILE), MAT.Grass)
			else
				local nx, nz = TILE / 4, TILE / 4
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
				-- to 44 at least there, so nothing of it is left in the air; the mountain is as tall as it was)
				local ny = math.ceil((math.max(top + 6, if x0 < 6400 then 44 else 0) - Y0) / 4)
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
			end
			state.done = n
			if os.clock() - t0 > 0.15 then
				task.wait()
				t0 = os.clock()
			end
		end
	end)
	state.err = if ok then nil else tostring(err)
	state.finished = true
	C.waypoint("City 2 terrain (" .. mode .. ")")
end)
return ("terrain %s started: %d tiles (sea %d, flat land %d, shaped %d); poll _G.C2_Terrain"):format(mode, #tiles, state.sea, state.land, state.shaped)
