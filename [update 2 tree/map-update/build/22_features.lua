-- map-update/build/22_features.lua: the things on and beside the new roads (few parts each).
--   * the East Toll plaza on the Outer Loop (LP_TOLL): side aprons, three islands with booths on the lane lines
--     (four 19-stud gates: drivable at speed), a canopy over them with its name on both faces
--   * two parking areas beside the loop (LP_PA1 north side, LP_PA2 west side): a paved lot with bays, a small
--     rest house, lot lamps, a P sign; the loop's barrier is open at both ends (20_roads leaves the gaps)
--   * sign gantries over the loop about every 800 studs (two posts, a beam, a panel per direction with the next
--     two places) and roadside signboards at the new junctions (breakable: Kind GuideSign)
--   * the Summit Pass viewpoint: a lay-by platform on the drop side of the top south row
--   * the Sports Road's sidewalk and the two sites' entrance aprons (the sites themselves stay empty)
-- Owns Map.Roads.Expansion.Features. Run after 20_roads.lua.
local G = ...
G.check("22_features")
local L = G.lib()
local RN = G.roads()
local W = G.load("build/world.lua", G)
local K = G.load("build/kit.lua", G, L)
local XP = RN.Expansion
local N = RN.Nodes
local V3 = Vector3.new
local UP = Vector3.yAxis
local MAT = Enum.Material
local TOP, THICK = K.TOP, K.THICK
local C = L.C

G.waypoint("Before map update features")
local F = K.own(K.rootRoads(), "Features")
local report = {}
local function say(fmt: string, ...)
	table.insert(report, string.format(fmt, ...))
end
local function chainNamed(name: string): any
	for i = XP.FirstChain, XP.LastChain do
		if RN.Chains[i].name == name then
			return RN.Chains[i]
		end
	end
	error("no chain " .. name)
end
-- a chain as a polyline: point, tangent (flat) and right at distance d; the distance of a node
local function line(name: string): any
	local ch = chainNamed(name)
	local pts, acc = {}, { 0 }
	for i, nm in ch.nodes do
		pts[i] = N[nm]
		if i > 1 then
			acc[i] = acc[i - 1] + (pts[i] - pts[i - 1]).Magnitude
		end
	end
	local P = { ch = ch, pts = pts, acc = acc, len = acc[#acc] }
	function P.at(d: number): (Vector3, Vector3, Vector3, any)
		d = math.clamp(d, 0, P.len)
		local i = 1
		while i < #pts - 1 and acc[i + 1] < d do
			i += 1
		end
		local u = (d - acc[i]) / (acc[i + 1] - acc[i])
		local p = pts[i]:Lerp(pts[i + 1], u)
		local t = L.flat(pts[i + 1] - pts[i]).Unit
		return p, t, t:Cross(UP), RN.edgeBetween(ch.nodes[i], ch.nodes[i + 1])
	end
	function P.dOf(node: string): number
		return acc[table.find(ch.nodes, node) :: number]
	end
	return P
end
local function slab(parent: Instance, centreTop: Vector3, along: Vector3, lengthAlong: number, width: number, props: { [string]: any }, thick: number?): BasePart
	local t = thick or THICK
	local a, b = centreTop - along * (lengthAlong / 2), centreTop + along * (lengthAlong / 2)
	return L.beam(a, b, width, t, UP, K.with(props, { Parent = parent }), 0)
end
local function box(parent: Instance, name: string, centre: Vector3, facing: Vector3, size: Vector3, props: { [string]: any }): BasePart
	return L.part(K.with(props, { Name = name, Size = size, CFrame = CFrame.lookAt(centre, centre + facing), Parent = parent }))
end
-- a roadside signboard: two posts and a panel `rows`, read by traffic heading `heading`, its middle at `base`
local signs = 0
local function signboard(parent: Instance, base: Vector3, heading: Vector3, width: number, rows: { { any } }, color: Color3?): Model
	local m = Instance.new("Model")
	m.Name = "GuideSign"
	local h = V3(heading.X, 0, heading.Z).Unit
	local r = h:Cross(UP)
	local panelH = #rows * 4.2 + 1.4
	local bottom = 7.5
	local postH = bottom + panelH - 0.4
	local half = width / 2 - 2.2
	for _, s in { -1, 1 } do
		local pc = base + r * (s * half) + V3(0, postH / 2 - 0.5, 0)
		L.part({ Name = "Pole", Size = V3(0.55, postH + 1, 0.55), CFrame = CFrame.lookAt(pc, pc - h), Material = MAT.Metal, Color = K.SIGN_BACK, CastShadow = false, Parent = m })
	end
	K.signPanel(m, base + V3(0, bottom + panelH / 2, 0) - h * 0.45, -h, width, panelH, rows, color)
	m.Parent = parent
	K.breakable(m, "GuideSign", base, -h, half + 0.4, postH, postH)
	signs += 1
	return m
end

----------------------------------------------------------------------------------------
-- 1. Parking areas
----------------------------------------------------------------------------------------
local function parkingArea(key: string)
	local f = W.feature[key]
	local folder = L.folder(F, key, true)
	local c0 = f.pos + V3(0, TOP, 0)
	local HW = 33
	-- the lot in three slabs (paint canvases stay small), butting against the loop's deck
	local n = 3
	local piece = f.length / n
	for k = 0, n - 1 do
		local mid = c0 + f.out * (HW + f.depth / 2) + f.along * (-f.length / 2 + piece * (k + 0.5))
		slab(folder, mid, f.along, piece, f.depth, K.with(K.ROAD, { Name = "Lot" }))
	end
	-- bays along the far side: a stroke every 12 studs, 22 long, and the lane's edge line
	local far = HW + f.depth
	local bays = 0
	for s = -f.length / 2 + f.open + 6, f.length / 2 - f.open - 6, 12 do
		local a = c0 + f.out * (far - 3) + f.along * s
		L.paintLine(a, a - f.out * 22, 0.4, C.LineWhite, { up = UP })
		bays += 1
	end
	L.paintLine(c0 + f.out * (far - 25) + f.along * (-f.length / 2 + f.open), c0 + f.out * (far - 25) + f.along * (f.length / 2 - f.open), 0.4, C.LineWhite, { up = UP })
	-- the rest house: a low concrete body with a glass front under a flat roof, facing the lot
	local hc = c0 + f.out * (far - 12) + f.along * 0
	box(folder, "RestHouse", hc + V3(0, 6, 0), -f.out, V3(40, 12, 14), K.WALL)
	L.deco({ Name = "Glass", Size = V3(30, 6, 0.3), CFrame = CFrame.lookAt(hc + V3(0, 5.5, 0) - f.out * 7.1, hc + V3(0, 5.5, 0) - f.out * 9), Material = MAT.Glass, Color = C.Glass, Reflectance = 0.2, Parent = folder })
	box(folder, "RestRoof", hc + V3(0, 12.6, 0) - f.out * 3, -f.out, V3(46, 1.2, 24), K.SHEET)
	K.signPanel(folder, hc + V3(0, 15.6, 0) - f.out * 14.5, -f.out, 30, 4.4, { { string.upper(f.name) } }, K.SIGN_BLUE)
	-- lamps on the far edge, and the P sign for both directions at the mouths
	for _, s in { -150, -50, 50, 150 } do
		local p = c0 + f.out * (far - 1.5) + f.along * s
		K.lamp(folder, V3(p.X, p.Y - 0.2, p.Z), -f.out, { height = 22, arm = 7, brightness = 3.6, name = "LotLamp", sink = 1.8 })
	end
	for _, s in { -1, 1 } do
		local base = f.pos + f.out * (HW + 9) + f.along * (s * (f.length / 2 + 14))
		signboard(folder, V3(base.X, base.Y - 0.2, base.Z), -f.along * s, 13, { { "P", if s * f.out:Dot(f.along:Cross(UP)) > 0 then 45 else -45 }, { string.upper(f.name) } }, K.SIGN_BLUE)
	end
	local parts, lights, guis = K.count(folder)
	say("%s (%s): lot %d x %d, %d bays; %d parts, %d lights, %d guis", key, f.name, f.length, f.depth, bays, parts, lights, guis)
end
parkingArea("PA1")
parkingArea("PA2")
task.wait()

----------------------------------------------------------------------------------------
-- 2. The toll plaza
----------------------------------------------------------------------------------------
do
	local f = W.feature.Toll
	local folder = L.folder(F, "Toll", true)
	local c0 = f.pos + V3(0, TOP, 0)
	local HW = 33
	for _, s in { -1, 1 } do
		-- the side apron and its barrier
		slab(folder, c0 + f.out * (s * (HW + f.side / 2)), f.along, f.length, f.side, K.with(K.ROAD, { Name = "Apron" }))
		local a, b = c0 + f.out * (s * (HW + f.side + 1)) - f.along * (f.length / 2), c0 + f.out * (s * (HW + f.side + 1)) + f.along * (f.length / 2)
		L.beam(a + UP * 3.2, b + UP * 3.2, 2, 4.2, UP, K.with(K.BARRIER, { Name = "Barrier", Parent = folder }), 0)
		-- the barrier's ends turn in to the loop's own barrier line
		for _, e in { -1, 1 } do
			local p0 = c0 + f.out * (s * (HW + 1)) + f.along * (e * (f.length / 2 + 1))
			local p1 = c0 + f.out * (s * (HW + f.side + 2)) + f.along * (e * (f.length / 2 + 1))
			L.beam(p0 + UP * 3.2, p1 + UP * 3.2, 2, 4.2, UP, K.with(K.BARRIER, { Name = "Barrier", Parent = folder }), 0)
		end
		-- the canopy's pylon on the apron
		box(folder, "Pylon", c0 + f.out * (s * (HW + 14)) + V3(0, 11, 0), f.along, V3(3, 22, 5), K.WALL)
	end
	-- islands on the lane lines (0 and +-22) with a booth each
	for _, off in { -22, 0, 22 } do
		local ic = c0 + f.out * off
		box(folder, "Island", ic + V3(0, 0.45, 0), f.along, V3(3, 0.9, 34), K.WALL)
		box(folder, "Booth", ic + V3(0, 5.4, 0), f.along, V3(2.6, 9, 9), { Material = MAT.Metal, MaterialVariant = L.MV.MetalSheet, Color = Color3.fromRGB(70, 96, 110) })
		L.deco({ Name = "Glass", Size = V3(2.8, 3, 7), CFrame = CFrame.lookAt(ic + V3(0, 6.6, 0), ic + V3(0, 6.6, 0) + f.along), Material = MAT.Glass, Color = C.Glass, Reflectance = 0.2, Parent = folder })
		-- a yellow nose plate on each end of the island (matte: no Neon, no gui)
		for _, e in { -1, 1 } do
			L.neon({ Name = "IslandNose", Size = V3(3, 1.4, 0.4), CFrame = CFrame.lookAt(ic + V3(0, 1.6, 0) + f.along * (e * 17.2), ic + V3(0, 1.6, 0) + f.along * (e * 20)), Color = C.LineYellow, Parent = folder })
		end
	end
	-- the canopy and its name
	local span = (HW + 16) * 2
	box(folder, "Canopy", c0 + V3(0, 23, 0), f.along, V3(span, 2, 30), K.SHEET)
	for _, e in { -1, 1 } do
		K.signPanel(folder, c0 + V3(0, 23, 0) + f.along * (e * 15.2), f.along * e, 60, 4.6, { { string.upper(f.name) } }, K.SIGN_GREEN)
	end
	for _, off in { -33, -11, 11, 33 } do
		local lens = L.lens({ Name = "Glow", Size = V3(8, 0.3, 4), CFrame = CFrame.new(c0 + f.out * off + V3(0, 21.8, 0)), Color = C.Lamp, Parent = folder })
		local sl = Instance.new("SurfaceLight")
		sl.Face = Enum.NormalId.Bottom
		sl.Angle = 150
		sl.Range = 40
		sl.Brightness = 2
		sl.Color = C.Lamp
		sl.Shadows = false
		sl.Parent = lens
		K.nightLight(sl)
		K.nightLens(lens)
	end
	local parts, lights, guis = K.count(folder)
	say("Toll (%s): 4 gates of 19 clear, aprons %d x %d; %d parts, %d lights, %d guis", f.name, f.side, f.length, parts, lights, guis)
end
task.wait()

----------------------------------------------------------------------------------------
-- 3. Gantries over the loop, signboards
----------------------------------------------------------------------------------------
do
	local folder = L.folder(F, "Gantries", true)
	local P = line("OuterLoop")
	-- the places along the loop, in order of distance
	local places = {
		{ 0, "COAST HWY WEST" }, { P.dOf("LP_WT"), "WEST ROAD" }, { P.dOf("LP_PA2"), "WEST GAP PA" }, { P.dOf("WJ"), "SPORTS PARK" },
		{ P.dOf("LP_PA1"), "NORTHGATE PA" }, { P.dOf("NJ_TOP"), "NORTHGATE" }, { P.dOf("LP_ET"), "EAST ROAD" }, { P.dOf("LP_TOLL"), "EAST TOLL" },
		{ P.len + 200, "EAST TUNNEL" }, { P.len + 1400, "COAST HWY EAST" },
	}
	-- stretches a gantry keeps out of: junctions, the lots, the toll, the raised deck
	local keepOut = {}
	for _, nm in { "LP_WT", "WJ", "NJ_W", "NJ_E", "LP_ET" } do
		table.insert(keepOut, { P.dOf(nm) - 110, P.dOf(nm) + 110 })
	end
	for _, nm in { "LP_PA1", "LP_PA2", "LP_TOLL" } do
		table.insert(keepOut, { P.dOf(nm) - 290, P.dOf(nm) + 290 })
	end
	local count = 0
	local d = 435
	while d < P.len - 120 do
		local p, t, r, e = P.at(d)
		local blocked = e.deck ~= nil
		for _, k in keepOut do
			if d > k[1] and d < k[2] then
				blocked = true
			end
		end
		if not blocked then
			local base = p + V3(0, TOP, 0)
			local m = L.folder(folder, string.format("Gantry_%05d", d), true)
			for _, s in { -1, 1 } do
				box(m, "Post", base + r * (s * 39.5) + V3(0, 12.8, 0), t, V3(1.3, 27.6, 1.3), { Material = MAT.Metal, Color = K.SIGN_BACK, CastShadow = false })
			end
			box(m, "Beam", base + V3(0, 25.6, 0), t, V3(80.3, 1.6, 1.3), { Material = MAT.Metal, Color = K.SIGN_BACK })
			-- forward traffic (distance growing) drives on the right half and reads the face looking back along the road
			local ahead, behind = {}, {}
			for _, pl in places do
				if pl[1] > d + 150 and #ahead < 2 then
					table.insert(ahead, { pl[2] })
				end
			end
			for i = #places, 1, -1 do
				if places[i][1] < d - 150 and #behind < 2 then
					table.insert(behind, { places[i][2] })
				end
			end
			if #ahead > 0 then
				K.signPanel(m, base + r * 16.5 + V3(0, 30.2, 0) - t * 0.8, -t, 30, #ahead * 4.2 + 1.4, ahead)
			end
			if #behind > 0 then
				K.signPanel(m, base - r * 16.5 + V3(0, 30.2, 0) + t * 0.8, t, 30, #behind * 4.2 + 1.4, behind)
			end
			count += 1
		end
		d += 800
	end
	local parts, _, guis = K.count(folder)
	say("gantries: %d (every 800 from 435, none at junctions / lots / the toll / the raised deck); %d parts, %d guis", count, parts, guis)
end
do
	local folder = L.folder(F, "Signs", true)
	-- { chain, node or distance, +1 (read heading the way distance grows) | -1, width, rows }
	local list = {
		{ "NorthRoad", "NR_1", 1, 22, { { "NORTH TUNNEL", 0 }, { "NORTHGATE", 0 } } },
		{ "NorthAve", "NG_B1", 1, 22, { { "NORTHGATE", 0 }, { "SPORTS PARK", -45 } }, -110 },
		{ "NorthAve", "NJ_S", 1, 22, { { "OUTER LOOP EAST", 0 }, { "OUTER LOOP WEST", -45 } }, -110 },
		{ "NorthAve", "NG_B3", -1, 22, { { "NORTH TUNNEL", 0 }, { "DOWNTOWN", 0 } }, 120 },
		{ "SportsRoad", "SR_B", 1, 22, { { "SOCCER FIELD", 45 }, { "SUMMIT PASS", -45 } }, -330 },
		{ "SportsRoad", "SR_W", 1, 20, { { "SKATE PARK", 45 }, { "OUTER LOOP", 0 } }, -620 },
		{ "SportsRoad", "SR_E", 1, 20, { { "UNDERPASS", 0 }, { "OUTER LOOP", 0 } }, -90 },
		{ "SportsRoad", "SR_W", -1, 22, { { "SKATE PARK", -45 }, { "NORTHGATE", 0 } }, 120 },
		{ "SummitPass", "SV_5", 1, 20, { { "SUMMIT PASS", 0 }, { "SPORTS PARK", 0 } }, 50 },
		{ "SummitPass", "SP_FOOT", -1, 20, { { "SUMMIT PASS", 0 }, { "DOWNTOWN", 0 } }, 60 },
		{ "DivideRoad", "NR_2", 1, 20, { { "NORTHGATE", 0 }, { "DIVIDE ROAD" } }, 70 },
		{ "WestRoad", "LP_WT", 1, 20, { { "SPORTS PARK", 0 }, { "WEST ROAD" } }, 80 },
		{ "EastRoad", "NG_D2", 1, 20, { { "OUTER LOOP", 0 }, { "EAST ROAD" } }, 70 },
	}
	for _, s in list do
		local P = line(s[1])
		local d = P.dOf(s[2]) + (s[6] or 0)
		local p, t, r, e = P.at(d)
		local dir = t * s[3]
		local right = dir:Cross(UP)
		local off = P.ch.width / 2 + (if P.ch.sidewalk then 16 else 6) + s[4] / 2
		local base = p + right * off
		local g = K.groundY(base.X, base.Z) or (p.Y - 0.2)
		if e.deck == nil and math.abs(g - p.Y) < 3 then
			signboard(folder, V3(base.X, g, base.Z), dir, s[4], s[5], s[7])
		else
			say("  sign skipped at %s %s (deck or slope)", s[1], s[2])
		end
	end
	local parts, _, guis = K.count(folder)
	say("signboards: %d (breakable GuideSign); %d parts, %d guis", #folder:GetChildren(), parts, guis)
end
task.wait()

----------------------------------------------------------------------------------------
-- 4. The Summit Pass viewpoint
----------------------------------------------------------------------------------------
do
	local v = W.feature.Viewpoint
	local folder = L.folder(F, "Viewpoint", true)
	local ch = chainNamed("SummitPass")
	local made = 0
	for i = 1, #ch.nodes - 1 do
		local a, b = N[ch.nodes[i]], N[ch.nodes[i + 1]]
		local mx = (a.X + b.X) / 2
		if math.abs(a.Z - v.rowZ) < 1 and math.abs(b.Z - v.rowZ) < 1 and mx > v.x0 and mx < v.x1 then
			local south = V3(0, 0, 1)
			local off = south * (ch.width / 2 + v.depth / 2)
			local pa, pb = a + V3(0, TOP, 0) + off, b + V3(0, TOP, 0) + off
			L.beam(pa, pb, v.depth, 2.5, UP, K.with(K.ROAD, { Name = "LayBy", Parent = folder }), 0)
			local ea, eb = pa + south * (v.depth / 2 + 1), pb + south * (v.depth / 2 + 1)
			L.beam(ea + UP * 3.2, eb + UP * 3.2, 2, 4.2, UP, K.with(K.BARRIER, { Name = "Barrier", Parent = folder }), 0)
			for _, e in { { pa, (pa - pb).Unit }, { pb, (pb - pa).Unit } } do
				local q0 = e[1] + e[2] * 1 - south * (v.depth / 2)
				local q1 = e[1] + e[2] * 1 + south * (v.depth / 2 + 2)
				L.beam(q0 + UP * 3.2, q1 + UP * 3.2, 2, 4.2, UP, K.with(K.BARRIER, { Name = "Barrier", Parent = folder }), 0)
			end
			-- legs down to the slope under its outer edge
			for _, u in { 0.15, 0.5, 0.85 } do
				local q = pa:Lerp(pb, u) + south * (v.depth / 2 - 2)
				local g = K.groundY(q.X, q.Z, q.Y - 3)
				if g and q.Y - g > 4 then
					local h = q.Y - 2.5 - g + 1.5
					L.part(K.with(K.CONCRETE, { Name = "Leg", Size = V3(3, h, 3), CFrame = CFrame.new(q.X, g - 1.5 + h / 2, q.Z), Parent = folder }))
				end
			end
			local mid = (pa + pb) / 2
			signboard(folder, V3(mid.X, mid.Y, mid.Z + v.depth / 2 - 2.5), (pb - pa).Unit, 16, { { "SUMMIT VIEW" }, { string.format("%d", math.floor(XP.Pass.saddle + 0.5)) } }, Color3.fromRGB(104, 70, 44))
			made += 1
		end
	end
	say("viewpoint: %d lay-by piece(s) on the row z %d, %d parts", made, v.rowZ, (K.count(folder)))
end

----------------------------------------------------------------------------------------
-- 5. Sports Road: the sidewalk past the sites and the two entrance aprons
----------------------------------------------------------------------------------------
do
	local folder = L.folder(F, "Sites", true)
	local z0 = -2900 - 18 -- the road's north edge
	local sw = 12
	local aprons = {}
	for name, s in XP.Sites do
		table.insert(aprons, { name = name, x = s.entrance.X, z1 = s.z1 })
	end
	table.sort(aprons, function(a, b)
		return a.x < b.x
	end)
	local xA, xB = -1900, -650
	local cursor = xA
	local half = 30
	local pieces = 0
	local function walk(x0: number, x1: number)
		local n = math.ceil((x1 - x0) / 420)
		for k = 0, n - 1 do
			local a, b = x0 + (x1 - x0) * k / n, x0 + (x1 - x0) * (k + 1) / n
			L.beam(V3(a, TOP + 0.5, z0 - sw / 2), V3(b, TOP + 0.5, z0 - sw / 2), sw, THICK, UP, K.with(K.SIDEWALK, { Name = "Sidewalk", Parent = folder }), 0)
			pieces += 1
		end
	end
	for _, ap in aprons do
		walk(cursor, ap.x - half)
		-- the apron: road level, from the road's edge to the site's edge
		local depth = z0 - ap.z1
		L.beam(V3(ap.x - half, TOP, z0 - depth / 2), V3(ap.x + half, TOP, z0 - depth / 2), depth, THICK, UP, K.with(K.ROAD, { Name = "Apron_" .. ap.name, Parent = folder }), 0)
		signboard(folder, V3(ap.x + half + 10, -0.2, z0 - sw - 8), V3(-1, 0, 0), 20, { { if ap.name == "Soccer" then "SOCCER FIELD" else "SKATE PARK" } }, K.SIGN_BLUE)
		cursor = ap.x + half
	end
	walk(cursor, xB)
	say("sites: sidewalk x %d..%d in %d pieces, %d entrance aprons (60 wide); the sites stay empty", xA, xB, pieces, #aprons)
end

L.sanitize(F)
local parts, lights, guis, inst = K.count(F)
say("Map.Roads.Expansion.Features: %d instances, %d parts, %d lights, %d SurfaceGuis, %d signboards", inst, parts, lights, guis, signs)
G.waypoint("Map update features")
return table.concat(report, "\n")
