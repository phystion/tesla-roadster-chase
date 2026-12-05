-- mt2/20_terrain.lua: the new north land's terrain (the old slab is never written). A grass plain as the old one
-- (FillBlock y -20..-2.2 = surface -0.2), the old map's kind of mountains (grass below 60 %, rock above), hills, and a
-- mountain rim along the new world's edge. Runs in the background: progress in _G.MT2_Terrain.
--   mode "apply" | "undo" (the new land back to nothing)
local C, mode = ...
local W = C.world()
local T = workspace.Terrain
local MAT = Enum.Material
local V3 = Vector3.new
local B = W.Bounds
local PAST = 128
local RECTS = {
	{ B.x0 - PAST, B.x1 + PAST, B.z0 - PAST, W.Old.z0 }, -- everything north of the old slab
	{ B.x0 - PAST, W.Old.x0, W.Old.z0, B.z1 + 130 }, -- west wing beside the old slab's north strip
	{ W.Old.x1, B.x1 + PAST, W.Old.z0, B.z1 + 130 }, -- east wing
}
local TILE = 256
local state = { phase = mode, done = 0, total = 0, flat = 0, shaped = 0, maxH = 0, err = nil, finished = false }
_G.MT2_Terrain = state
local tiles = {}
for _, r in RECTS do
	for x = r[1], r[2] - 1, TILE do
		for z = r[3], r[4] - 1, TILE do
			table.insert(tiles, { x, math.min(x + TILE, r[2]), z, math.min(z + TILE, r[4]) })
		end
	end
end
state.total = #tiles
C.waypoint("Before Loop 1 terrain (" .. mode .. ")")
task.spawn(function()
	local ok, err = pcall(function()
		local t0 = os.clock()
		for n, t in tiles do
			local x0, x1, z0, z1 = t[1], t[2], t[3], t[4]
			local skip = false
			if mode == "flatten" then
				-- only the tiles a removed mountain / hill stood on: emptied, then laid again below (plain or rim)
				skip = true
				for _, m in W.RemovedBumps do
					if m.x + m.r > x0 and m.x - m.r < x1 and m.z + m.r > z0 and m.z - m.r < z1 then skip = false break end
				end
				if not skip then
					T:FillBlock(CFrame.new((x0 + x1) / 2, 190, (z0 + z1) / 2), V3(x1 - x0, 420, z1 - z0), MAT.Air)
				end
			end
			if skip then
				-- nothing
			elseif mode == "undo" then
				T:FillBlock(CFrame.new((x0 + x1) / 2, 190, (z0 + z1) / 2), V3(x1 - x0, 420, z1 - z0), MAT.Air)
			else
				local list, rim = W.featuresIn(x0, x1, z0, z1)
				if #list == 0 and not rim then
					T:FillBlock(CFrame.new((x0 + x1) / 2, -11.1, (z0 + z1) / 2), V3(x1 - x0, 17.8, z1 - z0), MAT.Grass)
					state.flat += 1
				else
					local nx, nz = (x1 - x0) / 4, (z1 - z0) / 4
					local hs, shares, top = table.create(nx), table.create(nx), W.SURF
					for i = 1, nx do
						local hr, sr = table.create(nz), table.create(nz)
						local x = x0 + 4 * i - 2
						for k = 1, nz do
							local h, share = W.heightAt(x, z0 + 4 * k - 2, list, rim)
							hr[k], sr[k] = h, share or 0
							if h > top then top = h end
						end
						hs[i], shares[i] = hr, sr
					end
					if top > state.maxH then state.maxH = top end
					local ny = math.ceil((top + 20) / 4) + 1
					local mats, occs = table.create(nx), table.create(nx)
					for i = 1, nx do
						local mi, oi = table.create(ny), table.create(ny)
						local hr, sr = hs[i], shares[i]
						for j = 1, ny do
							local yc = -20 + 4 * j - 2
							local mj, oj = table.create(nz), table.create(nz)
							for k = 1, nz do
								local o = math.clamp((hr[k] - yc) / 4, 0, 1)
								oj[k] = o
								mj[k] = if o <= 0 then MAT.Air elseif sr[k] > 0.6 then MAT.Rock else MAT.Grass
							end
							mi[j], oi[j] = mj, oj
						end
						mats[i], occs[i] = mi, oi
					end
					T:WriteVoxels(Region3.new(V3(x0, -20, z0), V3(x1, -20 + 4 * ny, z1)), 4, mats, occs)
					state.shaped += 1
				end
			end
			state.done = n
			if os.clock() - t0 > 0.2 then
				task.wait()
				t0 = os.clock()
			end
		end
	end)
	state.err = if ok then nil else tostring(err)
	state.finished = true
	C.waypoint("Loop 1 terrain (" .. mode .. ")")
end)
return "terrain " .. mode .. " started: " .. #tiles .. " tiles; poll _G.MT2_Terrain"
