-- build/map/median.lua (traffic agent, 2026-10-27; user: "in the center of the highway add this
-- boarder between the streets" (image: a grass median with a W-beam guardrail along each edge)
-- and "for cars you can also make them take 2 lanes leave middle free"; then "the middle is way
-- too wide. should not be a cars length": 9 studs, RoadNetwork.Median.Half 4.5). ADDITIVE: lays
-- Map.Roads.Median along the Ring and Coast highways' middle (traffic keeps to lanes 2 and 3 each
-- way, RoadNetwork.trafficLanes) and paints the old inner lanes' dashed line (+-EdgeLine) solid
-- white, so the rest of that lane reads as an inner shoulder: Frames added to the road parts'
-- Paint SurfaceGuis (L.paintLine). Nothing else changes. Re-running clears and rebuilds only the
-- folder and those Frames. Every part and Frame (and any Paint gui it had to create) carries the
-- CollectionService tag TrafficOverhaul2026_10_27 (revert: delete them all).
-- Where it stops (RoadNetwork.Median): MedianStart studs from RW_W (the Ring <-> Coast bend and
-- the West road join there), short of RW_D (the Ring's traffic ends at the open drawbridge: cars
-- turn round there), short of RE_E on the Coast (it meets the Ring's outer edge), and outside the
-- Coast tunnel (a wall-ride tube). It runs straight through every road junction: no crossing.
-- Sections come from the same chain data and maths as build/map/roads.lua (L.sections), so it
-- follows the decks exactly (banked corners, the north overpass, the Western Viaduct).
-- Kept cheap (2026-10-27, user: "remember when building, and prior buildings too ... you need to
-- optimize to not lag"): every straight stretch is ONE grass piece and one rail per side (up to
-- 2000 studs), a bend one box per piece (not 4 wedges), posts every 24 studs (16 before), no
-- shadows, no touch, posts without collision or queries (L.part defaults + the props below).
-- _G.MedianDryRun = true: build nothing, report length, part count and every existing part
-- standing inside the median's volume (lamps, signs, stunt pieces) instead.
-- Run: loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/median.lua", true))()

local HttpService = game:GetService("HttpService")
local L = loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/lib.lua", true))()
local RN = L.roads()
local V3 = L.V3
local MAT = Enum.Material
local UP = Vector3.yAxis
local N = RN.Nodes
local TOP = RN.ROAD_TOP
local TAG = "TrafficOverhaul2026_10_27"
local SLIP = "TrafficOverhaul2026_10_27_Slip" -- (build/map/sliproads.lua's own pieces and strokes)
local DRY = _G.MedianDryRun == true
local MD = RN.Median

local HALF = MD.Half -- grass from -HALF to +HALF (covers the double yellow and the +-11 dashes)
local KERB = 0.5 -- the grass stands this much above the road surface
local POST_STEP = 24 -- (16 until 2026-10-27: a third fewer parts, user: "optimize to not lag")
local RAIL_IN = 0.7 -- the rail's centre this far in from the grass edge
local RAIL_Y, RAIL_H, RAIL_T = 2.0, 1.0, 0.22 -- above the grass: centre height, plate height, thickness

local CollectionService = game:GetService("CollectionService")
local map = L.map()
local roads = map.Roads
local folder = if DRY then nil else L.folder(roads, "Median", true)
if folder then
	L.tag(folder, TAG)
	-- the solid edge lines of an earlier run (tagged Frames on the road parts; never the slip
	-- roads' strokes, tagged SLIP too), then any tagged Paint gui left empty
	for _, inst in CollectionService:GetTagged(TAG) do
		if inst:IsA("Frame") and inst:IsDescendantOf(roads) and not CollectionService:HasTag(inst, SLIP) then
			inst:Destroy()
		end
	end
	for _, inst in CollectionService:GetTagged(TAG) do
		if inst:IsA("SurfaceGui") and inst:IsDescendantOf(roads) and #inst:GetChildren() == 0 then
			inst:Destroy()
		end
	end
	-- tag every stroke this run paints, and every Paint gui it has to create
	local paintSeg, paintGui = L.paintSeg, L.paintGui
	L.paintGui = function(part: BasePart, face: Enum.NormalId): SurfaceGui
		local had = false
		for _, g in part:GetChildren() do
			if g:IsA("SurfaceGui") and g.Name == "Paint" and g.Face == face then
				had = true
			end
		end
		local g = paintGui(part, face)
		if not had then
			L.tag(g, TAG)
		end
		return g
	end
	L.paintSeg = function(...): Frame?
		local fr = paintSeg(...)
		if fr then
			L.tag(fr, TAG)
		end
		return fr
	end
end

local grassColor = workspace.Terrain:GetMaterialColor(MAT.Grass)
local GRASS = { Name = "MedianGrass", Material = MAT.Grass, Color = grassColor, CastShadow = false, Tags = { TAG } }
local RAIL = { Name = "MedianRail", Material = MAT.Metal, Color = Color3.fromRGB(164, 170, 178), CastShadow = false, Tags = { TAG } }
local POST = { Name = "MedianPost", Material = MAT.Metal, Color = Color3.fromRGB(112, 116, 124), CastShadow = false, CanCollide = false, CanQuery = false, Tags = { TAG } }

local function lerpSec(a: any, b: any, u: number): any
	return { c = a.c:Lerp(b.c, u), r = a.r:Lerp(b.r, u).Unit, m = 1 + (a.m - 1) * (1 - u) + (b.m - 1) * u, bank = a.bank + (b.bank - a.bank) * u, t = a.t:Lerp(b.t, u).Unit }
end
local function raised(s: any): any
	local o = table.clone(s)
	o.c = s.c + UP * KERB
	return o
end
local function props(base: { [string]: any }): { [string]: any }
	local p = table.clone(base)
	p.Parent = folder
	return p
end

-- A chain's sections exactly as roads.lua lays them (open chains trimmed at their ends).
local function chainOf(name: string): any
	for _, ch in RN.Chains do
		if ch.name == name then
			return ch
		end
	end
	error("no chain " .. name)
end
local ringSet = {}
for _, n in chainOf("Ring").nodes do
	ringSet[n] = true
end
local function sectionsOf(ch: any): (any, { number }, { [string]: number }, number)
	local closed = ch.closed == true
	local pts, banks = {}, {}
	for i, n in ch.nodes do
		pts[i] = N[n] + V3(0, TOP, 0)
		banks[i] = ch.banks and ch.banks[n] or 0
	end
	local n = #pts
	local t0 = 0
	if not closed then
		-- roads.lua trimFor: a non-ring chain ending on a ring node stops 32 studs short of it
		t0 = if ringSet[ch.nodes[1]] then 32 else 0
		local t1 = if ringSet[ch.nodes[n]] then 32 else 0
		if t0 > 0 then
			pts[1] = pts[1] + (pts[2] - pts[1]).Unit * t0
		end
		if t1 > 0 then
			pts[n] = pts[n] + (pts[n - 1] - pts[n]).Unit * t1
		end
	end
	local secs = L.sections(pts, banks, closed)
	local edgeCount = if closed then n else n - 1
	local arc = { 0 }
	for i = 1, edgeCount do
		local j = i % n + 1
		arc[i + 1] = arc[i] + L.flat(pts[j] - pts[i]).Magnitude
	end
	-- arc of each node centre (an open chain's first point was moved t0 in)
	local at = {}
	for i, nm in ch.nodes do
		at[nm] = arc[i] - (if i == 1 then t0 else 0)
	end
	return secs, arc, at, edgeCount
end

-- the section at arc x (0..total) of a chain
local function secAt(secs: any, arc: { number }, edgeCount: number, x: number): any
	for i = 1, edgeCount do
		if x <= arc[i + 1] + 1e-6 then
			local len = arc[i + 1] - arc[i]
			local u = if len > 1e-6 then math.clamp((x - arc[i]) / len, 0, 1) else 0
			return lerpSec(secs[i], secs[i % #secs + 1], u)
		end
	end
	return secs[#secs]
end

local report = {}
local count = { grass = 0, rails = 0, posts = 0, length = 0, lines = 0 }
local found: { [Instance]: string } = {}
local overlapParams = OverlapParams.new()
overlapParams.FilterType = Enum.RaycastFilterType.Exclude
overlapParams.FilterDescendantsInstances = { roads:FindFirstChild("Ring"), roads:FindFirstChild("Coast"), workspace.Terrain, folder }

local MAX_RUN = 2000
-- Does section m lie on the straight from section a to section c, with the same cross-section
-- (same right vector, bank and miter)? Then a..c can be one box.
local function straightRun(a: any, m: any, c: any): boolean
	if not (L.isBox(a, m) and L.isBox(m, c)) then
		return false
	end
	local d = c.c - a.c
	local len2 = d:Dot(d)
	if len2 < 1e-6 then
		return false
	end
	local u = (m.c - a.c):Dot(d) / len2
	return u > 0 and u < 1 and (m.c - (a.c + d * u)).Magnitude < 0.03
end

-- A box from section s1 to s2 (lateral -half..half, top `lift` above the sections), extended so
-- its outer corners cover both skewed cross-sections of a bend.
local function bentBox(s1: any, s2: any, half: number, thickness: number, lift: number, p: { [string]: any }): BasePart
	local a, b = L.secPoint(s1, 0), L.secPoint(s2, 0)
	local up = (L.secUp(s1) + L.secUp(s2)).Unit
	local dir = (b - a).Unit
	local ext = 0
	for _, sec in { s1, s2 } do
		local r = (L.secPoint(sec, half) - L.secPoint(sec, -half)).Unit
		local c = math.clamp(math.abs(r:Dot(dir)), 0, 0.95)
		ext = math.max(ext, half * c / math.sqrt(1 - c * c))
	end
	return L.beam(a + up * lift, b + up * lift, half * 2, thickness, up, p, 2 * ext + 0.04)
end

-- Lay the median over arc interval [a, b] of a chain (b may pass the end of a closed chain).
local function lay(ch: any, secs: any, arc: { number }, edgeCount: number, a: number, b: number)
	local total = arc[edgeCount + 1]
	local closed = ch.closed == true
	local function pieceSec(x: number): any
		local xw = if closed then x % total else math.clamp(x, 0, total)
		return secAt(secs, arc, edgeCount, xw)
	end
	-- break points: section arcs inside (a, b), unwrapped
	local marks = { a }
	local laps = if closed then math.ceil(b / total) else 1
	for lap = 0, laps do
		for i = 1, edgeCount + 1 do
			local x = arc[i] + lap * total
			if x > a + 0.5 and x < b - 0.5 then
				table.insert(marks, x)
			end
		end
	end
	table.insert(marks, b)
	table.sort(marks)
	-- straight, flat, unbanked stretches become ONE grass piece and one rail per side (up to
	-- MAX_RUN studs: a part's size limit is 2048) instead of one per section (2026-10-27, user:
	-- "optimize to not lag ... prior buildings too")
	local runs = {}
	do
		local i = 1
		while i < #marks do
			local j = i + 1
			while j < #marks and marks[j + 1] - marks[i] <= MAX_RUN and straightRun(pieceSec(marks[i]), pieceSec(marks[j]), pieceSec(marks[j + 1])) do
				j += 1
			end
			table.insert(runs, { marks[i], marks[j] })
			i = j
		end
	end
	for k = 1, #runs do
		local x0, x1 = runs[k][1], runs[k][2]
		if x1 - x0 > 0.2 then
			local r1, r2 = pieceSec(x0), pieceSec(x1)
			local s1, s2 = raised(r1), raised(r2)
			if not DRY and MD.EdgeLine then
				-- the old inner lane's dashes, painted solid (the inner shoulder's edge line)
				local upR = L.secUp(r1)
				for _, side in { -1, 1 } do
					local lat = side * MD.EdgeLine
					count.lines += L.paintLine(L.secPoint(r1, lat), L.secPoint(r2, lat), 0.6, L.C.LineWhite, { up = upR })
				end
			end
			count.length += x1 - x0
			if DRY then
				local c1, c2 = L.secPoint(s1, 0), L.secPoint(s2, 0)
				local mid = (c1 + c2) / 2 + UP * 1.5
				local dir = c2 - c1
				local cf = CFrame.lookAt(mid, mid + dir)
				for _, p in workspace:GetPartBoundsInBox(cf, V3(HALF * 2, 4, dir.Magnitude), overlapParams) do
					if not found[p] then
						found[p] = string.format("%s at (%.0f, %.0f)", p:GetFullName(), p.Position.X, p.Position.Z)
					end
				end
				count.grass += 1
				count.rails += 2
			else
				-- one box per piece: on a bend a box along the chord, long enough that its corners
				-- reach both cross-sections; neighbours alternate 0.03 up so their small overlaps
				-- never flicker (L.quad made 4 wedges per bent piece)
				if L.isBox(s1, s2) then
					L.quad(s1, s2, -HALF, HALF, KERB + 1.1, props(GRASS))
				else
					bentBox(s1, s2, HALF, KERB + 1.1, (k % 2) * 0.03, props(GRASS))
				end
				count.grass += 1
				local up = L.secUp(s1)
				for _, side in { -1, 1 } do
					local lat = side * (HALF - RAIL_IN)
					local pa, pb = L.secPoint(s1, lat) + up * RAIL_Y, L.secPoint(s2, lat) + up * RAIL_Y
					-- (L.beam hangs the plate under its line: lift by half its height)
					L.beam(pa + up * (RAIL_H / 2), pb + up * (RAIL_H / 2), RAIL_T, RAIL_H, up, props(RAIL), 0.04)
					count.rails += 1
				end
			end
		end
		if k % 40 == 0 then
			task.wait()
		end
	end
	-- posts every POST_STEP studs
	local x = math.ceil(a / POST_STEP) * POST_STEP
	while x <= b do
		local s = raised(pieceSec(x))
		local up = L.secUp(s)
		for _, side in { -1, 1 } do
			if not DRY then
				local p = L.secPoint(s, side * (HALF - RAIL_IN - RAIL_T / 2 - 0.2))
				local h = RAIL_Y + RAIL_H / 2
				local right = (L.secPoint(s, 1) - s.c).Unit -- (the banked surface's right: square to up)
				L.part(props({
					Name = POST.Name, Material = POST.Material, Color = POST.Color, CastShadow = false, CanCollide = false, CanQuery = false, Tags = POST.Tags,
					Size = V3(0.35, h, 0.35), CFrame = CFrame.fromMatrix(p + up * (h / 2), right, up),
				}))
			end
			count.posts += 1
		end
		x += POST_STEP
		if count.posts % 400 == 0 then
			task.wait()
		end
	end
end

-- Ring: from RW_W (+MedianStart) forward through the north, east and south sides to RW_D (-TerminusPad)
do
	local ch = chainOf("Ring")
	local secs, arc, at, edgeCount = sectionsOf(ch)
	local total = arc[edgeCount + 1]
	local a = at.RW_W + MD.Start
	local b = at.RW_D - MD.TerminusPad
	if b < a then
		b += total
	end
	lay(ch, secs, arc, edgeCount, a, b)
	table.insert(report, string.format("Ring: %.0f studs (%.0f .. %.0f of %.0f)", b - a, a, b, total))
end

-- Coast: from RW_W (+MedianStart) to RE_E (-CoastEndPad), without the tunnel (+-TunnelPad)
do
	local ch = chainOf("Coast")
	local secs, arc, at, edgeCount = sectionsOf(ch)
	local a = at.RW_W + MD.Start
	local b = arc[edgeCount + 1] - (MD.CoastEndPad - 32)
	-- the tunnel: the east side between z0 and z1 (nodes there run north, arc grows as z falls)
	local TN = RN.Tunnel
	local t0, t1 = math.huge, -math.huge
	for i, nm in ch.nodes do
		local p = N[nm]
		if math.abs(p.X - TN.x) < 5 and p.Z >= TN.z0 - MD.TunnelPad and p.Z <= TN.z1 + MD.TunnelPad then
			t0, t1 = math.min(t0, arc[i]), math.max(t1, arc[i])
		end
	end
	-- the exact mouths +- the pad, from the straight's geometry
	local before, after = a, b
	if t0 < t1 then
		-- nodes are every 160 on that straight: use the z of the mouths directly
		local zSouth, zNorth = TN.z1 + MD.TunnelPad, TN.z0 - MD.TunnelPad
		for i = 1, edgeCount do
			local pa, pb = N[ch.nodes[i]], N[ch.nodes[i + 1]]
			if math.abs(pa.X - TN.x) < 5 and math.abs(pb.X - TN.x) < 5 then
				local function cross(z: number): number?
					if (pa.Z - z) * (pb.Z - z) <= 0 and pa.Z ~= pb.Z then
						return arc[i] + (arc[i + 1] - arc[i]) * (pa.Z - z) / (pa.Z - pb.Z)
					end
					return nil
				end
				before = cross(zSouth) or before
				after = cross(zNorth) or after
			end
		end
		lay(ch, secs, arc, edgeCount, a, before)
		lay(ch, secs, arc, edgeCount, after, b)
		table.insert(report, string.format("Coast: %.0f + %.0f studs (tunnel gap %.0f .. %.0f)", before - a, b - after, before, after))
	else
		lay(ch, secs, arc, edgeCount, a, b)
		table.insert(report, string.format("Coast: %.0f studs", b - a))
	end
end

table.insert(report, string.format("%s: %.0f studs of median %.1f wide, %d grass pieces, %d rails, %d posts, %d edge-line strokes", if DRY then "DRY RUN" else "built", count.length, HALF * 2, count.grass, count.rails, count.posts, count.lines))
if DRY then
	local list = {}
	for _, s in found do
		table.insert(list, s)
	end
	table.sort(list)
	table.insert(report, string.format("%d existing parts inside the median's volume:", #list))
	for i = 1, math.min(#list, 80) do
		table.insert(report, "  " .. list[i])
	end
end
return table.concat(report, "\n")
