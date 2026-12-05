-- build/map/roadterrain.lua (main place, 2026-11-07, map-fix session): no terrain showing through roads and paved
-- ground.
-- User, 2026-11-07, with a shot of the Ring's NE banked corner (brown triangles on the asphalt by the inner barrier):
-- "fix the clipping dirt in the road", then "might just be curved roads in general like this so if it is fix for all".
-- Cause: roads.lua's L.cutTerrainForRoads trims voxels with lib's applyTerrainCaps, whose rule (surface = voxel bottom
-- + 2.9 + 2 x occupancy) is right only near occupancy 0.45. Measured on 60k flat columns (a full voxel under the top
-- one): the surface is at bottom + 2 + 4 x occupancy, i.e. the voxel's centre + 4 x occupancy. On the Ring's four
-- banked corners (bank 5: the inner edge 2.1 under the road plane) that left a full voxel at y -8..-4 whose surface
-- is -2.0: 0 to 0.1 under the inner lanes' deck and up through it where the deck's triangles dip (+0.06 at most by
-- raycast; what renders shows more). The Home lot's east edge had terrain 0.5 over the asphalt.
-- What it does: samples every road and paved surface (Map.Roads decks, sidewalks, junction pads, dirt roads, city
-- streets; the districts' level hard surfaces under y 6) on a COARSE grid, then a FINE grid round anything flagged.
-- A fine sample counts when its surface is what you see from above (no curb, kerb or other part over it) and the
-- terrain is above it or under NEAR below it. For each such sample the voxel columns round it whose centres are
-- under a hard surface (so what changes is hidden) are lowered until the terrain is TARGET under it: the drop is
-- shared by those columns' interpolation weights, taken off the column's occupancy from the top (4 studs a whole
-- voxel), then measured again once the terrain's collision has caught up (frames later: a "write" ends the call),
-- and a sample still closer than NEAR gets another round (ROUNDS at most). The open ground within GUARD_REACH of
-- every lowered column is measured before and after: where it dropped more than VIS_DIP, or now bares the buried
-- foot of a kerb, barrier or sidewalk beside it (seen on the Home lot's kerb corners and the VG sidewalk with a
-- plain cap), the lowered columns round it are put back exactly as they were. A column is never lowered
-- more than MAX_DROP and never in another agent's area (StuntPark, SkyPark, CityStunts, Missions, Upgrade, + 4
-- studs); a sample with no such column round it is reported, not carved. Terrain more than Y_REACH over a surface is
-- left (tunnel roofs, hills over a deck). Grass in a lowered column becomes Ground (no blades through the deck).
-- Undo: before every write, Terrain:CopyRegion of exactly the cells written -> ServerStorage.RoadTerrainUndo2026_11_07
-- (TerrainRegions; attributes Corner = the min cell, Order); "undo" pastes them back newest first (so the oldest copy
-- of a cell wins) and deletes the folder.
-- Pass order: after every terrain writer (terrain, roads, stunts, citystunts, finish):
--   ... finish -> breakables -> stuntspots -> overlaps -> barriergaps -> roadterrain -> ridewalls -> bounds -> verify.
-- Run in edit mode (the project served on 127.0.0.1:58761). Whole job in one call (yields; an idle Studio):
--   local RT = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/build/map/roadterrain.lua", true))()
--   return RT.run("dry")            -- or "apply", "check" (scan + report only), "undo"
-- In a Studio someone is playing in, a slice per call (state kept in _G.RoadTerrainState):
--   return RT.run("dry", 1.5)       -- call again until it answers DONE; "apply" after a finished "dry" reuses its scan
-- RT.reset() forgets the state; RT.undoArea(x0, x1, z0, z1) pastes back only the saved regions in that box.
-- Only Map.Roads surfaces are fixed; the districts' (the Home lot, the Venue plaza...) are reported (FIX_DISTRICTS).
-- Main place only; apply / undo sit between ChangeHistoryService waypoints.

local HttpService = game:GetService("HttpService")
local CHS = game:GetService("ChangeHistoryService")
local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")

