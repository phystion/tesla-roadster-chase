-- map-update/build/10_terrain.lua: the LAND of the bigger world (terrain only; no parts).
--   * NEW land outside the old slab (x -2800..4000, z -2400..3600) out to x -3968..4992, z -4992: grass with gentle
--     relief, hills, jump mounds, the mountain rim round the new perimeter, level beds under the new roads, the
--     sites and the parking areas (build/world.lua is the design). The old mountains that stick out past the old
--     slab are kept as they are.
--   * OLD land is changed only where the plan needs it: the two new ridges that close the Divide (raise only) and
--     the beds, embankments and cuts of the new roads and the railway's climb. Every old tile is copied to
--     ServerStorage.MapUpdateRemoved.TerrainBefore before its first change (build/terra.lua).
-- Idempotent: each run first pastes every copy back (the old land exactly as it was, tunnel bores undone too),
-- clears the new land, then builds again. So after this file run 21_tunnels.lua again (it bores the tunnels).
-- Modes: "apply" (default), "dry" (counts only, changes nothing), "undo" (old land back, new land removed).
-- Run (edit mode, the copy only): the result is in _G.MU_Terrain (a table: done, total, phase, result).
--   local H = game:GetService("HttpService")
--   local G = loadstring(H:GetAsync("http://127.0.0.1:58761/%5Bupdate%202%20tree/map-update/tools/guard.lua", true))()
--   task.spawn(function() _G.MU_Terrain.result = G.load("build/10_terrain.lua", G, "apply") end)
local G, MODE = ...
MODE = MODE or "apply"
G.check("10_terrain")
local W = G.load("build/world.lua", G)
local Terra = G.load("build/terra.lua", G, W)
local T = workspace.Terrain
local AIR, WATER, GROUND = Enum.Material.Air, Enum.Material.Water, Enum.Material.Ground
local GRASSY = { [Enum.Material.Grass] = true, [Enum.Material.LeafyGrass] = true }

