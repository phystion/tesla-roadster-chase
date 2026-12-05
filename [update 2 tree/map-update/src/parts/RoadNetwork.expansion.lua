----------------------------------------------------------------------------------------
-- MAP UPDATE (local copy "map update.rbxl" only, 2026-11-14; user: "update the map, so it gets
-- expanded ... make the map way bigger so theres more to explore"). The world grows north, west
-- and east: WorldBounds x -3700..4700, z -4700..2950 (was x -2300..3600, z -1550..2950).
-- Everything above this block is main's RoadNetwork, unchanged (nodes 507, edges 1..538); every
-- new edge has index 539+ and new = true, every new chain new = true. Builders:
-- [update 2 tree/map-update/build/*.lua (they read this file from disk). RoadNetwork.Expansion
-- holds what they and later agents need (tunnels, sites, junction names).
--
--   NorthRoad     52-wide boulevard, ring north (RN_N) -> the south portal of the North Tunnel
--   NorthTunnel   under the Divide (the old north mountains + a new ridge), 620 long
--   NorthAve      north portal -> an S-curve -> avenue x 600 through Northgate (NG_B1..NG_B3) ->
--                 under the Outer Loop -> round to its north side (NJ_E)
--   Northgate     the street grid: avenues x 200 / 600 / 1000 / 1400 (NG_A.., NG_B.., NG_C.., NG_D..),
--                 streets z -2900 / -3300 / -3700 (rows 1 / 2 / 3); blocks are flat lots
--   SportsRoad    NG_B1 west along z -2900 past the soccer and skate sites to SR_E; SportsDip (open
--                 cut down to -37), SportsUnderpass (cut and cover under the Outer Loop, 250 long),
--                 WestLoopRamp (a half loop back up to the Outer Loop's west side, WJ)
--   SummitPass    Service road (SV_5) -> a ramp over the railway -> hairpins up the Divide's south
--                 face -> the saddle (136) -> hairpins down the north face -> SportsRoad (SR_B)
--   OuterLoop     66-wide expressway: Coast highway's NW corner (C003) -> the West Gap -> the west
--                 side (x -3200) -> the north side (z -4350, raised 28 over NorthAve at Northgate
--                 Junction) -> the east side (x 4300) -> EastTunnel (through the east mountain) ->
--                 LoopLink -> the Coast highway's NE corner
--   NJ_RampSW     Northgate Junction's second ramp (NorthAve NJ_S -> the loop's south side NJ_W)
--   DivideRoad, WestRoad, EastRoad   country roads across the open land, paved, 36 wide like the other new roads
--                 (user, 2026-11-14: "dont add those dirt roads make it just regular roads": they were dirt trails)
----------------------------------------------------------------------------------------
local X: any = {}
RoadNetwork.Expansion = X
X.FirstEdge = #Edges + 1
X.FirstChain = #Chains + 1
X.OldBounds = { min = V(-2300, -60, -1550), max = V(3600, 960, 2950) }
X.OldTerrain = { x0 = -2800, x1 = 4000, z0 = -2400, z1 = 3600 } -- build/map/terrain.lua's slab

-- an existing node by position (so no name of main's generated nodes is hard-coded)
local function nodeNear(x: number, z: number): string
	local best, bd = "", math.huge
	for name, p in Nodes do
		local d = (p.X - x) ^ 2 + (p.Z - z) ^ 2
		if d < bd then
			best, bd = name, d
		end
	end
	assert(bd < 9, "map update: no node at " .. x .. ", " .. z)
	return best
end

-- 0..1 along a ramp of length L: parabolic blends `b` long at both ends, a constant grade between
local function ease(d: number, L: number, b: number): number
	d = math.clamp(d, 0, L)
	local s = 1 / (L - b) -- the middle's slope
	if d < b then
		return 0.5 * s * d * d / b
	elseif d > L - b then
		local e = L - d
		return 1 - 0.5 * s * e * e / b
	end
	return 0.5 * s * b + s * (d - b)
end

-- A path of straights joined by arcs. verts = { { x, z, r? } }: r = the fillet radius at an
-- interior vertex. -> { len, prims = { { arc = false, d0, d1, ax, az, bx, bz } |
-- { arc = true, d0, d1, cx, cz, r, a0, sweep } } }
local function filletPath(verts: { any }): any
	local prims = {}
	local d = 0
	local px, pz = verts[1][1], verts[1][2]
	local function line(bx: number, bz: number)
		local len = math.sqrt((bx - px) ^ 2 + (bz - pz) ^ 2)
		if len > 1e-6 then
			table.insert(prims, { arc = false, d0 = d, d1 = d + len, ax = px, az = pz, bx = bx, bz = bz })
			d += len
		end
		px, pz = bx, bz
	end
	for i = 2, #verts do
		local vx, vz, r = verts[i][1], verts[i][2], verts[i][3]
		local done = false
		if i < #verts and r and r > 0 then
			local nx, nz = verts[i + 1][1], verts[i + 1][2]
			local ux, uz = vx - px, vz - pz
			local ul = math.sqrt(ux * ux + uz * uz)
			ux, uz = ux / ul, uz / ul
			local wx, wz = nx - vx, nz - vz
			local wl = math.sqrt(wx * wx + wz * wz)
			wx, wz = wx / wl, wz / wl
			local theta = math.acos(math.clamp(ux * wx + uz * wz, -1, 1))
			if theta > 1e-3 then
				local t = r * math.tan(theta / 2)
				assert(t <= ul + 1e-3 and t <= wl + 1e-3, "map update: fillet " .. r .. " too big at vertex " .. i)
				local s = if ux * wz - uz * wx > 0 then 1 else -1
				local t1x, t1z = vx - ux * t, vz - uz * t
				local cx, cz = t1x - uz * s * r, t1z + ux * s * r
				line(t1x, t1z)
				table.insert(prims, { arc = true, d0 = d, d1 = d + r * theta, cx = cx, cz = cz, r = r, a0 = math.atan2(t1z - cz, t1x - cx), sweep = s * theta })
				d += r * theta
				px, pz = vx + wx * t, vz + wz * t
				done = true
			end
		end
		if not done then
			line(vx, vz)
		end
	end
	return { len = d, prims = prims }
end

-- the point (x, z) at distance d along a path, and the primitive it is on
local function pathAt(path: any, d: number): (number, number, any)
	d = math.clamp(d, 0, path.len)
	for _, p in path.prims do
		if d <= p.d1 + 1e-9 then
			local u = (d - p.d0) / math.max(1e-9, p.d1 - p.d0)
			if p.arc then
				local a = p.a0 + p.sweep * u
				return p.cx + p.r * math.cos(a), p.cz + p.r * math.sin(a), p
			end
			return p.ax + (p.bx - p.ax) * u, p.az + (p.bz - p.az) * u, p
		end
	end
	local p = path.prims[#path.prims]
	return p.bx or (p.cx + p.r * math.cos(p.a0 + p.sweep)), p.bz or (p.cz + p.r * math.sin(p.a0 + p.sweep)), p
end

-- the distance along a path of the point nearest to (x, z)
local function pathNearest(path: any, x: number, z: number): number
	local best, bd = 0, math.huge
	local n = math.ceil(path.len / 4)
	for k = 0, n do
		local d = path.len * k / n
		local qx, qz = pathAt(path, d)
		local dd = (qx - x) ^ 2 + (qz - z) ^ 2
		if dd < bd then
			best, bd = d, dd
		end
	end
	local lo, hi = math.max(0, best - 4), math.min(path.len, best + 4)
	for _ = 1, 24 do
		local m1, m2 = lo + (hi - lo) / 3, hi - (hi - lo) / 3
		local x1, z1 = pathAt(path, m1)
		local x2, z2 = pathAt(path, m2)
		if (x1 - x) ^ 2 + (z1 - z) ^ 2 < (x2 - x) ^ 2 + (z2 - z) ^ 2 then
			hi = m2
		else
			lo = m1
		end
	end
	return (lo + hi) / 2
end

-- Nodes along a path. o: prefix, first / last (existing node names at the ends, not created),
-- pins = { { name, d | {x, z} } } (named nodes), step (straights, 160), arcStep (number or
-- function(r)), fine = { { d0, d1, step } }, y = function(d, x, z) -> ground level.
-- -> names (in order), dist (name -> distance along the path)
local function lay(path: any, o: any): ({ string }, { [string]: number })
	local stops: { any } = { { d = 0, name = o.first, keep = o.first ~= nil }, { d = path.len, name = o.last, keep = o.last ~= nil } }
	for _, p in path.prims do
		table.insert(stops, { d = p.d0 })
	end
	for _, f in o.fine or {} do
		table.insert(stops, { d = math.clamp(f[1], 0, path.len) })
		table.insert(stops, { d = math.clamp(f[2], 0, path.len) })
	end
	for _, pin in o.pins or {} do
		local where = pin[2]
		local d = if type(where) == "number" then where else pathNearest(path, where[1], where[2])
		table.insert(stops, { d = d, name = pin[1], keep = true })
	end
	table.sort(stops, function(a, b)
		return a.d < b.d
	end)
	-- merge stops closer than 6 studs (a named one wins; the path's own ends are never dropped)
	local merged: { any } = {}
	for _, s in stops do
		local last = merged[#merged]
		if last and s.d - last.d < 6 then
			if s.keep and last.keep then
				assert(s.name == last.name, "map update: two pins within 6 studs: " .. tostring(last.name) .. ", " .. tostring(s.name))
			elseif s.keep then
				merged[#merged] = s
			end
		else
			table.insert(merged, s)
		end
	end
	merged[1].d = 0
	merged[#merged].d = path.len
	local function stepAt(d: number): number
		for _, f in o.fine or {} do
			if d >= f[1] and d <= f[2] then
				return f[3]
			end
		end
		local _, _, p = pathAt(path, d)
		if p.arc then
			local a = o.arcStep
			if type(a) == "function" then
				return a(p.r)
			end
			-- kinks of about 7.5 degrees on wide curves (the Ring's corners have 8.2), 14 on tight ramps
			return a or (if p.r < 200 then math.clamp(p.r * 0.25, 14, 50) else math.clamp(p.r * 0.13, 14, 100))
		end
		return o.step or 160
	end
	local names, dist = {}, {}
	local count = 0
	local function put(d: number, name: string?, existing: boolean)
		local nm = name
		if not nm then
			count += 1
			nm = string.format("%s%03d", o.prefix, count)
		end
		local x, z = pathAt(path, d)
		local have = Nodes[nm]
		if have then
			-- a node another chain made (a junction): it must be this point
			assert(existing or (have.X - x) ^ 2 + (have.Z - z) ^ 2 < 1, "map update: node " .. nm .. " is not on this path")
		else
			assert(not existing, "map update: no node " .. nm)
			node(nm, x, if o.y then o.y(d, x, z) else 0, z)
		end
		table.insert(names, nm)
		dist[nm] = d
	end
	for i = 1, #merged - 1 do
		local a, b = merged[i], merged[i + 1]
		put(a.d, a.name, (i == 1 and o.first ~= nil))
		local n = math.max(1, math.ceil((b.d - a.d) / stepAt((a.d + b.d) / 2) - 1e-6))
		for k = 1, n - 1 do
			put(a.d + (b.d - a.d) * k / n, nil, false)
		end
	end
	local e = merged[#merged]
	put(e.d, e.name, o.last ~= nil)
	return names, dist
end

-- A new chain: like chain(), plus the style the expansion builders read (o.style) and per-edge
-- deck kinds from distance ranges: o.air / o.tunnel = { { d0, d1 } } with o.dist (name -> distance).
local function xchain(name: string, list: { string }, o: any)
	local function inRange(ranges: any, d: number): boolean
		for _, r in ranges or {} do
			if d >= r[1] and d <= r[2] then
				return true
			end
		end
		return false
	end
	for i = 1, #list - 1 do
		local e = addEdge(list[i], list[i + 1], {
			kind = o.kind, lanes = o.lanes, width = o.width, speed = o.speed, traffic = o.traffic, road = o.road or name,
			bank = 0, bank2 = 0,
		})
		e.new = true
		if o.dist then
			local dm = (o.dist[list[i]] + o.dist[list[i + 1]]) / 2
			if inRange(o.tunnel, dm) then
				e.deck = "tunnel"
			elseif inRange(o.air, dm) then
				e.deck = "air"
			end
		elseif o.deck then
			e.deck = o.deck
		end
	end
	table.insert(Chains, {
		name = name, nodes = list, kind = o.kind or "road", width = o.width or RoadNetwork.Width[o.kind or "road"],
		lanes = o.lanes, sidewalk = o.sidewalk, district = o.district, new = true, style = o.style or {},
	})
end

local function join(...: { string }): { string }
	local out = {}
	for _, list in { ... } do
		for _, n in list do
			if out[#out] ~= n then
				table.insert(out, n)
			end
		end
	end
	return out
end

----------------------------------------------------------------------------------------
-- A. North Road, the North Tunnel, North Avenue
----------------------------------------------------------------------------------------
local NT = { x = 360, z0 = -1640, z1 = -2260, width = 72, height = 28, road = 52 }
X.NorthTunnel = NT
do
	local BLVD = { kind = "road", lanes = 4, width = 52, speed = 75, style = { lamps = 80 } }
	local p = filletPath({ { 360, -1150 }, { 360, NT.z0 } })
	local names = lay(p, { prefix = "NR", first = "RN_N", pins = { { "NR_1", { 360, -1320 } }, { "NR_2", { 360, -1480 } }, { "NT_S", p.len } }, step = 170 })
	xchain("NorthRoad", names, BLVD)

	p = filletPath({ { 360, NT.z0 }, { 360, NT.z1 } })
	names = lay(p, { prefix = "NT", first = "NT_S", pins = { { "NT_N", p.len } }, step = 105 })
	xchain("NorthTunnel", names, { kind = "road", lanes = 4, width = 52, speed = 75, deck = "tunnel", style = { tunnel = "North" } })

	-- north of the portal: an S-curve to x 600, the avenue through Northgate, under the Outer Loop
	-- (z -4350) and round east to its north side
	p = filletPath({ { 360, NT.z1 }, { 360, -2440, 420 }, { 600, -2700, 420 }, { 600, -4510, 120 }, { 1140, -4510, 120 }, { 1140, -4350 } })
	local dist
	names, dist = lay(p, {
		prefix = "NA", first = "NT_N",
		pins = {
			{ "NG_B1", { 600, -2900 } }, { "NA_B12", { 600, -3100 } }, { "NG_B2", { 600, -3300 } }, { "NA_B23", { 600, -3500 } }, { "NG_B3", { 600, -3700 } },
			{ "NJ_S", { 600, -4130 } }, { "NA_U1", { 600, -4290 } }, { "NJ_E", p.len },
		},
		step = 170,
	})
	xchain("NorthAve", names, { kind = "road", lanes = 4, width = 52, speed = 65, sidewalk = 14, district = "Northgate",
		style = { lamps = 80, sidewalkFrom = "NG_B1", sidewalkTo = "NG_B3" } })
	local _ = dist
end

----------------------------------------------------------------------------------------
-- D. Northgate's street grid (streets only: the blocks are flat lots for the town)
----------------------------------------------------------------------------------------
X.Northgate = { cols = { A = 200, B = 600, C = 1000, D = 1400 }, rows = { -2900, -3300, -3700 }, sidewalk = 12, boulevard = "NorthAve" }
do
	local G = X.Northgate
	for c, x in G.cols do
		for r, z in G.rows do
			if c ~= "B" then
				node("NG_" .. c .. r, x, 0, z)
			end
		end
	end
	-- mid-block nodes keep every deck piece under 200 studs (paint canvases)
	local function mid(a: string, b: string): string
		local nm = "NGm_" .. string.sub(a, 4) .. string.sub(b, 4)
		local pa, pb = Nodes[a], Nodes[b]
		node(nm, (pa.X + pb.X) / 2, 0, (pa.Z + pb.Z) / 2)
		return nm
	end
	local function run(list: { string }): { string }
		local out = { list[1] }
		for i = 2, #list do
			table.insert(out, mid(list[i - 1], list[i]))
			table.insert(out, list[i])
		end
		return out
	end
	local ST = { kind = "road", speed = 50, sidewalk = G.sidewalk, district = "Northgate", style = { lamps = 80 } }
	xchain("NG_AveA", run({ "NG_A1", "NG_A2", "NG_A3" }), ST)
	xchain("NG_AveC", run({ "NG_C1", "NG_C2", "NG_C3" }), ST)
	xchain("NG_AveD", run({ "NG_D1", "NG_D2", "NG_D3" }), ST)
	xchain("NG_1st", run({ "NG_B1", "NG_C1", "NG_D1" }), ST)
	xchain("NG_2nd_a", run({ "NG_A2", "NG_B2" }), ST)
	xchain("NG_2nd_b", run({ "NG_B2", "NG_C2" }), ST)
	xchain("NG_2nd_c", run({ "NG_C2", "NG_D2" }), ST)
	xchain("NG_3rd_a", run({ "NG_A3", "NG_B3" }), ST)
	xchain("NG_3rd_b", run({ "NG_B3", "NG_C3", "NG_D3" }), ST)
end

----------------------------------------------------------------------------------------
-- E / F. Sports Road, the underpass under the Outer Loop and the loop ramp
----------------------------------------------------------------------------------------
-- Reserved, flattened sites (y 0) north of the Sports Road, west of the railway (x -560):
X.Sites = {
	Soccer = { x0 = -1250, x1 = -650, z0 = -3460, z1 = -2960, y = 0, entrance = V(-950, 0, -2960) },
	Skate = { x0 = -1900, x1 = -1350, z0 = -3460, z1 = -2960, y = 0, entrance = V(-1625, 0, -2960) },
}
-- (floor -42: the land over the roof needs two whole voxel layers, or it shows holes)
local UP = { z = -2900, x0 = -3090, x1 = -3340, floor = -42, width = 44, height = 28, road = 36 }
X.Underpass = UP
do
	local RD = { kind = "road", speed = 60, style = { lamps = 80 } }
	local p = filletPath({ { 600, -2900 }, { -2500, -2900 } })
	local names = lay(p, { prefix = "SR", first = "NG_B1", pins = { { "NG_A1", { 200, -2900 } }, { "SR_B", { -1300, -2900 } }, { "SR_W", { -1950, -2900 } }, { "SR_E", p.len } }, step = 170 })
	xchain("SportsRoad", names, RD)

	-- the open cut: 590 studs down to the underpass floor (7.5 %)
	p = filletPath({ { -2500, -2900 }, { UP.x0, -2900 } })
	names = lay(p, {
		prefix = "SD", first = "SR_E", pins = { { "UP_E", p.len } }, step = 80, fine = { { 0, 90, 22 }, { p.len - 90, p.len, 22 } },
		y = function(d)
			return UP.floor * ease(d, p.len, 90)
		end,
	})
	xchain("SportsDip", names, { kind = "road", speed = 55, style = { cut = true } })

	p = filletPath({ { UP.x0, -2900 }, { UP.x1, -2900 } })
	names = lay(p, { prefix = "SU", first = "UP_E", pins = { { "UP_W", p.len } }, step = 130, y = function()
		return UP.floor
	end })
	xchain("SportsUnderpass", names, { kind = "road", speed = 55, deck = "tunnel", style = { tunnel = "Underpass" } })

	-- west of the Outer Loop: a half loop (radius 110) in a sunken bowl, climbing back to the loop's west side
	p = filletPath({ { UP.x1, -2900 }, { -3490, -2900, 110 }, { -3490, -3120, 110 }, { -3200, -3120 } })
	local top = p.len - 45 -- level before the junction
	names = lay(p, {
		prefix = "WR", first = "UP_W", last = nil, pins = { { "WJ", p.len } }, step = 60, arcStep = 29, fine = { { 0, 60, 20 }, { top - 60, top, 20 } },
		y = function(d)
			return UP.floor * (1 - ease(d, top, 60))
		end,
	})
	X.WestLoopRamp = { names = names }
	-- (WJ is created here; the Outer Loop below takes it as one of its nodes)
	xchain("WestLoopRamp", names, { kind = "road", speed = 40, style = { cut = true, barrier = "drop", plainCurves = true } })
end

----------------------------------------------------------------------------------------
-- B. Summit Pass: over the railway on a ramp, hairpins up the Divide's south face to the saddle,
-- hairpins down its north face to the Sports Road. 36 wide; the builder puts a barrier on the
-- drop side. The ridge it climbs is new terrain (build/world.lua RidgeB).
----------------------------------------------------------------------------------------
X.Pass = { saddle = 136, bridge = 30, rows = { -1840, -1916, -1992, -2068, -2144, -2220, -2296 }, xEast = -740, xWest = -1040, hairpin = 38,
	crestZ = -2030, viewpoint = V(-990, 127, -1966) } -- viewpoint: a lay-by on the top south row's drop side
do
	local P = X.Pass
	local R = P.hairpin
	local xe, xw = P.xEast, P.xWest
	local sv5 = Nodes.SV_5
	local verts: { any } = {
		{ sv5.X, sv5.Z }, { -310, -1380, 60 }, { -752, -1840, 80 }, -- north off the Service road, NW over the railway, onto row 1
	}
	-- rows: west on row 1, east on row 2 ... each joined by a half circle of radius R
	local rows = P.rows
	for i = 1, #rows - 1 do
		local x = if i % 2 == 1 then xw - R else xe + R
		table.insert(verts, { x, rows[i], R })
		table.insert(verts, { x, rows[i + 1], R })
	end
	-- the last row (heading west) leaves the foot NW to the Sports Road
	table.insert(verts, { -880, rows[#rows], 100 })
	table.insert(verts, { -1300, -2640, 160 })
	table.insert(verts, { -1300, -2900 })
	local p = filletPath(verts)
	local dBridge = pathNearest(p, -560, -1640)
	local dSaddle = pathNearest(p, xw - R, P.crestZ)
	local dFoot = pathNearest(p, -1010, -2410)
	local function y(d: number): number
		if d <= dBridge then
			return P.bridge * ease(d - 20, dBridge - 20, 40)
		elseif d <= dSaddle then
			return P.bridge + (P.saddle - P.bridge) * ease(d - dBridge, dSaddle - dBridge, 50)
		elseif d <= dFoot then
			return P.saddle * (1 - ease(d - dSaddle, dFoot - dSaddle, 50))
		end
		return 0
	end
	local dLand = pathNearest(p, -700, -1786) -- the ramp reaches the face about here
	local names, dist = lay(p, {
		prefix = "SP", first = "SV_5", last = "SR_B", pins = { { "SP_BR", dBridge }, { "SP_TOP", dSaddle }, { "SP_FOOT", dFoot } },
		step = 100, arcStep = function(r)
			return if r < 60 then 20 else math.clamp(r * 0.2, 20, 40)
		end,
		fine = { { 0, 60, 20 }, { dBridge - 50, dBridge + 50, 25 }, { dSaddle - 50, dSaddle + 50, 20 }, { dFoot - 50, dFoot + 20, 25 } },
		y = y,
	})
	P.dBridge, P.dSaddle, P.dFoot, P.dLand, P.length = dBridge, dSaddle, dFoot, dLand, p.len
	xchain("SummitPass", names, { kind = "road", speed = 45, dist = dist, air = { { 95, dLand } }, style = { barrier = "drop", pass = true, plainCurves = true } })
end

----------------------------------------------------------------------------------------
-- C. The Outer Loop (expressway), the East Tunnel, Northgate Junction
----------------------------------------------------------------------------------------
local JW = nodeNear(-1700, -110) -- the Coast highway's NW corner (the arc's first node)
local JE = nodeNear(3212.13, -22.13) -- the middle of its NE corner arc
X.Junctions = { West = JW, East = JE, Northgate = { loopW = "NJ_W", loopE = "NJ_E", aveS = "NJ_S", bridge = V(600, 28, -4350) }, Westgate = { loop = "WJ", road = "SR_E" } }
local NJ = { x = 600, z = -4350, top = 28, half = 60, ramp = 480, blend = 80 }
X.NorthgateJunction = NJ
local ET: any = { width = 72, height = 28 }
X.EastTunnel = ET
do
	local je = Nodes[JE]
	local dirX, dirZ = 0.70710678, -0.70710678
	ET.s = V(je.X + dirX * 760, 0, je.Z + dirZ * 760) -- south-west portal (measured on the real mountain)
	ET.n = V(je.X + dirX * 1245, 0, je.Z + dirZ * 1245) -- north-east portal
	local p = filletPath({
		{ -1700, -110 }, { -1700, -1180, 450 }, { -3200, -1180, 500 }, { -3200, -4350, 800 }, { 4300, -4350, 800 }, { 4300, -1110, 450 },
		{ ET.n.X, ET.n.Z },
	})
	-- the north side's height: up 28 over NorthAve (x 600), level 60 either side, ramps 480 long
	local function y(_d: number, x: number, z: number): number
		if math.abs(z - NJ.z) > 1 then
			return 0
		end
		local a = math.abs(x - NJ.x)
		if a <= NJ.half then
			return NJ.top
		end
		return NJ.top * (1 - ease(a - NJ.half, NJ.ramp, NJ.blend))
	end
	local function dAt(x: number, z: number): number
		return pathNearest(p, x, z)
	end
	local dW0, dW1 = dAt(NJ.x - NJ.half - NJ.ramp, NJ.z), dAt(NJ.x - NJ.half, NJ.z)
	local dE0, dE1 = dAt(NJ.x + NJ.half, NJ.z), dAt(NJ.x + NJ.half + NJ.ramp, NJ.z)
	local names, dist = lay(p, {
		prefix = "OL", first = JW, last = nil,
		pins = {
			{ "LP_WT", { -1950, -1180 } }, { "LP_PA2", { -3200, -1900 } }, { "WJ", { -3200, -3120 } }, { "LP_PA1", { -1000, -4350 } },
			{ "NJ_W", dW0 }, { "NJ_TOP", dAt(NJ.x, NJ.z) }, { "NJ_E", dE1 }, { "LP_TOLL", { 4300, -2300 } }, { "LP_ET", { 4300, -3000 } }, { "ET_N", p.len },
		},
		step = 160, arcStep = function(r)
			return math.clamp(r * 0.13, 14, 100)
		end,
		fine = { { dW0, dW0 + NJ.blend, 20 }, { dW0 + NJ.blend, dW1 - NJ.blend, 80 }, { dW1 - NJ.blend, dW1, 20 }, { dW1, dE0, 60 },
			{ dE0, dE0 + NJ.blend, 20 }, { dE0 + NJ.blend, dE1 - NJ.blend, 80 }, { dE1 - NJ.blend, dE1, 20 } },
		y = y,
	})
	-- WJ and NJ_E were made by the chains above: lay() must not create them twice
	X.Loop = { length = p.len }
	xchain("OuterLoop", names, { kind = "highway", speed = 95, dist = dist, air = { { dW0 + 150, dE1 - 150 } },
		style = { lamps = 60, soundWall = { { dAt(-500, NJ.z), dW0 + 150, 1 }, { dE1 - 150, dAt(1700, NJ.z), 1 } } } })

	p = filletPath({ { ET.n.X, ET.n.Z }, { ET.s.X, ET.s.Z } })
	names = lay(p, { prefix = "ET", first = "ET_N", pins = { { "ET_S", p.len } }, step = 100 })
	xchain("EastTunnel", names, { kind = "highway", speed = 95, deck = "tunnel", style = { tunnel = "East" } })

	p = filletPath({ { ET.s.X, ET.s.Z }, { je.X, je.Z } })
	names = lay(p, { prefix = "LL", first = "ET_S", last = JE, step = 160 })
	xchain("LoopLink", names, { kind = "highway", speed = 95, style = { lamps = 60 } })

	-- Northgate Junction's south-west ramp: NorthAve (NJ_S) west, then north to the loop's south side
	p = filletPath({ { 600, -4130 }, { Nodes.NJ_W.X, -4130, 150 }, { Nodes.NJ_W.X, -4350 } })
	names = lay(p, { prefix = "NJR", first = "NJ_S", last = "NJ_W", step = 170 })
	xchain("NJ_RampSW", names, { kind = "road", speed = 50, style = { lamps = 80 } })
end

----------------------------------------------------------------------------------------
-- H. Country roads across the open land: paved, 36 wide, two lanes, the same deck and paint as the other new
-- roads (they were planned as dirt trails; the user: "dont add those dirt roads make it just regular roads").
----------------------------------------------------------------------------------------
do
	local CR = { kind = "road", speed = 60, style = { lamps = 80 } }
	-- Divide Road: North Road -> east along the Divide's south foot -> north through the gap between its 4th and 5th mountain -> Northgate's SE corner
	local p = filletPath({ { 360, -1480 }, { 1500, -1480, 220 }, { 1500, -2600, 200 }, { 1400, -2760, 150 }, { 1400, -2900 } })
	xchain("DivideRoad", lay(p, { prefix = "DV", first = "NR_2", last = "NG_D1", step = 170 }), CR)
	-- West Road: the loop's West Gap stretch -> north through the gap between the 1st and 2nd mountain -> Sports Road
	p = filletPath({ { -1950, -1180 }, { -1990, -1700, 300 }, { -1910, -2300, 300 }, { -1950, -2900 } })
	xchain("WestRoad", lay(p, { prefix = "WT", first = "LP_WT", last = "SR_W", step = 170 }), CR)
	-- East Road: Northgate's east side -> the loop's east side
	p = filletPath({ { 1400, -3300 }, { 2500, -3300, 300 }, { 3300, -3000, 300 }, { 4300, -3000 } })
	xchain("EastRoad", lay(p, { prefix = "EA", first = "NG_D2", last = "LP_ET", step = 170 }), CR)
end

X.LastEdge = #Edges
X.LastChain = #Chains
-- (RoadNetwork.WorldBounds, further down, holds the new playable world: x -3700..4700, z -4700..2950.)