local MAIN = 122379697375766
local NEAR = 0.3 -- a visible surface with terrain closer than this under it (or any over it) is fixed
local TARGET = 0.8 -- afterwards the terrain is at least this far under every fixed sample
local COARSE = 2 -- first pass grid
local FLAG = 0.5 -- the first pass flags terrain closer than this (a plain road's ground is 0.6 under its deck)
local FINE = 0.5 -- second pass grid, +-FINE_REACH round each flagged sample
local FINE_REACH = 1.5
local MAX_DROP = 2.5 -- never lower a column more than this
local MIN_WEIGHT = 0.3 -- a sample whose lowerable columns weigh less than this can't be fixed unseen
local Y_REACH = 8 -- terrain more than this over a surface is not this pass's
local KEEP_MARGIN = 4
local KEEP_BELOW = 14 -- another agent's part counts as keep-out when its bottom is under this height
local ROUNDS = 4
local GUARD_REACH = 5 -- open ground this close to a lowered column is watched
local VIS_DIP = 0.5 -- a watched point may drop this much at most (and never bare a part's buried foot)
local RESTORE_ROUNDS = 6
local REUSE_DRY = 900 -- s: "apply" reuses a finished dry run this fresh
local UNDO = "RoadTerrainUndo2026_11_07"
local STATE = "RoadTerrainState"

local DISTRICTS = { "Downtown", "Uptown", "Suburbs", "Coast", "Home", "Industrial", "Escapes", "Venue" }
-- The districts' surfaces are scanned and reported, not fixed: the Home lot's edges and the Venue plaza sit inside
-- 0.7-tall kerbs / thin slabs with open ground right behind them, and lowering under them showed there (2026-11-07:
-- the guard put back 76 of the Home lot's and Venue's columns and one more sat at its limit).
local FIX_DISTRICTS = false
local KEEP_OUT = { "StuntPark", "SkyPark", "CityStunts", "Missions", "Upgrade" }
local NOT_SURFACE = { Underside = true, SoundWall = true, Pier = true, PierCap = true, FlyBarrier = true, Barrier = true, Girder = true }
local ROAD_MV = { ["DP Road Wet"] = true, ["Asphalt 2"] = true, ["Concrete 1"] = true, ["DP Asphalt"] = true }
local GRASSY = { [Enum.Material.Grass] = true, [Enum.Material.LeafyGrass] = true }

local T = workspace.Terrain
local V3 = Vector3.new
local AIR, WATER = Enum.Material.Air, Enum.Material.Water

local function map(): Instance?
	return workspace:FindFirstChild("Map")
end

local function bounds(p: BasePart): (Vector3, Vector3)
	local cf, s = p.CFrame, p.Size / 2
	local mn, mx = V3(math.huge, math.huge, math.huge), V3(-math.huge, -math.huge, -math.huge)
	for _, a in { -1, 1 } do
		for _, b in { -1, 1 } do
			for _, c in { -1, 1 } do
				local w = cf:PointToWorldSpace(V3(a * s.X, b * s.Y, c * s.Z))
				mn, mx = mn:Min(w), mx:Max(w)
			end
		end
	end
	return mn, mx
end

-- Map.Roads: decks, flares, pads, city streets, sidewalks, corners, driveways, dirt roads (not barriers, piers, rails)
local function roadSurface(p: Instance): boolean
	if not p:IsA("BasePart") or not p.CanCollide or p.Transparency >= 1 or NOT_SURFACE[p.Name] then
		return false
	end
	if p.MaterialVariant == "DP Barrier" then
		return false
	end
	if ROAD_MV[p.MaterialVariant] then
		return true
	end
	return p.Material == Enum.Material.Ground and p.Parent ~= nil and p.Parent.Parent ~= nil and p.Parent.Parent.Name == "Dirt"
end

-- the districts' level hard surfaces near the ground (finish.lua's clearTerrainUnderSurfaces set)
local function districtSurface(p: Instance): boolean
	if not (p:IsA("BasePart") and p.CanCollide and p.Transparency < 1) then
		return false
	end
	if not ((p:IsA("Part") and p.Shape == Enum.PartType.Block) or p:IsA("WedgePart")) then
		return false
	end
	local mn, mx = bounds(p)
	return mx.Y < 6 and mx.Y > -6 and (mx.X - mn.X) >= 3 and (mx.Z - mn.Z) >= 3 and (mx.Y - mn.Y) <= 12
end

-- ray params --------------------------------------------------------------------------------------------------
local terrainOnly = RaycastParams.new()
terrainOnly.FilterType = Enum.RaycastFilterType.Include
terrainOnly.FilterDescendantsInstances = { T }
terrainOnly.IgnoreWater = true
local onePart = RaycastParams.new()
onePart.FilterType = Enum.RaycastFilterType.Include

local function solidParams(): RaycastParams
	local m = map() :: Instance
	local list: { Instance } = { T }
	for _, n in { "Roads", "Downtown", "Uptown", "Suburbs", "Coast", "Home", "Industrial", "Escapes", "Venue", "EdgeWall", "EdgeWallNorth",
		"StuntPark", "SkyPark", "CityStunts", "Missions", "Upgrade" } do
		local f = m:FindFirstChild(n)
		if f then
			table.insert(list, f)
		end
	end
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Include
	p.FilterDescendantsInstances = list
	p.RespectCanCollide = true
	p.IgnoreWater = true
	return p
end

-- state -------------------------------------------------------------------------------------------------------
local S: any = nil
local function new(mode: string): any
	return {
		mode = mode, phase = "collect", t0 = os.clock(), started = os.time(),
		parts = {}, isSurface = {}, pi = 1, coarse = 0, flagged = 0,
		fine = {}, fineList = {}, fi = 1,
		near = {}, -- { x, z, deckY, gap, part }
		pokes = 0, nearN = 0, hidden = 0, worst = {},
		keep = {}, cols = {}, colList = {}, unfixable = {}, clamped = 0,
		round = 0, written = 0, regions = 0, history = {},
		orig = {}, guards = {}, guardSeen = {}, restoreRounds = 0, putBack = 0,
	}
end

local function key(cx: number, cz: number): string
	return cx .. "," .. cz
end

-- keep-out boxes (other agents' parts + margin; not their trees), hashed by 64-stud cells
local VEGETATION = { Tree1 = true, Tree3 = true, Palm = true, Bush = true, Grass1 = true, Grass2 = true, Grass3 = true, Grass4 = true, FallenTree = true }
local function buildKeep()
	local m = map() :: Instance
	for _, n in KEEP_OUT do
		local f = m:FindFirstChild(n)
		if f then
			for _, p in f:GetDescendants() do
				local mn, mx = Vector3.zero, Vector3.zero
				if p:IsA("BasePart") then
					mn, mx = bounds(p)
				end
				-- near the ground only: a deck floating high over a road (the climbs) doesn't care about its terrain
				if p:IsA("BasePart") and not (p.Parent and VEGETATION[p.Parent.Name]) and p.Name ~= "Trunk" and p.Name ~= "Foliage" and mn.Y < KEEP_BELOW then
					local box = { mn.X - KEEP_MARGIN, mx.X + KEEP_MARGIN, mn.Z - KEEP_MARGIN, mx.Z + KEEP_MARGIN, n }
					for gx = math.floor(box[1] / 64), math.floor(box[2] / 64) do
						for gz = math.floor(box[3] / 64), math.floor(box[4] / 64) do
							local k = key(gx, gz)
							S.keep[k] = S.keep[k] or {}
							table.insert(S.keep[k], box)
						end
					end
				end
			end
		end
	end
end
local function keepOut(cx: number, cz: number): string?
	local x0, z0 = cx * 4, cz * 4
	local list = S.keep[key(math.floor((x0 + 2) / 64), math.floor((z0 + 2) / 64))]
	if list then
		for _, b in list do
			if x0 + 4 > b[1] and x0 < b[2] and z0 + 4 > b[3] and z0 < b[4] then
				return b[5]
			end
		end
	end
	return nil
end

-- phases ------------------------------------------------------------------------------------------------------
local function collect()
	local m = map() :: Instance
	for _, p in m.Roads:GetDescendants() do
		if roadSurface(p) then
			table.insert(S.parts, p)
			S.isSurface[p] = true
		end
	end
	local nRoads = #S.parts
	for _, n in DISTRICTS do
		local f = m:FindFirstChild(n)
		if f then
			for _, p in f:GetDescendants() do
				if districtSurface(p) then
					table.insert(S.parts, p)
					S.isSurface[p] = true
				end
			end
		end
	end
	S.nRoads = nRoads
	buildKeep()
	S.solid = solidParams()
	S.phase = "coarse"
end

local function addFine(x: number, z: number, y: number)
	for dx = -FINE_REACH, FINE_REACH, FINE do
		for dz = -FINE_REACH, FINE_REACH, FINE do
			local fx, fz = math.floor((x + dx) / FINE + 0.5), math.floor((z + dz) / FINE + 0.5)
			local k = key(fx, fz)
			if not S.fine[k] then
				S.fine[k] = true
				table.insert(S.fineList, { fx * FINE, fz * FINE, y })
			end
		end
	end
end

local function coarseStep(deadline: number)
	while S.pi <= #S.parts do
		local p = S.parts[S.pi]
		S.pi += 1
		if p.Parent then
			local mn, mx = bounds(p)
			onePart.FilterDescendantsInstances = { p }
			for x = math.floor(mn.X / COARSE) * COARSE + COARSE / 2, mx.X, COARSE do
				for z = math.floor(mn.Z / COARSE) * COARSE + COARSE / 2, mx.Z, COARSE do
					local hp = workspace:Raycast(V3(x, mx.Y + 1, z), V3(0, -(mx.Y - mn.Y + 2), 0), onePart)
					if hp and hp.Normal.Y > 0.7 then
						S.coarse += 1
						local dy = hp.Position.Y
						local ht = workspace:Raycast(V3(x, dy + Y_REACH, z), V3(0, -(Y_REACH + FLAG), 0), terrainOnly)
						if ht then
							S.flagged += 1
							addFine(x, z, dy)
						end
					end
				end
			end
		end
		if os.clock() > deadline then
			return
		end
	end
	S.phase = "fine"
end

-- one fine sample: -> nil (nothing to fix) or deckY, gap, part
local function classify(x: number, z: number, yGuess: number): (number?, number?, BasePart?)
	local top = workspace:Raycast(V3(x, yGuess + 6, z), V3(0, -(6 + Y_REACH), 0), S.solid)
	if not top then
		return nil
	end
	if top.Instance == T then
		-- terrain on top: is a surface under it? (a poke)
		local under = workspace:Raycast(top.Position + V3(0, 0.01, 0), V3(0, -6, 0), S.surfParams)
		if under and S.isSurface[under.Instance] and under.Normal.Y > 0.7 then
			return under.Position.Y, under.Position.Y - top.Position.Y, under.Instance :: BasePart
		end
		return nil
	end
	if not S.isSurface[top.Instance] or top.Normal.Y <= 0.7 then
		return nil -- a curb, a barrier, a building... over it: whatever is under is hidden
	end
	local dy = top.Position.Y
	local ht = workspace:Raycast(V3(x, dy + 0.05, z), V3(0, -(NEAR + 0.05), 0), terrainOnly)
	if ht then
		return dy, dy - ht.Position.Y, top.Instance :: BasePart
	end
	return nil
end

local function fineStep(deadline: number)
	if not S.surfParams then
		local p = RaycastParams.new()
		p.FilterType = Enum.RaycastFilterType.Include
		p.FilterDescendantsInstances = S.parts
		p.RespectCanCollide = true
		S.surfParams = p
	end
	while S.fi <= #S.fineList do
		local f = S.fineList[S.fi]
		S.fi += 1
		local dy, gap, part = classify(f[1], f[2], f[3])
		if dy and gap and gap < NEAR then
			table.insert(S.near, { f[1], f[2], dy, gap, part })
			if gap < 0 then
				S.pokes += 1
			else
				S.nearN += 1
			end
		end
		if S.fi % 400 == 0 and os.clock() > deadline then
			return
		end
	end
	S.phase = "solve"
end

-- columns: lowerable = its centre is under a hard surface (what changes stays hidden) and not keep-out
local function column(cx: number, cz: number, yRef: number): any
	local k = key(cx, cz)
	local c = S.cols[k]
	if c then
		c.yRef = math.max(c.yRef, yRef)
		return c
	end
	c = { cx = cx, cz = cz, yRef = yRef, drop = 0, lowerable = false }
	local ko = keepOut(cx, cz)
	if ko then
		c.why = "keep-out " .. ko
	else
		-- lowerable = a road or paved surface is the top over the centre (or terrain poking through it). Not under
		-- a barrier or kerb: the ground beside those is in view, and a barrier's foot would show.
		local from, dir = V3(cx * 4 + 2, yRef + 6, cz * 4 + 2), V3(0, -(6 + Y_REACH + 6), 0)
		local surf = workspace:Raycast(from, dir, S.surfParams)
		local top = workspace:Raycast(from, dir, S.solid)
		if surf and surf.Normal.Y > 0.7 and top and (top.Instance == surf.Instance
			or (top.Instance == T and top.Position.Y - surf.Position.Y < 1)
			or (S.isSurface[top.Instance] and math.abs(top.Position.Y - surf.Position.Y) < 0.1)) then
			c.lowerable = true
		else
			c.why = if top and top.Instance ~= T then "its centre is under " .. top.Instance.Name else "its centre is open ground"
		end
	end
	S.cols[k] = c
	table.insert(S.colList, c)
	return c
end

-- the drop each sample needs, shared over its lowerable columns by weight (`more`: on top of what was written)
local function solve(samples: { any }, more: boolean?)
	for _, s in samples do
		local x, z, dy, gap = s[1], s[2], s[3], s[4]
		local need = TARGET - gap
		if not FIX_DISTRICTS and not (s[5] :: Instance):IsDescendantOf((map() :: Instance).Roads) then
			need = 0 -- a district surface: reported only
		end
		if need > 0 then
			local i0, j0 = math.floor((x - 2) / 4), math.floor((z - 2) / 4)
			local u, v = (x - (i0 * 4 + 2)) / 4, (z - (j0 * 4 + 2)) / 4
			local st = {
				{ column(i0, j0, dy), (1 - u) * (1 - v) },
				{ column(i0 + 1, j0, dy), u * (1 - v) },
				{ column(i0, j0 + 1, dy), (1 - u) * v },
				{ column(i0 + 1, j0 + 1, dy), u * v },
			}
			local wf = 0
			for _, e in st do
				if e[1].lowerable then
					wf += e[2]
				end
			end
			if wf < MIN_WEIGHT then
				local why = "no lowerable column"
				for _, e in st do
					if e[1].why and e[2] > 0.25 then
						why = e[1].why
					end
				end
				table.insert(S.unfixable, string.format("(%.1f, %.2f, %.1f) gap %.2f: %s", x, dy, z, gap, why))
			else
				-- equal drops, except a column that would pass MAX_DROP stops there and the others take the rest
				local free = {}
				for _, e in st do
					if e[1].lowerable then
						table.insert(free, e)
					end
				end
				local left, d = need, 0
				for _ = 1, 4 do
					local w = 0
					for _, e in free do
						w += e[2]
					end
					if w < 1e-6 then
						break
					end
					d = left / w
					local held = false
					for i = #free, 1, -1 do
						local e = free[i]
						local room = MAX_DROP - (if more then (e[1].done or 0) else 0)
						if d > room then
							left -= room * e[2]
							e.d = room
							table.remove(free, i)
							held = true
							local total = MAX_DROP
							if total > e[1].drop then
								e[1].drop = total
							end
						end
					end
					if not held then
						break
					end
				end
				for _, e in free do
					local total = d + (if more then (e[1].done or 0) else 0)
					if total > e[1].drop then
						e[1].drop = total
					end
				end
			end
		end
	end
	for _, c in S.colList do
		if c.drop > MAX_DROP then
			c.drop = MAX_DROP
			S.clamped += 1
		end
	end
end

-- Read the region round each tile's columns, let fn change each column (-> changed?), save the region's cells
-- (CopyRegion, for undo) and write it back. Every column's cells as they were the first time this run touched them
-- go to S.orig (to put a column back exactly).
local function editTiles(list: { any }, fn: (any, any, any, number, number, number) -> boolean): (number, number)
	local tiles: { [string]: { any } } = {}
	for _, c in list do
		local k = key(c.cx // 8, c.cz // 8)
		tiles[k] = tiles[k] or {}
		table.insert(tiles[k], c)
	end
	local folder = ServerStorage:FindFirstChild(UNDO)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = UNDO
		folder:SetAttribute("Note", "Terrain cells before build/map/roadterrain.lua lowered them (mode \"undo\" pastes them back newest first)")
		folder.Parent = ServerStorage
	end
	local changed, nTiles = 0, 0
	for _, cs in tiles do
		local cx0, cx1, cz0, cz1 = math.huge, -math.huge, math.huge, -math.huge
		local yLo, yHi = math.huge, -math.huge
		for _, c in cs do
			cx0, cx1 = math.min(cx0, c.cx), math.max(cx1, c.cx)
			cz0, cz1 = math.min(cz0, c.cz), math.max(cz1, c.cz)
			yLo, yHi = math.min(yLo, c.yRef - 16), math.max(yHi, c.yRef + Y_REACH)
		end
		local cy0, cy1 = math.floor(yLo / 4), math.ceil(yHi / 4) - 1
		local reg = Region3.new(V3(cx0 * 4, cy0 * 4, cz0 * 4), V3((cx1 + 1) * 4, (cy1 + 1) * 4, (cz1 + 1) * 4))
		local mats, occs = T:ReadVoxels(reg, 4)
		local any = false
		for _, c in cs do
			local ix, iz = c.cx - cx0 + 1, c.cz - cz0 + 1
			local ck = key(c.cx, c.cz)
			local orig = S.orig[ck] or {}
			S.orig[ck] = orig
			for iy = 1, mats.Size.Y do
				local cy = cy0 + iy - 1
				if orig[cy] == nil then
					orig[cy] = { mats[ix][iy][iz], occs[ix][iy][iz] }
				end
			end
			if fn(c, mats, occs, ix, iz, cy0) then
				any = true
				changed += 1
			end
		end
		if any then
			local tr = T:CopyRegion(Region3int16.new(Vector3int16.new(cx0, cy0, cz0), Vector3int16.new(cx1, cy1, cz1)))
			S.regions += 1
			-- one order across runs: undo pastes the newest first, so the oldest copy of a cell wins
			local order = (folder:GetAttribute("NextOrder") or (#folder:GetChildren() + 1)) :: number
			folder:SetAttribute("NextOrder", order + 1)
			tr.Name = string.format("R%05d", order)
			tr:SetAttribute("Corner", V3(cx0, cy0, cz0))
			tr:SetAttribute("Order", order)
			tr.Parent = folder
			T:WriteVoxels(reg, 4, mats, occs)
			nTiles += 1
		end
	end
	return changed, nTiles
end

-- lower: a flat column's surface = top voxel bottom + 2 + 4 x occupancy, so lowering it by d takes d / 4 of
-- occupancy off the column from the top down (at an edge the real surface moves less or more: measured again after)
local function lowerColumn(c: any, mats: any, occs: any, ix: number, iz: number, _cy0: number): boolean
	local take = (c.drop - (c.done or 0)) / 4
	local colChanged = false
	-- from the top non-air voxel (at or under yRef + Y_REACH) down
	for iy = mats.Size.Y, 1, -1 do
		if take <= 0.001 then
			break
		end
		local m = mats[ix][iy][iz]
		local o = occs[ix][iy][iz]
		if m ~= AIR and m ~= WATER and o > 0.004 then
			local t = math.min(o, take)
			o -= t
			take -= t
			if o < 0.004 then
				mats[ix][iy][iz] = AIR
				occs[ix][iy][iz] = 0
			else
				occs[ix][iy][iz] = o
			end
			colChanged = true
		elseif m == WATER then
			break -- never under water
		end
	end
	-- the new top voxel and the one under it: no grass under a deck (blades would poke through it)
	local seen = 0
	for iy = mats.Size.Y, 1, -1 do
		local m = mats[ix][iy][iz]
		if m ~= AIR and m ~= WATER and occs[ix][iy][iz] > 0.004 then
			if colChanged and GRASSY[m] then
				mats[ix][iy][iz] = Enum.Material.Ground
			end
			seen += 1
			if seen >= 2 then
				break
			end
		end
	end
	c.done = c.drop
	return colChanged
end

-- put a column back exactly as this run found it, and never lower it again
local function restoreColumn(c: any, mats: any, occs: any, ix: number, iz: number, cy0: number): boolean
	local orig = S.orig[key(c.cx, c.cz)]
	if not orig then
		return false
	end
	for iy = 1, mats.Size.Y do
		local v = orig[cy0 + iy - 1]
		if v then
			mats[ix][iy][iz] = v[1]
			occs[ix][iy][iz] = v[2]
		end
	end
	c.done, c.drop, c.lowerable = 0, 0, false
	c.why = "lowering it showed beside the surface (put back)"
	return true
end

-- Guard: every open-ground point within GUARD_REACH of a column about to be lowered, measured before the write,
-- with the foot of any part standing right beside it (a kerb, a barrier, a sidewalk's edge) when that foot is in the
-- ground. After the write a point that dropped more than VIS_DIP, or that now shows a foot that was buried, is a
-- change you would see: the lowered columns round it are put back.
local function collectGuards(list: { any })
	local over = OverlapParams.new()
	over.FilterType = Enum.RaycastFilterType.Include
	local roots = {}
	for _, inst in S.solid.FilterDescendantsInstances do
		if inst ~= T then
			table.insert(roots, inst)
		end
	end
	over.FilterDescendantsInstances = roots
	for _, c in list do
		local x0, z0 = c.cx * 4 + 2, c.cz * 4 + 2
		for dx = -GUARD_REACH, GUARD_REACH do
			for dz = -GUARD_REACH, GUARD_REACH do
				local x, z = x0 + dx + 0.5, z0 + dz + 0.5
				local k = key(x * 2, z * 2)
				if not S.guardSeen[k] then
					S.guardSeen[k] = true
					local top = workspace:Raycast(V3(x, c.yRef + 10, z), V3(0, -30, 0), S.solid)
					if top and top.Instance == T then
						local y = top.Position.Y
						local foot = nil
						for _, p in workspace:GetPartBoundsInRadius(V3(x, y, z), 1, over) do
							if p.CanCollide and p.Transparency < 1 then
								local mn = bounds(p)
								if mn.Y < y - 0.02 and (foot == nil or mn.Y > foot) then
									foot = mn.Y
								end
							end
						end
						table.insert(S.guards, { x, z, y, c.yRef, foot })
					end
				end
			end
		end
	end
end

local function checkGuards(): { any }
	local bad = {}
	for _, g in S.guards do
		local top = workspace:Raycast(V3(g[1], g[4] + 10, g[2]), V3(0, -30, 0), S.solid)
		if top and top.Instance == T then
			local y = top.Position.Y
			if g[3] - y > VIS_DIP or (g[5] and y < g[5] - 0.02) then
				table.insert(bad, { g[1], g[2], g[3] - y, g[5] ~= nil and y < g[5] - 0.02 })
			end
		end
	end
	return bad
end

-- measure the fixed samples again (the real gap, 4 studs down): those still closer than NEAR (or poking) get another
-- round; s.after = the gap now
local function remeasure(): ({ any }, number)
	local again = {}
	local under = 0
	for _, s in S.near do
		local top = workspace:Raycast(V3(s[1], s[3] + 6, s[2]), V3(0, -(6 + Y_REACH), 0), S.solid)
		local gap = nil
		if top and top.Instance == T then
			local under2 = workspace:Raycast(top.Position + V3(0, 0.01, 0), V3(0, -6, 0), S.surfParams)
			if under2 and S.isSurface[under2.Instance] then
				gap = under2.Position.Y - top.Position.Y
			end
		elseif top and S.isSurface[top.Instance] then
			local ht = workspace:Raycast(V3(s[1], top.Position.Y + 0.05, s[2]), V3(0, -4, 0), terrainOnly)
			gap = if ht then top.Position.Y - ht.Position.Y else 4
		end
		s.after = gap
		if gap and gap < TARGET - 0.1 then
			under += 1
			if gap < NEAR then
				table.insert(again, { s[1], s[2], s[3], gap, s[5] })
			end
		end
	end
	return again, under
end

local function summary(): string
	local lines = {}
	local function say(fmt: string, ...)
		table.insert(lines, string.format(fmt, ...))
	end
	say("%s: %d surfaces (%d road, %d district), %d coarse samples, %d flagged, %d fine samples", S.mode, #S.parts, S.nRoads, #S.parts - S.nRoads, S.coarse, S.flagged, #S.fineList)
	say("visible terrain over a surface: %d samples; closer than %.1f under it: %d", S.pokes, NEAR, S.nearN)
	-- clusters of 40 x 40 by the surface's folder
	local cl = {}
	for _, s in S.near do
		local p: BasePart = s[5]
		local folder = (p.Parent and p.Parent:GetFullName() or "?"):gsub("^Workspace%.Map%.", "")
		local k = folder .. "@" .. math.floor(s[1] / 40) .. "," .. math.floor(s[2] / 40)
		local c = cl[k]
		if not c then
			c = { k = folder, n = 0, worst = math.huge }
			cl[k] = c
		end
		c.n += 1
		if s[4] < c.worst then
			c.worst, c.x, c.y, c.z = s[4], s[1], s[3], s[2]
		end
		if s.after then
			c.after = math.min(c.after or math.huge, s.after)
		end
	end
	local list = {}
	for _, c in cl do
		table.insert(list, c)
	end
	table.sort(list, function(a, b)
		return a.worst < b.worst
	end)
	local byFolder = {}
	for _, c in list do
		byFolder[c.k] = (byFolder[c.k] or 0) + c.n
	end
	local bf = {}
	for k, n in byFolder do
		table.insert(bf, k .. " " .. n)
	end
	table.sort(bf)
	say("by folder: %s", table.concat(bf, ", "))
	say("%d areas (40 x 40); worst first:", #list)
	for i = 1, math.min(14, #list) do
		local c = list[i]
		say("  %s (%.1f, %.2f, %.1f): %d samples, worst %+.2f%s", c.k, c.x, c.y, c.z, c.n, -c.worst, if c.after then string.format(", after %.2f under", c.after) else "")
	end
	local low, maxDrop, sum, keep, open = 0, 0, 0, 0, 0
	S.clamped = 0
	local applied = S.mode == "apply"
	for _, c in S.colList do
		local d = if applied then (c.done or 0) else c.drop
		if c.lowerable and d > 0.02 then
			low += 1
			maxDrop = math.max(maxDrop, d)
			sum += d
			if d >= MAX_DROP - 0.01 then
				S.clamped += 1
			end
		elseif c.why and c.why:sub(1, 4) == "keep" then
			keep += 1
		elseif c.why then
			open += 1
		end
	end
	say("voxel columns %s: %d (drop mean %.2f, max %.2f; %d held at MAX_DROP %.1f); not touched: %d open ground, %d keep-out", if S.mode == "apply" then "lowered" else "to lower", low, if low > 0 then sum / low else 0, maxDrop, S.clamped, MAX_DROP, open, keep)
	if applied then
		local left, poke = 0, 0
		for _, s in S.near do
			if s.after and s.after < NEAR then
				left += 1
				if s.after < 0 then
					poke += 1
				end
			end
		end
		say("put back (lowering them showed beside the surface): %d columns; samples still closer than %.1f: %d (%d of them terrain over the surface)", S.putBack, NEAR, left, poke)
	end
	if #S.unfixable > 0 then
		say("%d samples with no hidden column to lower (left): %s", #S.unfixable, table.concat(S.unfixable, "; ", 1, math.min(6, #S.unfixable)))
	end
	for _, h in S.history do
		say("%s", h)
	end
	say("%.1f s of work", S.work or 0)
	return table.concat(lines, "\n")
end

local M = {}

function M.reset()
	_G[STATE] = nil
	return "reset"
end

-- put back only the saved regions whose corner lies in the box (x0..x1, z0..z1 in studs), newest first, and drop
-- them from the undo folder
function M.undoArea(x0: number, x1: number, z0: number, z1: number): string
	local folder = ServerStorage:FindFirstChild(UNDO)
	if not folder then
		return "undoArea: nothing saved"
	end
	local list = {}
	for _, tr in folder:GetChildren() do
		local c = tr:GetAttribute("Corner")
		if tr:IsA("TerrainRegion") and typeof(c) == "Vector3" and c.X * 4 >= x0 and c.X * 4 <= x1 and c.Z * 4 >= z0 and c.Z * 4 <= z1 then
			table.insert(list, tr)
		end
	end
	table.sort(list, function(a, b)
		return (a:GetAttribute("Order") or 0) > (b:GetAttribute("Order") or 0)
	end)
	CHS:SetWaypoint("Before road terrain undo (area)")
	for _, tr in list do
		local c = tr:GetAttribute("Corner") :: Vector3
		T:PasteRegion(tr :: TerrainRegion, Vector3int16.new(c.X, c.Y, c.Z), true)
	end
	for _, tr in list do
		tr:Destroy()
	end
	CHS:SetWaypoint("Road terrain undone (area)")
	return string.format("undoArea: %d regions pasted back in x %d..%d z %d..%d", #list, x0, x1, z0, z1)
end

-- solve a finished dry run again (after changing a rule here), without scanning again
function M.resolve(): string
	S = _G[STATE]
	if not S or S.mode ~= "dry" or S.phase ~= "done" then
		return "no finished dry run to solve again"
	end
	S.cols, S.colList, S.unfixable = {}, {}, {}
	S.keep = {}
	buildKeep()
	S.solid = solidParams()
	solve(S.near)
	return "DONE (solved again)\n" .. summary()
end

local function undo(): string
	local folder = ServerStorage:FindFirstChild(UNDO)
	if not folder then
		return "undo: nothing saved (no ServerStorage." .. UNDO .. ")"
	end
	local list = folder:GetChildren()
	table.sort(list, function(a, b)
		return (a:GetAttribute("Order") or 0) > (b:GetAttribute("Order") or 0)
	end)
	CHS:SetWaypoint("Before road terrain undo")
	local n = 0
	for _, tr in list do
		local c = tr:GetAttribute("Corner")
		if tr:IsA("TerrainRegion") and typeof(c) == "Vector3" then
			T:PasteRegion(tr, Vector3int16.new(c.X, c.Y, c.Z), true)
			n += 1
		end
	end
	folder:Destroy()
	CHS:SetWaypoint("Road terrain undone")
	_G[STATE] = nil
	return string.format("undo: %d terrain regions pasted back, %s removed", n, UNDO)
end

-- mode: "dry" | "apply" | "check" | "undo"; budget: seconds of work this call (nil = everything, yielding)
function M.run(mode: string?, budget: number?): string
	mode = mode or "dry"
	if game.PlaceId ~= MAIN then
		return "REFUSED: this Studio is '" .. game.Name .. "' (PlaceId " .. game.PlaceId .. "), not the main place"
	end
	if RunService:IsRunning() then
		return "REFUSED: run it in edit mode, not in a play test"
	end
	if not map() or not (map() :: Instance):FindFirstChild("Roads") then
		return "REFUSED: no workspace.Map.Roads"
	end
	if mode == "undo" then
		return undo()
	end
	S = _G[STATE]
	if S and mode == "apply" and S.mode == "dry" and S.phase == "done" and os.time() - S.started < REUSE_DRY then
		S.mode = "apply"
		S.phase = "write"
		table.insert(S.history, "apply reuses the dry run's scan from " .. (os.time() - S.started) .. " s ago")
	elseif not S or S.mode ~= mode or S.phase == "done" then
		S = new(mode)
		_G[STATE] = S
	end
	local callStart = os.clock()
	local function slice(): number
		return os.clock() + (if budget then math.max(0.05, budget - (os.clock() - callStart)) else 0.25)
	end
	while S.phase ~= "done" do
		local w0 = os.clock()
		local deadline = slice()
		if S.phase == "collect" then
			collect()
		elseif S.phase == "coarse" then
			coarseStep(deadline)
		elseif S.phase == "fine" then
			fineStep(deadline)
		elseif S.phase == "solve" then
			if S.mode == "check" then
				S.phase = "done"
			else
				solve(S.near)
				S.phase = if S.mode == "apply" then "write" else "done"
			end
		elseif S.phase == "write" then
			S.round += 1
			if S.round == 1 then
				CHS:SetWaypoint("Before road terrain")
			end
			local list = {}
			for _, c in S.colList do
				if c.lowerable and c.drop - (c.done or 0) > 0.02 then
					table.insert(list, c)
				end
			end
			collectGuards(list)
			local n, tiles = editTiles(list, lowerColumn)
			S.written += n
			table.insert(S.history, string.format("round %d: %d columns lowered in %d regions (%d ground points watched)", S.round, n, tiles, #S.guards))
			if n == 0 and S.round > 1 then
				-- nothing left that can be lowered unseen: what's still close stays (reported)
				CHS:SetWaypoint("Road terrain clear of roads")
				S.phase = "done"
				continue
			end
			S.phase = "verify"
			S.writeAt = os.clock()
			-- terrain collision (what the raycasts see) is rebuilt after the write, frames later: measure then
			if budget then
				return string.format("WORKING (apply): round %d written (%d columns); call again to measure it", S.round, n)
			end
			task.wait(0.6)
		elseif S.phase == "verify" then
			if os.clock() - (S.writeAt or 0) < 0.5 then
				if budget then
					return "WORKING (apply): waiting for the terrain's collision to update; call again"
				end
				task.wait(0.5)
			end
			local bad = checkGuards()
			if #bad > 0 and S.restoreRounds < RESTORE_ROUNDS then
				-- put back the lowered columns round each point that shows it (wider each time the same ones do)
				S.restoreRounds += 1
				local reach = 4.5 + (S.restoreRounds - 1) * 2
				local list, picked = {}, {}
				local bared, worst = 0, 0
				for _, b in bad do
					if b[4] then
						bared += 1
					end
					worst = math.max(worst, b[3])
					for i = math.floor((b[1] - reach) / 4), math.floor((b[1] + reach) / 4) do
						for j = math.floor((b[2] - reach) / 4), math.floor((b[2] + reach) / 4) do
							local c = S.cols[key(i, j)]
							if c and (c.done or 0) > 0 and not picked[c] and V3(i * 4 + 2 - b[1], 0, j * 4 + 2 - b[2]).Magnitude <= reach then
								picked[c] = true
								table.insert(list, c)
							end
						end
					end
				end
				local n = editTiles(list, restoreColumn)
				S.putBack += n
				table.insert(S.history, string.format("watch: %d ground points showed it (%d bared a part's foot, deepest dip %.2f): %d columns put back", #bad, bared, worst, n))
				S.writeAt = os.clock()
				if budget then
					return string.format("WORKING (apply): %d columns put back; call again to measure", n)
				end
				task.wait(0.6)
			else
				if #bad > 0 then
					table.insert(S.history, string.format("watch: %d ground points still show it after %d rounds of putting back", #bad, RESTORE_ROUNDS))
				end
				local again, under = remeasure()
				table.insert(S.history, string.format("measured again: %d samples still closer than %.1f, %d under %.1f", #again, NEAR, under, TARGET - 0.1))
				if #again > 0 and S.round < ROUNDS then
					solve(again, true)
					S.phase = "write"
				else
					CHS:SetWaypoint("Road terrain clear of roads")
					S.phase = "done"
				end
			end
		end
		S.work = (S.work or 0) + (os.clock() - w0)
		if budget then
			if os.clock() - callStart >= budget and S.phase ~= "done" then
				return string.format("WORKING (%s): phase %s, surfaces %d/%d, fine %d/%d; call again", S.mode, S.phase, math.min(S.pi - 1, #S.parts), #S.parts, math.min(S.fi - 1, #S.fineList), #S.fineList)
			end
		else
			task.wait()
		end
	end
	return "DONE\n" .. summary()
end

return M