local state = { done = 0, total = 0, phase = "start", result = nil :: string? }
_G.MU_Terrain = state
local t0 = os.clock()
local EX = W.Extent
local OLD = W.Old
local corr = W.corridors()
local outcrops = W.outcrops()
W.leaves()
local siteProblems = W.checkSites()
assert(#siteProblems == 0, "stunt sites: " .. table.concat(siteProblems, "; "))
local RB = W.RidgeBox

-- tiles ---------------------------------------------------------------------------------------
local newTiles, seamTiles, oldTiles = {}, {}, {}
for tx = EX.x0 // 128, EX.x1 // 128 - 1 do
	for tz = EX.z0 // 128, EX.z1 // 128 - 1 do
		local kind = Terra.kind(tx, tz)
		if kind == "new" then
			table.insert(newTiles, { tx, tz })
		elseif kind == "seam" then
			table.insert(seamTiles, { tx, tz })
		else
			local x0, z0 = tx * 128, tz * 128
			local ridge = x0 + 128 > RB[1] - 8 and x0 < RB[2] + 8 and z0 + 128 > RB[3] - 8 and z0 < RB[4] + 8
			if ridge or W.corridorTiles[(tx + 512) * 1024 + (tz + 512)] then
				table.insert(oldTiles, { tx, tz })
			end
		end
	end
end
state.total = #newTiles + #seamTiles + #oldTiles
local report = {}
local function say(fmt: string, ...)
	table.insert(report, string.format(fmt, ...))
end
say("terrain %s: tiles new %d, seam %d, old to edit %d; corridor segments %d; rock outcrops %d", MODE, #newTiles, #seamTiles, #oldTiles, W.corridorCount, #outcrops)
if MODE == "dry" then
	state.phase = "done"
	return table.concat(report, "\n")
end

G.waypoint("Before map update terrain (" .. MODE .. ")")

-- 1. the old land back as it was ------------------------------------------------------------------
state.phase = "restore"
local restored = Terra.restoreAll()
say("old tiles pasted back from their copies: %d", restored)

if MODE == "undo" then
	state.phase = "clear"
	for _, t in newTiles do
		T:FillRegion(Terra.region(t[1], t[2]), 4, AIR)
		state.done += 1
	end
	-- seam tiles: their copies were pasted back (the old content); ones never copied hold only new land
	local n = 0
	for _, t in seamTiles do
		if not Terra.store():FindFirstChild(string.format("T_%d_%d", t[1], t[2])) then
			T:FillRegion(Terra.region(t[1], t[2]), 4, AIR)
			n += 1
		end
	end
	Terra.forget()
	G.waypoint("Map update terrain undone")
	say("undo: %d new tiles cleared, %d seam tiles cleared, copies deleted", #newTiles, n)
	state.phase = "done"
	return table.concat(report, "\n")
end

-- helpers ---------------------------------------------------------------------------------------
local colsNew, colsOld, colsKept, degrassed = 0, 0, 0, 0
local maxH, minH = -math.huge, math.huge

-- the column's design on new land: height, forced material
local function design(x: number, z: number): (number, Enum.Material?)
	local h, mat = W.shape(W.natural(x, z), x, z)
	return h, mat
end

-- a tile of new land (nothing was there): arrays over the height range it needs
local function buildNew(tx: number, tz: number)
	local x0, z0 = tx * 128, tz * 128
	local hs, ms = table.create(34), table.create(34)
	local lo, hi = math.huge, -math.huge
	for ix = 0, 33 do
		local hrow, mrow = table.create(34), table.create(34)
		local x = x0 + ix * 4 - 2
		for iz = 0, 33 do
			local h, m = design(x, z0 + iz * 4 - 2)
			hrow[iz + 1], mrow[iz + 1] = h, m or false
			if ix >= 1 and ix <= 32 and iz >= 1 and iz <= 32 then
				lo, hi = math.min(lo, h), math.max(hi, h)
			end
		end
		hs[ix + 1], ms[ix + 1] = hrow, mrow
	end
	maxH, minH = math.max(maxH, hi), math.min(minH, lo)
	-- deep base beside the old sea (its floor is at -30) and under cuts
	local seaSide = z0 + 128 > 2100 and (x0 + 128 > OLD.x0 - 160 and x0 < OLD.x1 + 160)
	local base = if seaSide then -32 else W.BASE
	local yBase = math.min(base, 4 * math.floor((lo - 14) / 4))
	local yTop = 4 * math.ceil((hi + 6) / 4)
	local ny = (yTop - yBase) / 4
	local mats, occs = table.create(32), table.create(32)
	for ix = 1, 32 do
		local mc, oc = table.create(ny), table.create(ny)
		for iy = 1, ny do
			mc[iy], oc[iy] = table.create(32, AIR), table.create(32, 0)
		end
		mats[ix], occs[ix] = mc, oc
	end
	for ix = 1, 32 do
		local x = x0 + ix * 4 - 2
		for iz = 1, 32 do
			local h = hs[ix + 1][iz + 1]
			local m = ms[ix + 1][iz + 1]
			if not m then
				local sx = math.abs(hs[ix + 2][iz + 1] - hs[ix][iz + 1]) / 8
				local sz = math.abs(hs[ix + 1][iz + 2] - hs[ix + 1][iz]) / 8
				m = W.material(h, math.max(sx, sz), x, z0 + iz * 4 - 2)
			end
			Terra.column(mats, occs, ix, iz, yBase, h, m, false, false, math.min(base, 4 * math.floor((h - 14) / 4)))
			colsNew += 1
		end
	end
	T:FillRegion(Terra.region(tx, tz), 4, AIR) -- whatever an earlier run left
	T:WriteVoxels(Region3.new(Vector3.new(x0, yBase, z0), Vector3.new(x0 + 128, yTop, z0 + 128)), 4, mats, occs)
end

-- a tile that held terrain before the update (old slab, or the band where its mountains stick out)
local function buildOver(tx: number, tz: number)
	local x0, z0 = tx * 128, tz * 128
	Terra.keep(tx, tz)
	local region = Terra.region(tx, tz)
	local mats, occs = T:ReadVoxels(region, 4)
	local Y0 = Terra.YLO
	-- targets
	local target, forced, exist = table.create(32), table.create(32), table.create(32)
	local changed = false
	for ix = 1, 32 do
		local trow, frow, erow = table.create(32, false), table.create(32, false), table.create(32, false)
		local x = x0 + ix * 4 - 2
		for iz = 1, 32 do
			local z = z0 + iz * 4 - 2
			local ex, iyTop = Terra.surface(mats, occs, ix, iz, Y0)
			if W.inOld(x, z) then
				if ex then
					erow[iz] = ex
					local rr = W.ridge(x, z)
					local r = if rr > 0.3 then rr + W.SURF else -math.huge -- (no ridge here: nothing to raise)
					local h, m, touched = W.shape(math.max(ex, r), x, z)
					if touched or r > ex + 0.05 then
						trow[iz], frow[iz] = h, m or false
					end
				end
			else
				-- new land; an old mountain's foot that reaches here stays where it is higher
				if not (ex == nil and iyTop > 0) then -- (never over water)
					local h, m = design(x, z)
					if ex == nil or ex < h - 0.3 then
						trow[iz], frow[iz] = h, m or false
						if ex then
							erow[iz] = ex
						end
					else
						colsKept += 1
					end
				end
			end
		end
		target[ix], forced[ix], exist[ix] = trow, frow, erow
	end
	local function hAt(ix: number, iz: number): number?
		local row = target[ix]
		if not row then
			return nil
		end
		local v = row[iz]
		if v then
			return v
		end
		local e = exist[ix][iz]
		return e or nil
	end
	for ix = 1, 32 do
		local x = x0 + ix * 4 - 2
		for iz = 1, 32 do
			local h = target[ix][iz]
			if h then
				local z = z0 + iz * 4 - 2
				local ex = exist[ix][iz]
				local m = forced[ix][iz]
				local bed = m == GROUND
				if not m then
					local a, b = hAt(ix - 1, iz) or h, hAt(ix + 1, iz) or h
					local c, d = hAt(ix, iz - 1) or h, hAt(ix, iz + 1) or h
					m = W.material(h, math.max(math.abs(b - a), math.abs(d - c)) / 8, x, z)
				end
				local old = W.inOld(x, z)
				if ex and math.abs(h - ex) <= 0.05 then
					-- the height stays; a road bed loses its grass
					if bed then
						local _, iyTop = Terra.surface(mats, occs, ix, iz, Y0)
						for iy = math.max(1, iyTop - 1), iyTop do
							if GRASSY[mats[ix][iy][iz]] then
								mats[ix][iy][iz] = GROUND
								degrassed += 1
								changed = true
							end
						end
					end
				else
					-- (beside the old sea the new land goes down to its floor, -30)
					local seaSide = not old and z > 2100 and x > OLD.x0 - 160 and x < OLD.x1 + 160
					local base = math.min(if seaSide then -32 else W.BASE, 4 * math.floor((h - 14) / 4))
					Terra.column(mats, occs, ix, iz, Y0, h, m, ex ~= nil, bed, base)
					changed = true
					if old then
						colsOld += 1
					else
						colsNew += 1
					end
					maxH, minH = math.max(maxH, h), math.min(minH, h)
				end
			end
		end
	end
	if changed then
		T:WriteVoxels(region, 4, mats, occs)
	end
end

-- 2. build ---------------------------------------------------------------------------------------
local function run(list: { { number } }, fn: (number, number) -> (), phase: string, every: number)
	state.phase = phase
	for i, t in list do
		fn(t[1], t[2])
		state.done += 1
		if i % every == 0 then
			task.wait()
		end
	end
end
run(oldTiles, buildOver, "old tiles (ridges, road beds)", 4)
run(seamTiles, buildOver, "seam tiles", 4)
run(newTiles, buildNew, "new land", 12)

G.waypoint("Map update terrain")
say("columns: new land %d, old land changed %d (grass off a bed only: %d), old mountain feet kept %d; heights %.1f .. %.1f; copies kept %d; %.1f s",
	colsNew, colsOld, degrassed, colsKept, minH, maxH, #Terra.store():GetChildren(), os.clock() - t0)
state.phase = "done"
return table.concat(report, "\n")
