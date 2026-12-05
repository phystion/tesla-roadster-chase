-- maps-server/tools/mapscan.lua: the map THIS Studio has open, as the game needs it: (1) the ground a car can reach from the
-- spawns, for the minimap / world map, and (2) a ROAD NETWORK over that ground, for the street cars and the police. Found by
-- rays (edit mode). Run mapsetup.lua first (it needs Workspace.Map's WorldMin / WorldMax and the PlayerSpawn parts).
--   local run = loadstring(HttpService:GetAsync(BASE .. "tools/mapscan.lua", true))()
--   run({ mode = "scan", cell = 32 })   -> "started"; progress and the result in _G.MAPS_SCAN (done, cols, cells, rects, out)
--        opts: all = true (draw natural ground too), roads = false (no road network), map = false (leave MapsMap as it is:
--        the roads want a finer grid than the minimap, so each map is scanned twice), spacing = studs between road nodes
--        (default 150), minWidth / maxWidth / fill (see THE ROADS), speed = traffic's speed on these roads (default 60), kind = "road" (default: street cars, a slot
--        per light cycle: sparse) | "highway" (the game's express traffic: dense, never stops), dry = true (write
--        nothing), max = columns, deadEnds = true (street cars drive the dead ends too and turn round at the end: for a
--        map of long roads that end, where everything "only leads to a dead end")
--   run({ mode = "remove" })            takes ReplicatedStorage.MapsMap and MapsRoads out again
-- THE GROUND: a grid of `cell` studs. A column = one ray straight down at a cell's middle, carried on through what it hits:
-- every solid, level surface (normal Y >= 0.8) is a floor of that cell, and it is OPEN unless something solid stands within
-- Cover studs over it. From the floor under each spawn the scan walks to the 8 neighbours whose floor is at about the same
-- height (Slope x the distance + Step): streets, ramps, decks, tunnels; never a roof (too high a step) or anything not reached
-- from a spawn. A cell is DRAWN if a floor reached in it is open (a road under a deck is hidden by the deck, a street under a
-- building is not drawn, a tunnel is walked through but not drawn). And only MADE ground is drawn: a floor of grass, sand,
-- rock, mud, snow ... (NATURAL, parts and terrain alike) is walked over but left as the map's plain land: on a county map that
-- is all grass the roads would drown in it (Dayton County: 252,595 cells of one blob). opts.all = true draws natural too.
-- OUT 1: ReplicatedStorage.MapsMap (ModuleScript, attribute MapsSetup): return { cell, ox, oz, rects = "ix0,iz0,ix1,iz1;..." },
-- the drawn cells merged into rectangles (cell indices; x = ox + ix * cell). The testing server's UI/MapData reads it.
-- THE ROADS (user: "also add cars on roads", then of a first version: "the cars arent driving on the ground always and within
-- the roads + following traffic. they are clipping through walls"). Over every MADE floor reached (open or covered: a tunnel
-- and a road under a deck count), walking only between neighbours at about the same height, so a deck and the road under it
-- never join:
--   (two neighbouring floors only count as joined if nothing solid stands between them at a car body's height: a barrier, a
--   wall or a railing too thin for the grid to see parts them)
--   0. clearance: studs from each floor to the nearest edge of the made surface (on a road's middle line: half its width);
--   1. seeds: in the order the walk reached them, a floor further than `spacing` along the surface from every seed so far
--      becomes one; 2. every floor goes to the seed nearest along the surface: a chunk of road per seed;
--   3. a chunk's middle = its floor furthest from every edge. A chunk is ROAD if the surface there is minWidth .. maxWidth
--      wide (default 22 .. 170): narrower is no road, wider is an open area (a plaza, a car park, a field) with no road in it;
--   4. two road chunks touching along 2+ cells are linked. The link's line is the cheapest way from one middle to the other
--      over the two chunks' own floors where being far from the edges is cheap (the road's middle), cell by cell, so it is ON
--      the surface all the way (bends, ramps, hills); then the grid's stair steps are smoothed out and points the line
--      doesn't need (within 3 studs across, 0.3 up or down) are dropped. An edge's width = the narrowest surface along it x
--      `fill` (default 0.5: the lanes keep to the middle of the surface, off its pavements), at most 66; under 16 = no cars;
--   5. dead ends (and what only leads to one) carry no street cars unless deadEnds = true.
-- OUT 2: ReplicatedStorage.MapsRoads (ModuleScript, attribute MapsSetup): return { speed, kind, gap }, with child modules N1, N2 ..
-- (the node text "x,y,z;..." in pieces) and E1, E2 .. (the edge text "a,b,width,k;...")
-- (node numbers from 1; k = r road, x dead end). The testing server's Shared/RoadNetwork loads it; with it in the place
-- Shared/MapsServer turns "roads" and "traffic" on.
-- Two undo waypoints. Refused in Tesla Roadster Chase and outside the testing experience / the four local map files.
local CollectionService = game:GetService("CollectionService")
local CHS = game:GetService("ChangeHistoryService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TRC_PLACE = 122379697375766
local MAPS_GAME = 10776701755
local LOCAL_NAMES = { "night city", "shuto", "big usa", "ashford", "dayton" }
local COVER = 40 -- something solid this close over a floor hides it
local SLOPE, STEP = 0.6, 2.5 -- a neighbour's floor may differ by SLOPE x the distance + STEP
local LAYERS = 6 -- surfaces followed down one column
local MAX_SOURCE = 190000 -- characters a ModuleScript may hold
local M = Enum.Material
local NATURAL = {
	[M.Grass] = true, [M.LeafyGrass] = true, [M.Ground] = true, [M.Mud] = true, [M.Sand] = true, [M.Sandstone] = true,
	[M.Rock] = true, [M.Snow] = true, [M.Ice] = true, [M.Glacier] = true, [M.Salt] = true, [M.Limestone] = true,
	[M.CrackedLava] = true, [M.Water] = true,
}

local function allowed(): (boolean, string)
	if game.PlaceId == TRC_PLACE then
		return false, "this is Tesla Roadster Chase: never here"
	end
	if game.GameId == MAPS_GAME then
		return true, "[MAPS] Testing Server experience"
	end
	if game.PlaceId == 0 then
		local n = string.lower(game.Name)
		for _, w in LOCAL_NAMES do
			if string.find(n, w, 1, true) then
				return true, "local map file"
			end
		end
	end
	return false, "not a testing-server place"
end

-- a small binary heap of { cost, id }
local function heapPush(h: { any }, c: number, id: number)
	local i = #h + 1
	h[i] = { c, id }
	while i > 1 do
		local p = i // 2
		if h[p][1] <= h[i][1] then
			break
		end
		h[p], h[i] = h[i], h[p]
		i = p
	end
end
local function heapPop(h: { any }): (number, number)
	local top = h[1]
	local n = #h
	h[1] = h[n]
	h[n] = nil
	n -= 1
	local i = 1
	while true do
		local l, r, s = i * 2, i * 2 + 1, i
		if l <= n and h[l][1] < h[s][1] then
			s = l
		end
		if r <= n and h[r][1] < h[s][1] then
			s = r
		end
		if s == i then
			break
		end
		h[s], h[i] = h[i], h[s]
		i = s
	end
	return top[1], top[2]
end

local function write(name: string, source: string)
	local old = ReplicatedStorage:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local m = Instance.new("ModuleScript")
	m.Name = name
	m:SetAttribute("MapsSetup", true)
	m.Source = source
	m.Parent = ReplicatedStorage
end

return function(opts: any)
	opts = opts or {}
	local ok, why = allowed()
	if not ok then
		return "REFUSED: " .. why
	end
	if opts.mode == "remove" then
		CHS:SetWaypoint("Before MapsMap / MapsRoads removed")
		local n = 0
		for _, name in { "MapsMap", "MapsRoads" } do
			local m = ReplicatedStorage:FindFirstChild(name)
			if m then
				m:Destroy()
				n += 1
			end
		end
		CHS:SetWaypoint("MapsMap / MapsRoads removed")
		return "removed " .. n
	end
	local map = workspace:FindFirstChild("Map")
	local mn, mx = map and map:GetAttribute("WorldMin"), map and map:GetAttribute("WorldMax")
	if typeof(mn) ~= "Vector3" or typeof(mx) ~= "Vector3" then
		return "run mapsetup.lua first (no Workspace.Map WorldMin / WorldMax)"
	end
	local S = math.clamp(tonumber(opts.cell) or 32, 8, 256)
	local maxCols = tonumber(opts.max) or 900000
	local state: any = { done = false, cols = 0, cells = 0, rects = 0, out = {}, cell = S }
	_G.MAPS_SCAN = state
	task.spawn(function()
		local okRun, err = xpcall(function()
			local t0 = os.clock()
			local rp = RaycastParams.new()
			rp.FilterType = Enum.RaycastFilterType.Exclude
			rp.RespectCanCollide = true
			local spawnsFolder = map:FindFirstChild("MapsSpawns")
			rp.FilterDescendantsInstances = { spawnsFolder or map }
			local ox, oz = math.floor(mn.X / S) * S, math.floor(mn.Z / S) * S
			local yTop, yBot = mx.Y, mn.Y
			local K = 65536
			-- a column's floors, top down: { y, open, made }
			local cols: { [number]: { { any } } } = {}
			local function column(ix: number, iz: number): { { any } }
				local key = ix * K + iz
				local c = cols[key]
				if c then
					return c
				end
				c = {}
				cols[key] = c
				state.cols += 1
				local x, z = ox + (ix + 0.5) * S, oz + (iz + 0.5) * S
				local oy = yTop
				local above: number? = nil -- the last thing hit over here
				for _ = 1, LAYERS do
					local r = workspace:Raycast(Vector3.new(x, oy, z), Vector3.new(0, yBot - oy, 0), rp)
					if not r then
						break
					end
					local y = r.Position.Y
					if r.Normal.Y >= 0.8 then
						table.insert(c, { y, above == nil or above - y > COVER, not NATURAL[r.Material] })
					end
					if r.Instance:IsA("Terrain") then
						break -- (a ray can't be carried on from inside terrain)
					end
					above = y
					oy = y - 1
					if oy <= yBot then
						break
					end
				end
				return c
			end
			-- walk from the spawns; every floor reached gets a number (in the order reached)
			local idOf: { [number]: { [number]: number } } = {} -- column key -> floor index -> node number
			local nIx, nIz, nY, nMade = {}, {}, {}, {}
			local drawn: { [number]: boolean } = {}
			local queue, head = {}, 1
			local count = 0
			local function push(ix: number, iz: number, fi: number, c: { { any } })
				local key = ix * K + iz
				local s = idOf[key]
				if not s then
					s = {}
					idOf[key] = s
				end
				if s[fi] then
					return
				end
				count += 1
				s[fi] = count
				local f = c[fi]
				nIx[count], nIz[count], nY[count], nMade[count] = ix, iz, f[1], f[3] == true
				if f[2] and (f[3] or opts.all == true) and not drawn[key] then
					drawn[key] = true
					state.cells += 1
				end
				table.insert(queue, ix)
				table.insert(queue, iz)
				table.insert(queue, fi)
			end
			local starts = 0
			for _, sp in CollectionService:GetTagged("PlayerSpawn") do
				if sp:IsA("BasePart") and sp:IsDescendantOf(workspace) then
					local ix, iz = math.floor((sp.Position.X - ox) / S), math.floor((sp.Position.Z - oz) / S)
					-- the floor nearest the spawn's height, in its cell or one beside it
					local best, bd, bix, biz = nil, 12, ix, iz
					for dx = -1, 1 do
						for dz = -1, 1 do
							local c = column(ix + dx, iz + dz)
							for fi, f in c do
								local d = math.abs(f[1] - sp.Position.Y)
								if d < bd then
									best, bd, bix, biz = fi, d, ix + dx, iz + dz
								end
							end
						end
					end
					if best then
						push(bix, biz, best, column(bix, biz))
						starts += 1
					end
				end
			end
			table.insert(state.out, ("%d spawn floors found; cell %d"):format(starts, S))
			local D1, D2 = SLOPE * S + STEP, SLOPE * S * 1.4142 + STEP
			local n = 0
			while head <= #queue do
				local ix, iz, fi = queue[head], queue[head + 1], queue[head + 2]
				head += 3
				local y = cols[ix * K + iz][fi][1]
				for dx = -1, 1 do
					for dz = -1, 1 do
						if dx ~= 0 or dz ~= 0 then
							local c = column(ix + dx, iz + dz)
							local lim = if dx ~= 0 and dz ~= 0 then D2 else D1
							for fj, f in c do
								if math.abs(f[1] - y) <= lim then
									push(ix + dx, iz + dz, fj, c)
								end
							end
						end
					end
				end
				n += 1
				if n % 1500 == 0 then
					task.wait()
				end
				if state.cols > maxCols then
					table.insert(state.out, "STOPPED at " .. maxCols .. " columns (opts.max): the map is not whole")
					break
				end
			end
			queue = {}
			-- ---------------------------------------------------------------- the drawn ground -> rectangles
			local rows: { [number]: { number } } = {}
			local izMin, izMax, ixMin, ixMax = math.huge, -math.huge, math.huge, -math.huge
			for key in drawn do
				local ix, iz = math.floor(key / K), key % K
				rows[iz] = rows[iz] or {}
				table.insert(rows[iz], ix)
				izMin, izMax, ixMin, ixMax = math.min(izMin, iz), math.max(izMax, iz), math.min(ixMin, ix), math.max(ixMax, ix)
			end
			local rects = {}
			local open: { [string]: { number } } = {} -- "ix0,ix1" -> the rect still growing
			if state.cells > 0 then
				for iz = izMin, izMax do
					local list = rows[iz]
					local now: { [string]: { number } } = {}
					if list then
						table.sort(list)
						local a = list[1]
						local b = a
						for i = 2, #list + 1 do
							local v = list[i]
							if v ~= nil and v == b + 1 then
								b = v
							else
								local k = a .. "," .. b
								local r = open[k]
								if r then
									r[4] = iz
								else
									r = { a, iz, b, iz }
									table.insert(rects, r)
								end
								now[k] = r
								if v ~= nil then
									a, b = v, v
								end
							end
						end
					end
					open = now
				end
			end
			state.rects = #rects
			local parts = table.create(#rects)
			for i, r in rects do
				parts[i] = r[1] .. "," .. r[2] .. "," .. r[3] .. "," .. r[4]
			end
			local body = table.concat(parts, ";")
			table.insert(state.out, ("%d columns rayed, %d floors reached, %d cells drawn, %d rectangles, %d characters, %.1f s; cells x %d..%d z %d..%d"):format(
				state.cols, count, state.cells, #rects, #body, os.clock() - t0, ixMin, ixMax, izMin, izMax))
			if state.cells == 0 then
				table.insert(state.out, "NOTHING drawn: no floor under a spawn?")
				return
			end
			if #body > MAX_SOURCE and opts.map ~= false then
				table.insert(state.out, "TOO BIG for one ModuleScript: run again with a larger cell")
				return
			end
			-- ---------------------------------------------------------------- the roads
			local roadsSource: string? = nil
			local roadsNodes, roadsEdges = "", ""
			if opts.roads ~= false then
				local t1 = os.clock()
				local SP = tonumber(opts.spacing) or 150
				local MINW = tonumber(opts.minWidth) or 22 -- a surface narrower than this is no road
				local MAXW = tonumber(opts.maxWidth) or 170 -- one wider than this is an open area (a plaza, a car park, a field)
				local FILL = tonumber(opts.fill) or 0.5 -- the share of a surface's width the lanes are spread over
				local FILLW = tonumber(opts.fillWalls) or 0.6 -- ... where the width is measured between two walls
				-- neighbours of a floor among the MADE floors reached: { id, cost, id, cost ... } (kept: asked for many times)
				local nbCache: { [number]: { number } } = {}
				-- Nothing solid stands between two neighbouring floors at a car body's height (BODY studs over the lower one): a
				-- ray each way between the cells' middles. A barrier, a wall or a railing too thin for the grid to see (Shuto's
				-- median barrier: both carriageways read as one road with the barrier down its middle) parts them.
				local BODY = 1.6
				local wallCache: { [number]: boolean } = {}
				local function openBetween(a: number, b: number): boolean
					local key = if a < b then a * 1048576 + b else b * 1048576 + a
					local v = wallCache[key]
					if v == nil then
						local y0 = math.min(nY[a], nY[b]) + BODY
						local pa = Vector3.new(ox + (nIx[a] + 0.5) * S, y0, oz + (nIz[a] + 0.5) * S)
						local pb = Vector3.new(ox + (nIx[b] + 0.5) * S, y0, oz + (nIz[b] + 0.5) * S)
						v = workspace:Raycast(pa, pb - pa, rp) == nil and workspace:Raycast(pb, pa - pb, rp) == nil
						wallCache[key] = v
					end
					return v
				end
				local function neighbours(id: number): { number }
					local out = nbCache[id]
					if out then
						return out
					end
					out = {}
					nbCache[id] = out
					local ix, iz, y = nIx[id], nIz[id], nY[id]
					for dx = -1, 1 do
						for dz = -1, 1 do
							if dx ~= 0 or dz ~= 0 then
								local s = idOf[(ix + dx) * K + (iz + dz)]
								if s then
									local diag = dx ~= 0 and dz ~= 0
									local lim = if diag then D2 else D1
									for _, j in s do
										if nMade[j] and math.abs(nY[j] - y) <= lim and openBetween(id, j) then
											table.insert(out, j)
											table.insert(out, if diag then S * 1.4142 else S)
										end
									end
								end
							end
						end
					end
					return out
				end
				local function wx(id: number): number
					return ox + (nIx[id] + 0.5) * S
				end
				local function wz(id: number): number
					return oz + (nIz[id] + 0.5) * S
				end
				-- 0. CLEARANCE: studs from each made floor to the nearest edge of the made surface (half the road's width on its
				-- middle line)
				local clear = table.create(count, math.huge)
				local h = {}
				for id = 1, count do
					if nMade[id] and #neighbours(id) < 16 then
						clear[id] = S / 2
						heapPush(h, S / 2, id)
					end
				end
				local steps = 0
				while #h > 0 do
					local c, a = heapPop(h)
					if c <= clear[a] then
						local nb = neighbours(a)
						for k = 1, #nb, 2 do
							local b, nc = nb[k], c + nb[k + 1]
							if nc < clear[b] then
								clear[b] = nc
								heapPush(h, nc, b)
							end
						end
					end
					steps += 1
					if steps % 6000 == 0 then
						task.wait()
					end
				end
				-- 1. seeds, in the order the walk reached the floors
				local near = table.create(count, math.huge) -- along-the-surface distance to the nearest seed so far (up to SP)
				local seeds = {}
				for id = 1, count do
					if nMade[id] and near[id] > SP then
						table.insert(seeds, id)
						near[id] = 0
						heapPush(h, 0, id)
						while #h > 0 do
							local c, a = heapPop(h)
							if c <= near[a] then
								local nb = neighbours(a)
								for k = 1, #nb, 2 do
									local b, nc = nb[k], c + nb[k + 1]
									if nc <= SP and nc < near[b] then
										near[b] = nc
										heapPush(h, nc, b)
									end
								end
							end
						end
						if #seeds % 200 == 0 then
							task.wait()
						end
					end
				end
				-- 2. every made floor to its nearest seed: a chunk of road per seed
				local owner = table.create(count, 0)
				local dist = table.create(count, math.huge)
				for si, id in seeds do
					dist[id] = 0
					owner[id] = si
					heapPush(h, 0, id)
				end
				while #h > 0 do
					local c, a = heapPop(h)
					if c <= dist[a] then
						local nb = neighbours(a)
						for k = 1, #nb, 2 do
							local b, nc = nb[k], c + nb[k + 1]
							if nc < dist[b] then
								dist[b] = nc
								owner[b] = owner[a]
								heapPush(h, nc, b)
							end
						end
					end
					steps += 1
					if steps % 6000 == 0 then
						task.wait()
					end
				end
				-- 3. a chunk's middle = its floor furthest from every edge (the road's middle line there); where chunks touch
				local mid = table.create(#seeds, 0)
				local midC = table.create(#seeds, -1)
				local touch: { [number]: number } = {} -- pair key -> cells in touch
				for id = 1, count do
					local o = owner[id]
					if o > 0 then
						local c = math.min(clear[id], 1e6)
						if c > midC[o] then
							midC[o], mid[o] = c, id
						end
						local nb = neighbours(id)
						for k = 1, #nb, 2 do
							local p = owner[nb[k]]
							if p > o then
								touch[o * 100000 + p] = (touch[o * 100000 + p] or 0) + 1
							end
						end
					end
				end
				local function isRoad(o: number): boolean
					local w = midC[o] * 2 + S * 0.5
					return w >= MINW and w <= MAXW
				end
				-- 4. a link = two road chunks that touch along 2+ cells: its line runs from one middle to the other over the
				-- two chunks' own floors, keeping to where the edges are far (the road's middle), then smoothed and thinned
				local nodes: { Vector3 } = {}
				local chunkNode = table.create(#seeds, 0)
				local function nodeOf(o: number): number
					if chunkNode[o] == 0 then
						local id = mid[o]
						table.insert(nodes, Vector3.new(wx(id), nY[id], wz(id)))
						chunkNode[o] = #nodes
					end
					return chunkNode[o]
				end
				local edges: { { any } } = {} -- { a, b, width, traffic }
				local linkEdges: { { number } } = {} -- link -> its edges' indices
				local linkEnds: { { number } } = {} -- link -> { chunk a, chunk b }
				local degree = table.create(#seeds, 0)
				local links: { [number]: { number } } = {} -- chunk -> its links
				local keys = {}
				for key, n2 in touch do
					if n2 >= 2 and isRoad(key // 100000) and isRoad(key % 100000) then
						table.insert(keys, key)
					end
				end
				table.sort(keys)
				local KC = S * 1.5
				local narrow, lost = 0, 0
				for li, key in keys do
					local a, b = key // 100000, key % 100000
					-- the cheapest way from a's middle to b's over floors of a and b, where far from the edges is cheap
					local from, to = mid[a], mid[b]
					local cost: { [number]: number } = { [from] = 0 }
					local back: { [number]: number } = {}
					local ph = {}
					heapPush(ph, 0, from)
					local found = false
					while #ph > 0 do
						local c, u = heapPop(ph)
						if u == to then
							found = true
							break
						end
						if c <= cost[u] then
							local nb = neighbours(u)
							for k = 1, #nb, 2 do
								local v = nb[k]
								local ov = owner[v]
								if ov == a or ov == b then
									local nc = c + nb[k + 1] * (1 + (KC / math.min(clear[v], 1e6)) ^ 2)
									if nc < (cost[v] or math.huge) then
										cost[v] = nc
										back[v] = u
										heapPush(ph, nc, v)
									end
								end
							end
						end
					end
					if not found then
						lost += 1
						continue
					end
					local path = { to }
					while path[#path] ~= from do
						table.insert(path, back[path[#path]])
					end
					-- (from a to b)
					local px, py, pz, pc = {}, {}, {}, {}
					for i = #path, 1, -1 do
						local id = path[i]
						table.insert(px, wx(id))
						table.insert(py, nY[id])
						table.insert(pz, wz(id))
						table.insert(pc, math.min(clear[id], 1e6))
					end
					local n1 = #px
					-- smooth the grid's stair steps out of it (the ends stay)
					for pass = 1, 3 do
						local sx2, sy2, sz2 = table.clone(px), table.clone(py), table.clone(pz)
						for i = 2, n1 - 1 do
							sx2[i] = (px[i - 1] + 2 * px[i] + px[i + 1]) / 4
							if pass == 1 then
								sy2[i] = (py[i - 1] + 2 * py[i] + py[i + 1]) / 4 -- (heights once only: more flattens crests and dips)
							end
							sz2[i] = (pz[i - 1] + 2 * pz[i] + pz[i + 1]) / 4
						end
						px, py, pz = sx2, sy2, sz2
					end
					-- centre it between the walls it can see: at each point a ray to each side at a car body's height (up to SIDE
					-- studs). Walls both sides: the point moves to their middle (at most a cell) and the road's width there is
					-- measured, not estimated; then its height is taken from the ground again
					local SIDE = 70
					local pw = table.create(n1, 0) -- measured width (0 = not measured)
					for i = 2, n1 - 1 do
						local dirv = Vector3.new(px[i + 1] - px[i - 1], 0, pz[i + 1] - pz[i - 1])
						if dirv.Magnitude > 0.1 then
							dirv = dirv.Unit
							local right = Vector3.new(-dirv.Z, 0, dirv.X)
							local o3 = Vector3.new(px[i], py[i] + BODY, pz[i])
							local r1 = workspace:Raycast(o3, right * SIDE, rp)
							local r2 = workspace:Raycast(o3, -right * SIDE, rp)
							if r1 and r2 then
								local shift = math.clamp((r1.Distance - r2.Distance) / 2, -S, S)
								local nx, nz = px[i] + right.X * shift, pz[i] + right.Z * shift
								local g = workspace:Raycast(Vector3.new(nx, py[i] + 4, nz), Vector3.new(0, -10, 0), rp)
								if g and g.Normal.Y >= 0.8 then
									px[i], py[i], pz[i] = nx, g.Position.Y, nz
									pw[i] = r1.Distance + r2.Distance
								end
							end
						end
					end
					-- (one light pass over the sideways moves: neighbours measured a little differently don't make a kink)
					do
						local sx2, sz2 = table.clone(px), table.clone(pz)
						for i = 2, n1 - 1 do
							sx2[i] = (px[i - 1] + 2 * px[i] + px[i + 1]) / 4
							sz2[i] = (pz[i - 1] + 2 * pz[i] + pz[i + 1]) / 4
						end
						px, pz = sx2, sz2
					end
					-- thin it: a point goes if the line without it is within 3 studs across and 0.3 up or down
					local keep = table.create(n1, false)
					keep[1], keep[n1] = true, true
					local stack = { { 1, n1 } }
					while #stack > 0 do
						local seg = table.remove(stack) :: { number }
						local i0, i1 = seg[1], seg[2]
						local A = Vector3.new(px[i0], py[i0] * 10, pz[i0])
						local B = Vector3.new(px[i1], py[i1] * 10, pz[i1])
						local AB = B - A
						local len = AB.Magnitude
						local worst, wi = 3, -1
						for i = i0 + 1, i1 - 1 do
							local P = Vector3.new(px[i], py[i] * 10, pz[i])
							local d = if len > 1e-6 then (P - A):Cross(AB).Magnitude / len else (P - A).Magnitude
							if d > worst then
								worst, wi = d, i
							end
						end
						if wi > 0 then
							keep[wi] = true
							table.insert(stack, { i0, wi })
							table.insert(stack, { wi, i1 })
						end
					end
					local list = {}
					for i = 1, n1 do
						if keep[i] then
							table.insert(list, i)
						end
					end
					local these = {}
					local prev = nodeOf(a)
					for k = 2, #list do
						local i0, i1 = list[k - 1], list[k]
						local cmin = math.huge
						local wmin, measured = math.huge, 0
						for i = i0, i1 do
							cmin = math.min(cmin, pc[i])
							if pw[i] > 0 then
								wmin = math.min(wmin, pw[i])
								measured += 1
							end
						end
						local here
						if k == #list then
							here = nodeOf(b)
						else
							table.insert(nodes, Vector3.new(px[i1], py[i1], pz[i1]))
							here = #nodes
						end
						-- (a floor's clearance is from its cell's middle, which sits up to half a cell off the surface's own middle line)
						local w = math.floor(math.clamp((cmin * 2 + S * 0.5) * FILL, 0, 66) + 0.5)
						if measured > 0 then
							-- (between walls: the lanes take FILLW of the measured width; a car is 7 wide, so each side keeps 15 % + clear)
							w = math.floor(math.clamp(math.min(wmin * FILLW, (cmin * 2 + S) * 1.0), 0, 66) + 0.5)
						end
						local ok2 = w >= 16 -- (two lanes of 8: a car is 7 wide)
						if not ok2 then
							narrow += 1
						end
						table.insert(edges, { prev, here, math.max(w, 16), ok2 })
						table.insert(these, #edges)
						prev = here
					end
					linkEdges[li] = these
					linkEnds[li] = { a, b }
					degree[a] += 1
					degree[b] += 1
					links[a] = links[a] or {}
					links[b] = links[b] or {}
					table.insert(links[a], li)
					table.insert(links[b], li)
					if li % 150 == 0 then
						task.wait()
					end
				end
				-- 5. dead ends: a chunk with one way out carries no street cars, nor does what only leads to it (unless deadEnds)
				local live = table.clone(degree)
				local deadLink: { [number]: boolean } = {}
				local stack2 = {}
				for o = 1, #seeds do
					if live[o] == 1 and opts.deadEnds ~= true then
						table.insert(stack2, o)
					end
				end
				local dead = 0
				while #stack2 > 0 do
					local o = table.remove(stack2) :: number
					if live[o] == 1 then
						for _, li in links[o] or {} do
							if not deadLink[li] and linkEnds[li] then
								deadLink[li] = true
								dead += 1
								for _, ei in linkEdges[li] do
									edges[ei][4] = false
								end
								local other = if linkEnds[li][1] == o then linkEnds[li][2] else linkEnds[li][1]
								live[o] -= 1
								live[other] -= 1
								if live[other] == 1 then
									table.insert(stack2, other)
								end
								break
							end
						end
					end
				end
				-- (deadEnds: the street cars turn round one link short of a road's end, so the turn has road beyond it; turning at
				-- the very end swung them off it)
				if opts.deadEnds == true then
					for o = 1, #seeds do
						if degree[o] == 1 then
							for _, li in links[o] or {} do
								if linkEdges[li] and not deadLink[li] then
									deadLink[li] = true
									dead += 1
									for _, ei in linkEdges[li] do
										edges[ei][4] = false
									end
								end
							end
						end
					end
				end
				local roadChunks = 0
				for o = 1, #seeds do
					if isRoad(o) then
						roadChunks += 1
					end
				end
				local np, ep = table.create(#nodes), table.create(#edges)
				for i, p in nodes do
					np[i] = string.format("%.1f,%.2f,%.1f", p.X, p.Y, p.Z)
				end
				local liveEdges, lengthLive, laneStuds = 0, 0, 0
				for i, e in edges do
					ep[i] = e[1] .. "," .. e[2] .. "," .. e[3] .. "," .. (if e[4] then "r" else "x")
					if e[4] then
						liveEdges += 1
						local len = (nodes[e[1]] - nodes[e[2]]).Magnitude
						lengthLive += len
						-- (lanes of street cars: two each way on a highway 40+ wide, else one each way)
						laneStuds += len * (if opts.kind == "highway" and e[3] >= 40 then 4 else 2)
					end
				end
				local nodeText, edgeText = table.concat(np, ";"), table.concat(ep, ";")
				table.insert(state.out, ("roads: spacing %d, width %d..%d: %d chunks (%d road), %d links (%d dead-end, %d with no way found), %d nodes, %d edges (%d for street cars = %.0f studs; %d too narrow), %d + %d characters, %.1f s"):format(
					SP, MINW, MAXW, #seeds, roadChunks, #keys, dead, lost, #nodes, #edges, liveEdges, lengthLive, narrow, #nodeText, #edgeText, os.clock() - t1))
				state.roads = { nodes = #nodes, edges = #edges, live = liveEdges }
				if #edges > 0 then
					roadsNodes, roadsEdges = nodeText, edgeText
					roadsSource = ("-- made by maps-server/tools/mapscan.lua: this map's road network (nodes x,y,z on the road surface; edges a,b,width,kind: r road, x no street cars)\nreturn { speed = %d, kind = %q, gap = %.2f }\n"):format(
						tonumber(opts.speed) or 60, if opts.kind == "highway" then "highway" else "road",
						-- gap = seconds between the express cars of a route, so about `cars` (default 750) cover every lane of the map
						math.max(1.4, laneStuds / ((tonumber(opts.cars) or 750) * (tonumber(opts.speed) or 60))))
				end
			end
			if opts.dry then
				return
			end
			CHS:SetWaypoint("Before MapsMap / MapsRoads (the map's drivable ground and road network)")
			if opts.map ~= false then
				write("MapsMap", ("-- made by maps-server/tools/mapscan.lua: this map's drivable ground (cells of %d studs, rectangles of cell indices)\nreturn { cell = %d, ox = %d, oz = %d, rects = %q }\n"):format(S, S, ox, oz, body))
			end
			if roadsSource then
				write("MapsRoads", roadsSource)
				-- (the node and edge text in child modules N1.., E1.., each under a ModuleScript's size: a big map's network is
				-- several hundred thousand characters)
				local holder = ReplicatedStorage:FindFirstChild("MapsRoads") :: Instance
				for _, pair in { { "N", roadsNodes }, { "E", roadsEdges } } do
					local text: string = pair[2]
					local i = 0
					for at = 1, #text, MAX_SOURCE - 2000 do
						i += 1
						local m = Instance.new("ModuleScript")
						m.Name = pair[1] .. i
						m.Source = ("return %q\n"):format(string.sub(text, at, at + MAX_SOURCE - 2001))
						m.Parent = holder
					end
				end
			elseif opts.roads == false then
				local old = ReplicatedStorage:FindFirstChild("MapsRoads")
				if old then
					old:Destroy()
				end
			end
			CHS:SetWaypoint("MapsMap / MapsRoads (the map's drivable ground and road network)")
			table.insert(state.out, "written:" .. (if opts.map ~= false then " ReplicatedStorage.MapsMap" else "") .. (if roadsSource then " ReplicatedStorage.MapsRoads" else ""))
		end, function(e)
			return tostring(e) .. "\n" .. debug.traceback()
		end)
		if not okRun then
			table.insert(state.out, "ERROR " .. tostring(err))
		end
		state.done = true
	end)
	return "started"
end
