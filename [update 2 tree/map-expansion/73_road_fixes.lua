-- map-expansion/73_road_fixes.lua (contract F2, 2026-11-23): MAP REPAIRS AT THE HIGHWAYS. A tester driving the
-- unpublished place, word for word: "Pretty much every highway in the new update is cut off with a barrier, mainly
-- flooring issues on the corners, new boost pads dont have the arrows and are blank, uncentered often.. mkae sure this
-- isnt hte case"; and, of a car wedged at a barrier's end: "Skill issue sure, but the fact that its possible for the gap
-- to cause issues when hugging the wall i think should be fixed." Contract: contracts/F2_junctions_barriers_pads.md;
-- report reports/F2.md (every number, the run order, the undo).
--
--   C.run("73_road_fixes.lua", mode, item, opt)   (any region: it works on the whole map; leave _G.MX_REGION unset)
--   mode  "dry"   what it would do, nothing written
--         "apply" does it (re-running replaces its own work), between ChangeHistory waypoints
--         "undo"  puts back what it took away, deletes what it laid
--         "check" read only: the rules of the contract's item 6, counted
--   item  "mouths" | "floors" | "ends" | "pads" | "lanes" | "all" (nil = "all"; apply order mouths, floors, ends, pads,
--         lanes; undo order the reverse)
--   opt   optional table: slipPath (the open-mouth slip builder, a path the relay serves; default this folder's
--         fixes/stage_sliproads/sliproads.lua), newOnly (ends: only barriers of the new land), allRoads (ends: also
--         the road folders the contract's dump left out, i.e. the old map's own roads; default off: those only hold
--         ends), cap (ends: most parts, default 500)
-- Long runs go on in the background: poll _G.MX_RoadFixes (phase, done, total, finished, err, report).
--
-- THE ITEMS
--   mouths  no wall across a road's end: runs the staged slip-road builder with _G.SlipOpenMouths = true (its header:
--           the old noses KEPT in ServerStorage.MXRemoved.RoadFixes, nothing of a barrier between a join's two lanes,
--           every barrier end at a ramp flared, a stop line across each road's inbound half), then "floors". Undo: the
--           same builder with _G.SlipOpenMouths = false (the noses and the blunt ends exactly as before).
--   floors  no pit beside a lane: at every slip join the two corner triangles between the road's deck, each slip lane's
--           near edge (the union of the slip builder's own chord boxes: their chord line offset by half the lane,
--           mitred) and the highway's deck edge (its ribbon as the road layer lays it), paved with the road's own deck
--           (DP Road Wet), top 0.05 under the decks' (the slip pieces' tops are 0.05 / 0.1 under: every step 0.05 or
--           less), butted to the slip lanes (no face in one plane), tucked under the highway and road decks; and where a
--           road's deck starts past the highway's edge, the strip between, tucked under both. Parts in
--           Map.Roads.RoadFixes.Floors (Map.Roads: the police take it for road, the car never wall-rides it).
--   ends    no barrier end a car can catch, on every barrier line but a slip join's own (the slip builder's): a free
--           end whose own line meets another barrier (its end or its side) within 14 studs, with floor in front of the
--           gap, closed by a piece; a joint whose end face stands out of the line toward
--           the traffic by over 0.3 joined by a taper (1 in 8); a free end with floor in front of it that a car coming
--           along the line meets (rays along the line hit its end face) FLARED: its last 16 studs turned 2 away from
--           the traffic (1 in 8; the piece kept in ServerStorage.MXRemoved.RoadFixes, a trimmed copy and the flare laid
--           in Map.Roads.RoadFixes.Ends), or, when too short for it, laid again 2 further out.
--   pads    every bare boost plate of the new land (Map.MXLand: the side roads', the highways', the stunt bays' and
--           stops') becomes the game's own pad (TrackKit Pieces.boost, as build/map/loopboosts.lua lays it: the plate
--           tag RaceBoost + its six chevrons in a Model, which RaceFeatureController's flash needs), on its deck's
--           slope, the plate's top 0.07 over the deck; a pair of plates 14 apart on a 28-wide road becomes ONE pad on
--           the road's middle (a pad boosts both ways: RaceFeatureController, within MaxAngle of its arrow or its
--           reverse); a highway pad (four lanes of 15 since 2026-11-23: RoadNetwork.Lanes / laneLines) wider than a
--           lane goes on its carriageway's dashed line (16 from the centre line: spanning both lanes), one that fits a
--           lane on that lane's middle; its arrow along the road. The old plates kept in MXRemoved.RoadFixes. Pads that
--           already carry chevrons (the game's own Map.LoopBoosts, the road stunts' glide rows, the side roads' 46
--           Models of 68_rural_places.lua) are left as they are; the loop bays' entry pads (LoopEntryPad = true) only
--           get their six chevrons where they stand.
--   lanes   things standing in a lane (the lane scan's car box, 8 x 5 x 16 from 1.2 over the deck, at a quarter of the
--           road each side of its middle, every 10 studs): a barrier piece of another road across it (JSkyLink at
--           MXNS_32) moved away; a stop sign or a signal pole moved along its own street away from its junction (and
--           out from the road) to the nearest spot with no deck under it and in no lane; a roadside tree in a lane
--           moved away; a town kerb tree (PalmsTE / TN / TW) whose solid parts' boxes reach a lane replaced by the fall
--           tree Tree3 where that one's boxes stay clear, else moved away. The circus islands are not changed: their
--           lane boxes are shown clear by the island's true shape ("check").
-- Every part laid: anchored, CanTouch off, no shadow, attribute RoadFix = <item> (and RoadFixKey = where); everything
-- taken away is in ServerStorage.MXRemoved.RoadFixes with RoadFix = <item> and MXParent (its old parent's full name),
-- or (moved signs) attribute RoadFixPivot = its old pivot. Yields every 50 parts.
local C, mode, item, opt = ...
opt = opt or {}

---------------------------------------------------------------------------------------------------------------------
-- GEO: pure geometry (no instance touched). "lib" returns it (the offline tools load this file with mode "lib").
---------------------------------------------------------------------------------------------------------------------
local GEO = {}
local V3 = Vector3.new
local UP = Vector3.yAxis
GEO.TOP = 0.4 -- RoadNetwork.ROAD_TOP
GEO.SAG, GEO.MAX_PIECE = 0.25, 40 -- build/map/sliproads.lua's chord rules
GEO.FLARE_LEN, GEO.FLARE_OFF = 16, 2 -- a flare: the last 16 studs turned 2 away (1 in 8)
GEO.FLOOR_DROP = 0.05 -- the corner paving's top under the decks'
GEO.GAP_MAX = 14 -- two ends closer than this with floor beside: one line
GEO.STEP_MAX = 0.3 -- a joint's end face standing out of the line by more than this: a taper
GEO.CAR = V3(8, 5, 16) -- the lane scan's car box

local function flat(v: Vector3): Vector3
	return V3(v.X, 0, v.Z)
end
GEO.flat = flat
local function unit(v: Vector3): Vector3
	local m = v.Magnitude
	return if m > 1e-9 then v / m else v
end
GEO.unit = unit
-- (x, z) cross product: > 0 when b is to the left of a (x right, z down: "left" = (-a.Z, a.X))
local function cross2(a: Vector3, b: Vector3): number
	return a.X * b.Z - a.Z * b.X
end
GEO.cross2 = cross2
local function leftOf(d: Vector3): Vector3
	return V3(-d.Z, 0, d.X)
end

function GEO.distToSeg(p: Vector3, a: Vector3, b: Vector3): number
	local ab = flat(b - a)
	local ap = flat(p - a)
	local l2 = ab:Dot(ab)
	local t = if l2 > 1e-9 then math.clamp(ap:Dot(ab) / l2, 0, 1) else 0
	return (ap - ab * t).Magnitude
end

-- sliproads.lua's reduce: the indices of the curve points its pieces run between
function GEO.reduce(pts: { Vector3 }): { number }
	local out = { 1 }
	local i = 1
	while i < #pts do
		local j = i + 1
		while j < #pts do
			local c = j + 1
			local a, b = pts[i], pts[c]
			local ok = flat(b - a).Magnitude <= GEO.MAX_PIECE
			if ok then
				for k = i + 1, c - 1 do
					if GEO.distToSeg(pts[k], a, b) > GEO.SAG then
						ok = false
						break
					end
				end
			end
			if not ok then
				break
			end
			j = c
		end
		table.insert(out, j)
		i = j
	end
	return out
end

-- the chord points of a slip curve (flat), as its pieces run between them
function GEO.chordPoints(curve: any): { Vector3 }
	local out = {}
	for _, k in GEO.reduce(curve.pts) do
		table.insert(out, flat(curve.pts[k]))
	end
	return out
end

-- a 2D segment intersection: (point, s along a..b, u along c..d) or nil
function GEO.segX(a: Vector3, b: Vector3, c: Vector3, d: Vector3): (Vector3?, number?, number?)
	local r, e = b - a, d - c
	local den = cross2(r, e)
	if math.abs(den) < 1e-12 then
		return nil
	end
	local w = c - a
	local s, u = cross2(w, e) / den, cross2(w, r) / den
	if s >= -1e-7 and s <= 1 + 1e-7 and u >= -1e-7 and u <= 1 + 1e-7 then
		return a + r * s, s, u
	end
	return nil
end

-- a flat polyline offset by `off` to its left (negative: right), mitred: the union edge of chord boxes laid as
-- sliproads.lua lays them (each extended by w/2 tan(turn/2)) on the side where those extensions meet
function GEO.offset(P: { Vector3 }, off: number): { Vector3 }
	local segs = {}
	for i = 1, #P - 1 do
		local d = unit(P[i + 1] - P[i])
		local n = leftOf(d) * off
		table.insert(segs, { P[i] + n, P[i + 1] + n, d })
	end
	local out = { segs[1][1] }
	for i = 1, #segs - 1 do
		local a0, _, da = segs[i][1], segs[i][2], segs[i][3]
		local b0, _, db = segs[i + 1][1], segs[i + 1][2], segs[i + 1][3]
		local den = cross2(da, db)
		if math.abs(den) < 1e-9 then
			table.insert(out, segs[i][2])
		else
			local s = cross2(b0 - a0, db) / den
			table.insert(out, a0 + da * s)
		end
	end
	table.insert(out, segs[#segs][2])
	return out
end

function GEO.inPoly(x: number, z: number, poly: { Vector3 }): boolean
	local inside = false
	local j = #poly
	for i = 1, #poly do
		local a, b = poly[i], poly[j]
		if (a.Z > z) ~= (b.Z > z) and x < (b.X - a.X) * (z - a.Z) / (b.Z - a.Z) + a.X then
			inside = not inside
		end
		j = i
	end
	return inside
end

function GEO.area(poly: { Vector3 }): number
	local a = 0
	for i = 1, #poly do
		local p, q = poly[i], poly[i % #poly + 1]
		a += p.X * q.Z - q.X * p.Z
	end
	return math.abs(a) / 2
end

-- L.sections on a flat point list: { c, r, m } (r: the horizontal right, m: the mitre factor)
function GEO.sections(pts: { Vector3 }): { any }
	local out = {}
	for i = 1, #pts do
		local prev, nxt = pts[i - 1], pts[i + 1]
		local tin = if prev then unit(flat(pts[i] - prev)) else nil
		local tout = if nxt then unit(flat(nxt - pts[i])) else nil
		local t = if tin and tout then tin + tout else (tin or tout)
		if t.Magnitude < 1e-4 then
			t = tout or tin
		end
		t = unit(t)
		local r = unit(t:Cross(UP))
		local m = 1
		if tin and tout then
			m = 1 / math.max(0.5, r:Dot(unit(tin:Cross(UP))))
		end
		out[i] = { c = pts[i], r = r, m = m }
	end
	return out
end

-- the node list of a chain (closed chains: their repeated last node dropped) and whether it is closed
local function chainList(RN: any, name: string): ({ string }?, boolean)
	for _, ch in RN.Chains do
		if ch.name == name then
			local nodes = ch.nodes
			if #nodes > 2 and nodes[1] == nodes[#nodes] then
				local l = table.clone(nodes)
				table.remove(l)
				return l, true
			end
			return nodes, false
		end
	end
	return nil, false
end
GEO.chainList = chainList

-- up to `k` points of chain `name` on each side of node `node` (wrapping round a closed chain), flat
function GEO.around(RN: any, name: string, node: string, k: number): { Vector3 }?
	local nodes, closed = chainList(RN, name)
	if not nodes then
		return nil
	end
	local at = table.find(nodes, node)
	if not at then
		return nil
	end
	local out = {}
	for d = -k, k do
		local i = at + d
		if closed then
			i = (i - 1) % #nodes + 1
		end
		local n = nodes[i]
		if n then
			table.insert(out, flat(RN.Nodes[n]))
		end
	end
	return out
end

-- the deck's edge (the road layer's ribbon: section point c + r half m) of a local point list, on the side of `ref`
function GEO.edge(pts: { Vector3 }, ref: Vector3, half: number, at: Vector3): { Vector3 }
	local secs = GEO.sections(pts)
	-- the side: the one whose edge point nearest `at` lies toward `ref`
	local best, bi = math.huge, 1
	for i, s in secs do
		local d = (s.c - at).Magnitude
		if d < best then
			best, bi = d, i
		end
	end
	local sgn = if secs[bi].r:Dot(ref) >= 0 then 1 else -1
	local out = {}
	for _, s in secs do
		table.insert(out, s.c + s.r * (sgn * half * s.m))
	end
	return out
end

-- first crossing of polyline A (walked from its start) with polyline B: (point, index of A's segment)
local function firstX(A: { Vector3 }, B: { Vector3 }): (Vector3?, number?)
	for i = 1, #A - 1 do
		local best, bs = nil, math.huge
		for j = 1, #B - 1 do
			local p, s = GEO.segX(A[i], A[i + 1], B[j], B[j + 1])
			if p and s < bs then
				best, bs = p, s
			end
		end
		if best then
			return best, i
		end
	end
	return nil, nil
end
GEO.firstX = firstX

-- a slip side's frame: J, along (driving toward J on its in edge, flat unit), right (toward the road), hw, rw
function GEO.frame(RN: any, side: any): (Vector3, Vector3, Vector3, number, number)
	local J = RN.Nodes[side.node]
	local e = side.inEdge
	local other = if e.a == side.node then e.b else e.a
	local along = unit(flat(J - RN.Nodes[other]))
	local right = unit(along:Cross(UP))
	local out = unit(flat(RN.Nodes[side.street] - J))
	if right:Dot(out) < 0 then
		right = -right
	end
	return J, along, right, e.width / 2, side.edge.width / 2
end

-- the curves of a side: its curb lane's exit and merge (the outermost when two lanes turn)
function GEO.sideCurves(RN: any, side: any): (any?, any?)
	local ex, me = nil, nil
	for _, c in RN.slipCurves() do
		if c.node == side.node and c.street == side.street then
			if c.kind == "exit" and (not ex or c.hw > ex.hw) then
				ex = c
			elseif c.kind == "merge" and (not me or c.hw > me.hw) then
				me = c
			end
		end
	end
	return ex, me
end

-- THE CORNERS of a slip side: per curve the polygon between the highway's deck edge, the road's deck edge and the
-- slip lane's near edge: { kind, poly (flat, apex C last), apex, top } (top: the paving's top, world Y)
function GEO.corners(RN: any, side: any): ({ any }, string?)
	local J, along, right, hw, rw = GEO.frame(RN, side)
	local ex, me = GEO.sideCurves(RN, side)
	if not (ex and me) then
		return {}, "no curves"
	end
	local Jf = flat(J)
	-- the highway's edge: the points of its chain(s) round J (2 each way), in the order of driving (by their place
	-- along the in edge's direction), laid as the road layer lays them
	local before = GEO.around(RN, side.inEdge.road, side.node, 2)
	local after = GEO.around(RN, side.outEdge.road, side.node, 2)
	if not (before and after) then
		return {}, "highway chain not found"
	end
	local hwPts = {}
	for _, l in { before, after } do
		for _, p in l do
			local dup = false
			for _, q in hwPts do
				if (q - p).Magnitude < 0.01 then
					dup = true
				end
			end
			if not dup and (p - Jf).Magnitude < 600 then
				table.insert(hwPts, p)
			end
		end
	end
	table.sort(hwPts, function(a, b)
		return (a - Jf):Dot(along) < (b - Jf):Dot(along)
	end)
	local hwEdge = GEO.edge(hwPts, right, hw, Jf)
	-- the road's points from J outward
	local rd = GEO.around(RN, side.edge.road, side.node, 3)
	if not rd then
		return {}, "road chain not found"
	end
	local rdPts = { Jf }
	local S = flat(RN.Nodes[side.street])
	-- (keep the points on the street's side of J, in order of distance)
	local list = {}
	for _, p in rd do
		if (p - Jf).Magnitude > 0.5 and (p - Jf):Dot(S - Jf) > 0 then
			table.insert(list, p)
		end
	end
	table.sort(list, function(a, b)
		return (a - Jf).Magnitude < (b - Jf).Magnitude
	end)
	for _, p in list do
		table.insert(rdPts, p)
	end
	if #rdPts < 2 then
		return {}, "road too short"
	end
	local top = J.Y + GEO.TOP - GEO.FLOOR_DROP
	local out = {}
	for _, c in { ex, me } do
		local P = GEO.chordPoints(c)
		-- oriented from the highway's end to the road's end
		if c.kind == "merge" then
			local r = {}
			for i = #P, 1, -1 do
				table.insert(r, P[i])
			end
			P = r
		end
		local a, b = P[1], P[#P]
		local towardJ = cross2(b - a, Jf - a) > 0 -- (J on the chord's left)
		local near = GEO.offset(P, (if towardJ then 1 else -1) * c.width / 2)
		-- the road's edge on this curve's side (the side of the road its highway end lies on)
		local rdEdge = GEO.edge(rdPts, a - Jf, rw, Jf)
		local p1, i1 = firstX(near, hwEdge)
		-- walked from the road's end back
		local rev = {}
		for i = #near, 1, -1 do
			table.insert(rev, near[i])
		end
		local p2, j2 = firstX(rev, rdEdge)
		local apex = firstX(hwEdge, rdEdge)
		if not (p1 and p2 and apex and i1 and j2) then
			table.insert(out, { kind = c.kind, err = "no crossing" })
			continue
		end
		local i2 = #near - j2 -- (rev's segment j2 = near's segment #near - j2)
		local poly = { p1 }
		for k = i1 + 1, i2 do
			table.insert(poly, near[k])
		end
		table.insert(poly, p2)
		table.insert(poly, apex)
		table.insert(out, { kind = c.kind, poly = poly, apex = apex, top = top, area = GEO.area(poly), near = near })
	end
	return out, nil
end

-- a side's interior: its exit curve, across the road, its merge curve (the staged slip builder's own test)
function GEO.interior(RN: any, side: any): { Vector3 }?
	local ex, me = GEO.sideCurves(RN, side)
	if not (ex and me) then
		return nil
	end
	local poly = {}
	for _, p in ex.pts do
		table.insert(poly, flat(p))
	end
	for _, p in me.pts do
		table.insert(poly, flat(p))
	end
	return poly
end

-- two boxes (CFrame, size) overlap (separating axes)
function GEO.boxesMeet(ca: CFrame, sa: Vector3, cb: CFrame, sb: Vector3, margin: number?): boolean
	local A = { ca.RightVector, ca.UpVector, ca.LookVector }
	local B = { cb.RightVector, cb.UpVector, cb.LookVector }
	local ha = { sa.X / 2, sa.Y / 2, sa.Z / 2 }
	local hb = { sb.X / 2, sb.Y / 2, sb.Z / 2 }
	local d = cb.Position - ca.Position
	local axes = {}
	for i = 1, 3 do
		table.insert(axes, A[i])
		table.insert(axes, B[i])
		for j = 1, 3 do
			local c = A[i]:Cross(B[j])
			if c.Magnitude > 1e-6 then
				table.insert(axes, c.Unit)
			end
		end
	end
	for _, ax in axes do
		local ra, rb = 0, 0
		for i = 1, 3 do
			ra += ha[i] * math.abs(A[i]:Dot(ax))
			rb += hb[i] * math.abs(B[i]:Dot(ax))
		end
		if math.abs(d:Dot(ax)) > ra + rb - (margin or 0) then
			return false
		end
	end
	return true
end

-- THE LANE BOXES of every chain (the lane scan's): every 10 studs along its node line from 4 to its length - 4, at a
-- quarter of the road each side of its middle (min(30, w / 2 - 4) / 2), 8 x 5 x 16 from 1.2 over the deck. Hashed by
-- 64-stud cells: GEO.laneBoxesNear(L, p, r).
function GEO.laneBoxes(RN: any, only: { [string]: boolean }?): any
	local boxes, grid = {}, {}
	local CELL = 64
	for _, ch in RN.Chains do
		if only and not only[ch.name] then
			continue
		end
		local nodes = ch.nodes
		local w = ch.width or 36
		local side = math.min(30, w / 2 - 4)
		local total = 0
		local seg = {}
		for i = 1, #nodes - 1 do
			local a, b = RN.Nodes[nodes[i]], RN.Nodes[nodes[i + 1]]
			if a and b then
				table.insert(seg, { a, b, total })
				total += (b - a).Magnitude
			end
		end
		for _, s in seg do
			local a, b, d0 = s[1], s[2], s[3]
			local len = (b - a).Magnitude
			if len < 0.05 then
				continue
			end
			local dir = (b - a) / len
			local right = unit(V3(dir.X, 0, dir.Z):Cross(UP))
			local d = math.ceil(d0 / 10) * 10 - d0
			while d < len do
				local at = d0 + d
				if at >= 4 and at <= total - 4 then
					local c = a + dir * d
					for _, sgn in { -1, 1 } do
						local p = c + right * (sgn * side / 2) + UP * (GEO.TOP + 1.2 + 2.5)
						local cf = CFrame.lookAt(p, p + dir)
						local rec = { cf = cf, size = GEO.CAR, chain = ch.name }
						table.insert(boxes, rec)
						local key = math.floor(p.X / CELL) .. "," .. math.floor(p.Z / CELL)
						grid[key] = grid[key] or {}
						table.insert(grid[key], rec)
					end
				end
				d += 10
			end
		end
	end
	return { boxes = boxes, grid = grid, CELL = CELL }
end
function GEO.laneBoxesNear(LB: any, p: Vector3, r: number): { any }
	local out = {}
	local CELL = LB.CELL
	for cx = math.floor((p.X - r) / CELL), math.floor((p.X + r) / CELL) do
		for cz = math.floor((p.Z - r) / CELL), math.floor((p.Z + r) / CELL) do
			for _, b in LB.grid[cx .. "," .. cz] or {} do
				table.insert(out, b)
			end
		end
	end
	return out
end

if mode == "lib" then
	return GEO
end

---------------------------------------------------------------------------------------------------------------------
-- STUDIO
---------------------------------------------------------------------------------------------------------------------
assert(C, "73_road_fixes.lua runs through map-expansion/common.lua (C.run)")
item = item or "all"
assert(mode == "dry" or mode == "apply" or mode == "undo" or mode == "check", "mode: dry | apply | undo | check | lib")
local ITEMS = { "mouths", "floors", "ends", "pads", "lanes" }
assert(item == "all" or table.find(ITEMS, item), "item: mouths | floors | ends | pads | lanes | all")
local HttpService = game:GetService("HttpService")
local CS = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local L = C.lib()
local map = C.map
local roads = map.Roads
local SLIP_TAG = "TrafficOverhaul2026_10_27_Slip"
local RN = L.roads()
local N = RN.Nodes
local TOP = RN.ROAD_TOP
local state = { phase = "start", done = 0, total = 0, finished = false, err = nil, report = {} }
_G.MX_RoadFixes = state
local function say(fmt: string, ...)
	table.insert(state.report, string.format(fmt, ...))
end
local tick = 0
local function breathe()
	tick += 1
	if tick % 50 == 0 then
		task.wait()
	end
end
local function store(): Folder
	return C.removed("RoadFixes") :: Folder
end
local function fixRoot(name: string): Folder
	return L.folder(L.folder(roads, "RoadFixes"), name) :: Folder
end
-- out of the map into MXRemoved.RoadFixes (attributes MXParent, RoadFix, RoadFixKey)
local function keepAway(inst: Instance, what: string, key: string)
	inst:SetAttribute("RoadFix", what)
	inst:SetAttribute("RoadFixKey", key)
	C.takeOut(inst, "RoadFixes")
end
-- back where it stood, unless the same thing (name, size, place) already stands there again (a builder laid it anew)
local function putBack(inst: Instance): string
	local path = inst:GetAttribute("MXParent")
	local parent: Instance? = game
	for _, seg in string.split(path or "", ".") do
		parent = parent and parent:FindFirstChild(seg)
	end
	if not parent then
		return "lost"
	end
	if inst:IsA("BasePart") then
		for _, o in parent:GetChildren() do
			if o ~= inst and o:IsA("BasePart") and o.Name == inst.Name and (o.Position - inst.Position).Magnitude < 0.05 and (o.Size - inst.Size).Magnitude < 0.05 then
				return "duplicate"
			end
		end
	end
	inst:SetAttribute("MXParent", nil)
	inst:SetAttribute("RoadFix", nil)
	inst:SetAttribute("RoadFixKey", nil)
	inst.Parent = parent
	return "back"
end
local function setFix(inst: Instance, what: string, key: string)
	inst:SetAttribute("RoadFix", what)
	inst:SetAttribute("RoadFixKey", key)
end
local ROADP = { Material = Enum.Material.Concrete, MaterialVariant = "DP Road Wet", Color = Color3.fromRGB(82, 82, 84), CastShadow = false }

-- road surfaces (decks, slip pieces, aprons, my paving): a ray down; the hit's height or nil
local floorParams = RaycastParams.new()
floorParams.FilterType = Enum.RaycastFilterType.Include
floorParams.FilterDescendantsInstances = { roads, map:FindFirstChild("MXLand") or roads }
floorParams.RespectCanCollide = true
local function floorAt(x: number, z: number, y: number, win: number?): (number?, Instance?)
	local w = win or 1.6
	local r = workspace:Raycast(V3(x, y + w + 1, z), V3(0, -(2 * w + 1), 0), floorParams)
	if r and r.Normal.Y > 0.6 and math.abs(r.Position.Y - y) <= w then
		return r.Position.Y, r.Instance
	end
	return nil, nil
end
local terrParams = RaycastParams.new()
terrParams.FilterType = Enum.RaycastFilterType.Include
terrParams.FilterDescendantsInstances = { workspace.Terrain }
terrParams.IgnoreWater = true
local function terrainAt(x: number, z: number, from: number): number?
	local r = workspace:Raycast(V3(x, from + 40, z), V3(0, -140, 0), terrParams)
	return if r then r.Position.Y else nil
end

---------------------------------------------------------------------------------------------------------------------
-- MOUTHS: the staged slip builder, open
---------------------------------------------------------------------------------------------------------------------
local function slipBuilder(open: boolean, dry: boolean): string
	local path = opt.slipPath or "%5Bupdate%202%20tree/map-expansion/fixes/stage_sliproads/sliproads.lua"
	local src = HttpService:GetAsync(C.ROOT .. path, true)
	local f, err = loadstring((string.gsub(src, "\r", "")), "=sliproads(F2)")
	assert(f, err)
	local was = { _G.SlipOpenMouths, _G.SlipDryRun, _G.SlipRevertOnly }
	_G.SlipOpenMouths, _G.SlipDryRun, _G.SlipRevertOnly = open, dry or nil, nil
	local ok, res = pcall(f)
	_G.SlipOpenMouths, _G.SlipDryRun, _G.SlipRevertOnly = was[1], was[2], was[3]
	assert(ok, res)
	return tostring(res)
end
local function nosesStanding(): number
	local n = 0
	local f = roads:FindFirstChild("SlipRoads")
	for _, d in (if f then f:GetChildren() else {}) do
		if d.Name == "SlipNose" then
			n += 1
		end
	end
	return n
end

---------------------------------------------------------------------------------------------------------------------
-- FLOORS: the corners and the mouth strips
---------------------------------------------------------------------------------------------------------------------
-- where the road's deck starts past the highway's edge (along its middle), or nil when it starts at or inside it
local function roadStart(side: any): number?
	local J, _, _, hw = GEO.frame(RN, side)
	local out = unit(flat(N[side.street] - J))
	local H = J.Y + TOP
	for t = hw + 0.05, hw + 4, 0.25 do
		local p = J + out * t
		local y, inst = floorAt(p.X, p.Z, H, 0.4)
		if y and inst and inst:GetAttribute("RoadFix") == nil then
			return if t > hw + 0.1 then t else nil
		end
	end
	return nil -- (no deck within 4 of the edge: nothing to join)
end
-- does the slip lane in the place lie where the road data puts it beside corner c? (its near edge, segment by segment:
-- 0.3 into the corner no slip piece, 0.3 across the edge a slip piece) -> the number of segments that disagree
local slipParams = RaycastParams.new()
slipParams.FilterType = Enum.RaycastFilterType.Include
slipParams.RespectCanCollide = true
-- (2026-11-23, after the place's first "apply all": the slip builder destroys Map.Roads.SlipRoads and makes it anew
-- (L.folder(.., true)), so a filter taken when this file loaded points at the old, destroyed folder and no ray hits a
-- lane: every corner then looked "not where the road data puts it" and "floors" laid nothing. The filter is taken
-- again whenever a step reads the lanes.)
local function refreshSlipParams()
	slipParams.FilterDescendantsInstances = { roads:FindFirstChild("SlipRoads") or roads }
end
refreshSlipParams()
local function slipAt(q: Vector3, H: number): boolean
	local r = workspace:Raycast(V3(q.X, H + 2, q.Z), V3(0, -4, 0), slipParams)
	return r ~= nil and r.Instance.Name == "SlipRoad"
end
-- after the slip builder laid its lanes anew in this same run: wait until rays see them (parts made earlier in one
-- script step can be missed by spatial queries until the engine has stepped): true when a ray down onto each of up to
-- eight lane pieces hits a lane, false after `limit` seconds
local function waitForSlips(limit: number): boolean
	refreshSlipParams()
	local f = roads:FindFirstChild("SlipRoads")
	local probes = {}
	for _, d in (if f then f:GetChildren() else {}) do
		if d:IsA("BasePart") and d.Name == "SlipRoad" then
			table.insert(probes, d)
			if #probes >= 8 then
				break
			end
		end
	end
	if #probes == 0 then
		return true
	end
	for _ = 1, math.max(1, math.ceil(limit / 0.25)) do
		local all = true
		for _, p in probes do
			local top = (p.CFrame * CFrame.new(0, p.Size.Y / 2, 0)).Position
			local r = workspace:Raycast(top + V3(0, 2, 0), V3(0, -4, 0), slipParams)
			if not (r and r.Instance.Name == "SlipRoad") then
				all = false
				break
			end
		end
		if all then
			return true
		end
		task.wait(0.25)
	end
	return false
end
local function disagree(c: any, H: number): (number, number)
	local bad, n = 0, 0
	local P = c.poly
	for k = 1, #P - 2 do
		local a, b = P[k], P[k + 1]
		if (b - a).Magnitude < 1 then
			continue
		end
		n += 1
		local m = (a + b) / 2
		local nn = leftOf(unit(b - a))
		if (c.apex - m):Dot(nn) < 0 then
			nn = -nn -- (toward the corner's inside)
		end
		if slipAt(m + nn * 0.3, H) or not slipAt(m - nn * 0.3, H) then
			bad += 1
		end
	end
	return bad, n
end
local function planFloors(): ({ any }, { string }, boolean)
	local plan, notes = {}, {}
	refreshSlipParams()
	local tested, rejected = 0, 0
	for _, side in RN.slipSides() do
		local key = side.node .. "|" .. side.street
		local corners, err = GEO.corners(RN, side)
		if err then
			table.insert(notes, key .. ": " .. err)
		end
		local H = N[side.node].Y + TOP
		for _, c in corners do
			if c.err then
				table.insert(notes, ("%s %s: %s"):format(key, c.kind, c.err))
			elseif c.area > 1 then
				local bad, n = disagree(c, H)
				tested += 1
				if bad > 0 and bad * 2 >= n then
					rejected += 1
					-- (the slip pieces there were laid from other curves: e.g. the nine joins whose road is a highway-kind stub,
					-- whose ramps' road ends the four-lane change moved 4 studs; the slip builder ("mouths") lays them anew)
					table.insert(notes, ("%s %s: the slip lane in the place is not where the road data puts it (%d of %d edge segments): left; run \"mouths\" (the slip builder) first"):format(key, c.kind, bad, n))
				else
					table.insert(plan, { key = key, kind = c.kind, poly = c.poly, apex = c.apex, top = c.top })
				end
			end
		end
		local t0 = roadStart(side)
		if t0 then
			local J, _, _, hw, rw = GEO.frame(RN, side)
			local out = unit(flat(N[side.street] - J))
			table.insert(plan, { key = key, kind = "strip", J = J, out = out, t0 = hw - 0.5, t1 = t0 + 0.5, rw = rw, top = J.Y + TOP - GEO.FLOOR_DROP })
		end
	end
	-- (most corners "not where the road data puts them" means the rays do not see the lanes, not that the lanes moved:
	-- lay nothing and say so, never a silent empty run)
	if tested > 0 and rejected * 2 > tested then
		return {}, { ("STOPPED: the rays see no slip lane at %d of %d corners (they do not see the lanes yet): nothing laid or deleted; run \"apply\" \"floors\" again on its own"):format(rejected, tested) }, true
	end
	return plan, notes, false
end
local function layFloors(plan: { any }): (number, number)
	local f = fixRoot("Floors")
	f:ClearAllChildren()
	local parts, terr = 0, 0
	for _, pl in plan do
		if pl.kind == "strip" then
			local mid = pl.J + pl.out * ((pl.t0 + pl.t1) / 2)
			local cf = CFrame.lookAt(V3(mid.X, pl.top - 0.6, mid.Z), V3(mid.X, pl.top - 0.6, mid.Z) + pl.out)
			local p = L.part(C.with(ROADP, { Name = "RoadFixFloor", Size = V3(pl.rw * 2, 1.2, pl.t1 - pl.t0), CFrame = cf, Parent = f }))
			setFix(p, "floors", pl.key)
			parts += 1
		else
			local apex = pl.apex
			for k = 1, #pl.poly - 2 do
				local a, b = pl.poly[k], pl.poly[k + 1]
				local lo = math.huge
				for _, q in { apex, a, b, (apex + a + b) / 3 } do
					local g = terrainAt(q.X, q.Z, pl.top)
					if g then
						lo = math.min(lo, g)
						if g > pl.top - 0.05 then
							terr += 1
						end
					end
				end
				local thick = if lo < math.huge then math.clamp(pl.top - lo + 0.6, 1.2, 8) else 2
				local A, B, Cc = V3(apex.X, pl.top, apex.Z), V3(a.X, pl.top, a.Z), V3(b.X, pl.top, b.Z)
				for _, w in L.triangle(A, B, Cc, thick, C.with(ROADP, { Name = "RoadFixFloor", Parent = f })) do
					setFix(w, "floors", pl.key)
					parts += 1
					breathe()
				end
			end
		end
	end
	return parts, terr
end

---------------------------------------------------------------------------------------------------------------------
-- ENDS: every barrier line but the slip joins'
---------------------------------------------------------------------------------------------------------------------
local BARRIER_NAMES = { Barrier = true, FlyBarrier = true, SoundWall = true, EndWall = true }
-- the road folders the contract's dump holds barriers of (fixes/dump_junctions.json: Map.Roads.City2, the MX regions'
-- folders, Flyovers, Bayline, SouthLink, Bridge); any other folder of Map.Roads (the old map's own roads) only with
-- opt.allRoads = true
local END_SCOPE = { City2 = true, Flyovers = true, Bayline = true, SouthLink = true, Bridge = true }
local function inEndScope(p: Instance): boolean
	if opt.allRoads then
		return true
	end
	local top = p
	while top.Parent and top.Parent ~= roads do
		top = top.Parent
	end
	return END_SCOPE[top.Name] == true or string.sub(top.Name, 1, 2) == "MX"
end
local function isBarrierPart(p: Instance): boolean
	if not p:IsA("BasePart") or not p.CanCollide or p:GetAttribute("RoadFix") ~= nil or CS:HasTag(p, SLIP_TAG) then
		return false
	end
	if p.Size.Z < p.Size.X or p.Size.Z < 2 then
		return false
	end
	if p:IsDescendantOf(roads) then
		return (BARRIER_NAMES[p.Name] == true or p.MaterialVariant == "DP Barrier") and inEndScope(p)
	end
	-- the bays', stops' and road stunts' own barriers
	local land = map:FindFirstChild("MXLand")
	if land and p:IsDescendantOf(land) and p.Name == "Barrier" then
		for _, pre in { "StuntBays", "Stops", "RoadStunts" } do
			local top = p
			while top.Parent and top.Parent ~= land do
				top = top.Parent
			end
			if string.sub(top.Name, 1, #pre) == pre then
				return true
			end
		end
	end
	return false
end
local function newLand(p: Instance): boolean
	local land = map:FindFirstChild("MXLand")
	if land and p:IsDescendantOf(land) then
		return true
	end
	for _, r in roads:GetChildren() do
		if p:IsDescendantOf(r) and (string.sub(r.Name, 1, 2) == "MX" or r.Name == "City2") then
			return true
		end
	end
	return false
end
-- the slip joins' zones (their interior's box + 40): their barrier ends are the slip builder's
local slipZones = {}
for _, side in RN.slipSides() do
	local poly = GEO.interior(RN, side)
	if poly then
		local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
		for _, p in poly do
			x0, x1, z0, z1 = math.min(x0, p.X), math.max(x1, p.X), math.min(z0, p.Z), math.max(z1, p.Z)
		end
		table.insert(slipZones, { x0 = x0 - 40, x1 = x1 + 40, z0 = z0 - 40, z1 = z1 + 40, y = N[side.node].Y })
	end
end
local function inSlipZone(p: Vector3): boolean
	for _, z in slipZones do
		if p.X >= z.x0 and p.X <= z.x1 and p.Z >= z.z0 and p.Z <= z.z1 and math.abs(p.Y - z.y) < 14 then
			return true
		end
	end
	return false
end
-- the side of piece p (+1 / -1 along its RightVector) its traffic is on: its chain's centre line, else a road
-- surface 3 off it (0: can't tell)
local chainNodes = {}
for _, ch in RN.Chains do
	chainNodes[ch.name] = ch.nodes
end
local function trafficSign(p: BasePart): number
	local right = flat(p.CFrame.RightVector)
	if right.Magnitude < 0.5 then
		return 0
	end
	right = right.Unit
	local nodes = p.Parent and chainNodes[(p.Parent :: Instance).Name]
	if nodes then
		local best, bestD = nil, math.huge
		local q = flat(p.Position)
		for i = 1, #nodes - 1 do
			local a, b = N[nodes[i]], N[nodes[i + 1]]
			if a and b then
				local ab = flat(b - a)
				local l2 = ab:Dot(ab)
				local t = if l2 > 1e-9 then math.clamp((q - flat(a)):Dot(ab) / l2, 0, 1) else 0
				local c = flat(a) + ab * t
				local d = (c - q).Magnitude
				if d < bestD then
					best, bestD = c, d
				end
			end
		end
		if best and bestD < 200 and bestD > 0.5 then
			return if (best - q):Dot(right) > 0 then 1 else -1
		end
	end
	local foot = (p.CFrame * CFrame.new(0, -p.Size.Y / 2, 0)).Position.Y + 1
	local hit = {}
	for _, s in { 1, -1 } do
		local q = p.Position + right * s * (p.Size.X / 2 + 3)
		hit[s] = floorAt(q.X, q.Z, foot) ~= nil
	end
	if hit[1] and not hit[-1] then
		return 1
	elseif hit[-1] and not hit[1] then
		return -1
	end
	return 0
end
local exposeParams = RaycastParams.new()
exposeParams.FilterType = Enum.RaycastFilterType.Include
exposeParams.FilterDescendantsInstances = { map }
exposeParams.RespectCanCollide = true
-- how far (studs, from its inner face) the end face of p at local z zEnd is met by a car coming along the line toward
-- it: rays from `ahead` studs in front of the face, at 0.15 .. 1.6 in from the inner face and 0.6 .. 2.6 over the deck,
-- back toward it; a ray whose start lies inside one of `others` (the line goes on there) or that meets anything else
-- first is covered; 0 = no ray meets the end face
local function exposure(p: BasePart, zEnd: number, ts: number, ahead: number, others: { BasePart }): number
	local depth = 0
	local dirL = if zEnd > 0 then V3(0, 0, 1) else V3(0, 0, -1) -- (local: out of the end face)
	local bottom = -p.Size.Y / 2
	local outW = p.CFrame:VectorToWorldSpace(dirL)
	for _, w in { 0.15, 0.4, 0.8, 1.2, 1.6 } do
		if w > p.Size.X - 0.1 then
			continue
		end
		local x = ts * (p.Size.X / 2 - w)
		for _, h in { 1.6, 2.6, 3.6 } do
			if h > p.Size.Y - 0.1 then
				continue
			end
			local o = p.CFrame * V3(x, bottom + h, zEnd + dirL.Z * ahead)
			local covered = false
			for _, q in others do
				local lq = q.CFrame:PointToObjectSpace(o)
				if math.abs(lq.X) <= q.Size.X / 2 and math.abs(lq.Y) <= q.Size.Y / 2 and math.abs(lq.Z) <= q.Size.Z / 2 then
					covered = true
					break
				end
			end
			if not covered then
				local r = workspace:Raycast(o, -outW * (ahead + 0.5), exposeParams)
				if r and r.Instance == p and r.Normal:Dot(outW) > 0.7 then
					depth = math.max(depth, w)
				end
			end
		end
	end
	return depth
end
-- the local inner-face line of a flare (p's frame: x across, z along) -> its world CFrame and size
local function flareBox(p: BasePart, a: Vector3, b: Vector3, ts: number): (CFrame, Vector3)
	local l = b - a
	local len = l.Magnitude
	local u = l / len
	local m = V3(-u.Z, 0, u.X)
	if m.X * -ts < 0 then
		m = -m
	end
	local c = (a + b) / 2 + m * (p.Size.X / 2)
	return p.CFrame * CFrame.lookAt(c, c + u, UP), V3(p.Size.X, p.Size.Y, len + 0.1)
end
-- THE CORNER WHERE TWO BARRIER LINES END IN EACH OTHER (2026-11-23, after the place's first apply: a highway's edge
-- barrier ending where a bay's or stop's slanted taper barrier starts, each end inside the other piece). Their square
-- ends leave a small notch on the traffic side: a sliver of the one's end face (0.15 .. 0.45 wide) standing proud of the
-- other's face. Flaring the road's piece there pulled it out from under the slanted piece's end, which then stood free
-- and blunt, facing the traffic that followed the flare. Instead the notch is filled: a three-sided prism (two wedges)
-- whose new face runs from p's inner end corner A to q's end corner B outside p, the third corner C where the two end
-- faces' lines cross; the two inner sides 0.03 inside the pieces, the top 0.02 under p's (no face in one plane).
-- -> the triangle's three points at the top, the prism's height; nil when q's end is not inside p near this end or there
-- is no notch worth filling
local function cornerFill(p: BasePart, zEnd: number, ts: number, q: BasePart): ({ Vector3 }?, number)
	local E = (p.CFrame * CFrame.new(0, 0, zEnd)).Position
	local function insideP(v: Vector3, pad: number): boolean
		local l = p.CFrame:PointToObjectSpace(v)
		return math.abs(l.X) <= p.Size.X / 2 + pad and math.abs(l.Y) <= p.Size.Y / 2 + 0.5 and math.abs(l.Z) <= p.Size.Z / 2 + pad
	end
	local qEnd, qOut = nil, nil
	for _, z in { -q.Size.Z / 2, q.Size.Z / 2 } do
		local Eq = (q.CFrame * CFrame.new(0, 0, z)).Position
		if insideP(Eq, 0.1) and flat(Eq - E).Magnitude < p.Size.X + q.Size.X then
			qEnd, qOut = Eq, flat(q.CFrame:VectorToWorldSpace(V3(0, 0, if z > 0 then 1 else -1)))
		end
	end
	if not qEnd or qOut.Magnitude < 0.5 then
		return nil, 0
	end
	qOut = qOut.Unit
	local pr, qr = flat(p.CFrame.RightVector), flat(q.CFrame.RightVector)
	if pr.Magnitude < 0.5 or qr.Magnitude < 0.5 then
		return nil, 0
	end
	pr, qr = pr.Unit, qr.Unit
	local pOut = unit(flat(p.CFrame:VectorToWorldSpace(V3(0, 0, if zEnd > 0 then 1 else -1))))
	local A = flat(E) + pr * (ts * p.Size.X / 2) -- (p's inner end corner, flat)
	local c1, c2 = flat(qEnd) + qr * (q.Size.X / 2), flat(qEnd) - qr * (q.Size.X / 2)
	local y = E.Y
	local in1, in2 = insideP(V3(c1.X, y, c1.Z), 0.01), insideP(V3(c2.X, y, c2.Z), 0.01)
	local B
	if in1 and not in2 then
		B = c2
	elseif in2 and not in1 then
		B = c1
	else
		return nil, 0
	end
	if (B - flat(E)):Dot(pr * ts) <= 0 then
		return nil, 0 -- (q's free corner on p's far side: no notch on the traffic side)
	end
	-- C: p's end face line (through E along pr) meets q's end face line (through qEnd along qr)
	local cr = cross2(pr, qr)
	if math.abs(cr) < 0.05 then
		return nil, 0
	end
	local t = cross2(flat(qEnd) - flat(E), qr) / cr
	if math.abs(t) > p.Size.X / 2 + 0.05 then
		return nil, 0
	end
	local Cc = flat(E) + pr * t
	if math.abs((Cc - flat(qEnd)):Dot(qr)) > q.Size.X / 2 + 0.05 then
		return nil, 0
	end
	if math.abs(cross2(B - A, Cc - A)) / 2 < 0.02 then
		return nil, 0 -- (no notch worth a part)
	end
	-- the two sides along the end faces 0.03 into the pieces
	A -= pOut * 0.03
	B -= qOut * 0.03
	Cc -= (pOut + qOut) * 0.03
	local top = (p.CFrame * CFrame.new(0, p.Size.Y / 2, zEnd)).Position.Y - 0.02
	return { V3(A.X, top, A.Z), V3(B.X, top, B.Z), V3(Cc.X, top, Cc.Z) }, p.Size.Y - 0.04
end
-- a straight piece of p's section between two world points on its centre line
local function between(p: BasePart, a: Vector3, b: Vector3, extend: number): (CFrame, Vector3)
	local d = b - a
	local len = d.Magnitude
	local c = (a + b) / 2
	return CFrame.lookAt(c, c + d / len, p.CFrame.UpVector), V3(p.Size.X, p.Size.Y, len + extend)
end
local function planEnds(): ({ any }, any)
	local stats = { pieces = 0, ends = 0, slip = 0, held = 0, closed = 0, covered = 0, unclear = 0, short = 0, gap = 0, flare = 0, shift = 0, step = 0, old = 0, outScope = 0, slipLengths = 0, cornerGap = 0, mineHeld = 0, fill = 0, turn = 0, guarded = 0, notes = {} }
	local list = {}
	local holdOnly = {} -- (barriers not judged here: they still hold the ends of the judged ones they meet)
	for _, d in map:GetDescendants() do
		if isBarrierPart(d) then
			if opt.newOnly and not newLand(d) then
				stats.old += 1
				table.insert(holdOnly, d)
			else
				table.insert(list, d)
			end
		elseif d:IsA("BasePart") and d.CanCollide and d:IsDescendantOf(roads) and d:GetAttribute("RoadFix") == nil
			and not CS:HasTag(d, SLIP_TAG) and d.Size.Z >= d.Size.X and d.Size.Z >= 2
			and (BARRIER_NAMES[d.Name] == true or d.MaterialVariant == "DP Barrier") then
			-- a barrier of a road folder out of the dump's scope (END_SCOPE; opt.allRoads judges them too)
			stats.outScope += 1
			table.insert(holdOnly, d)
		end
	end
	-- my own pieces of an earlier run (the check's, a re-run's dry): they hold ends and meet the gap rays like any
	-- barrier; the trimmed copies are the lines themselves and are judged; a flare, taper, gap piece or shifted piece
	-- is not judged along its own axis (a flare's end is turned away from the line it ends: judged by that line's rays)
	local mine = {}
	do
		local rf = roads:FindFirstChild("RoadFixes")
		local fe = rf and rf:FindFirstChild("Ends")
		for _, q in (if fe then fe:GetDescendants() else {}) do
			if q:IsA("BasePart") then
				table.insert(mine, q)
				if q:GetAttribute("RoadFixKind") == "copy" then
					table.insert(list, q)
				end
			end
		end
	end
	stats.pieces = #list
	stats.mine = #mine
	local gapTargets = table.clone(list)
	for _, q in mine do
		if q:GetAttribute("RoadFixKind") ~= "copy" then
			table.insert(gapTargets, q)
		end
	end
	for _, q in holdOnly do
		table.insert(gapTargets, q)
	end
	-- the slip builder's own lengths at a join (its trimmed copies of a highway's barrier and their flares, tagged
	-- SLIP_TAG; the dump has them as plain barrier rows): they hold the ends of the pieces they meet and meet the gap
	-- rays; their own ends are the slip builder's (not judged here)
	for _, q in CS:GetTagged(SLIP_TAG) do
		if q:IsA("BasePart") and q.CanCollide and q:IsDescendantOf(roads) and q.Size.Z >= q.Size.X and q.Size.Z >= 2
			and (BARRIER_NAMES[q.Name] == true or q.MaterialVariant == "DP Barrier") then
			table.insert(gapTargets, q)
			stats.slipLengths += 1
		end
	end
	local gapParams = RaycastParams.new()
	gapParams.FilterType = Enum.RaycastFilterType.Include
	gapParams.FilterDescendantsInstances = gapTargets
	-- hash by 32-stud cells of points every 16 studs along each piece (a long piece's middle holds ends too)
	local grid = {}
	local function key(p: Vector3): string
		return math.floor(p.X / 32) .. "," .. math.floor(p.Z / 32)
	end
	for _, p in gapTargets do
		local n = math.max(1, math.ceil(p.Size.Z / 16))
		for k = 0, n do
			local z = -p.Size.Z / 2 + p.Size.Z * k / n
			local kk = key((p.CFrame * CFrame.new(0, 0, z)).Position)
			grid[kk] = grid[kk] or {}
			grid[kk][p] = true
		end
	end
	local function near(q: Vector3): { BasePart }
		local out = {}
		for dx = -1, 1 do
			for dz = -1, 1 do
				local k = (math.floor(q.X / 32) + dx) .. "," .. (math.floor(q.Z / 32) + dz)
				for p in grid[k] or {} do
					out[p] = true
				end
			end
		end
		local l = {}
		for p in out do
			table.insert(l, p)
		end
		return l
	end
	local function inside(p: BasePart, q: Vector3, pad: number): boolean
		local lq = p.CFrame:PointToObjectSpace(q)
		return math.abs(lq.X) <= p.Size.X / 2 + pad and math.abs(lq.Y) <= p.Size.Y / 2 + pad and math.abs(lq.Z) <= p.Size.Z / 2 + pad
	end
	local plans = {}
	-- (an end closed by a gap piece: keyed by the PART and the end's sign: sibling pieces share a full name)
	local claimed: { [BasePart]: { [number]: boolean } } = {}
	local function claim(p: BasePart, s: number)
		claimed[p] = claimed[p] or {}
		claimed[p][s] = true
	end
	local function isClaimed(p: BasePart, s: number): boolean
		return claimed[p] ~= nil and claimed[p][s] == true
	end
	-- a piece's name for the report and its RoadFixKey (unique: the full name and where it stands)
	local function pkey(p: BasePart): string
		return ("%s@%.1f,%.1f,%.1f"):format(p:GetFullName(), p.Position.X, p.Position.Y, p.Position.Z)
	end
	-- (a flare moves an end's last FLARE_LEN away from the traffic: another barrier ending inside that stretch would be
	-- uncovered and stand blunt in front of it (what the first applies did at the bays' taper corners): the first such
	-- piece, or nil; a joint's partner at this piece's OTHER end does not count)
	local function endInside(p: BasePart, zEnd: number, others: { BasePart }): BasePart?
		for _, q in others do
			for _, z in { -q.Size.Z / 2, q.Size.Z / 2 } do
				local l = p.CFrame:PointToObjectSpace((q.CFrame * CFrame.new(0, 0, z)).Position)
				if math.abs(l.X) <= p.Size.X / 2 + 0.1 and math.abs(l.Y) <= p.Size.Y / 2 + 0.5 and math.abs(l.Z) <= p.Size.Z / 2 + 0.1
					and math.abs(l.Z - zEnd) <= GEO.FLARE_LEN + 1 and math.abs(l.Z + zEnd) > 1.5 then
					return q
				end
			end
		end
		return nil
	end
	local trimmed = {} -- piece -> { lo = plan?, hi = plan? }
	-- CORNER GAPS first: two free ends (inside no other barrier) of two lines meeting at 20 degrees or more, under
	-- GAP_MAX apart, each on the other's traffic side (the inside of the corner), with floor 2 studs in from the gap's
	-- middle: one piece across the corner, its traffic face from the one's inner end corner to the other's (flaring
	-- those two ends would turn them away from each other and open the corner wider). Two lines PARTING (a gore: each
	-- end on the other's far side) are not paired: their flares turn toward each other.
	local freeEnds = {}
	for _, p in list do
		local ts0 = nil
		for _, zEnd in { -p.Size.Z / 2, p.Size.Z / 2 } do
			local E = (p.CFrame * CFrame.new(0, 0, zEnd)).Position
			if inSlipZone(E) then
				continue
			end
			local held = false
			for _, q in near(E) do
				if q ~= p and inside(q, E, 0.1) then
					held = true
					break
				end
			end
			if held then
				continue
			end
			ts0 = ts0 or trafficSign(p)
			local flatRight = flat(p.CFrame.RightVector)
			if ts0 == 0 or flatRight.Magnitude < 0.5 then
				continue
			end
			local s = if zEnd > 0 then 1 else -1
			table.insert(freeEnds, { p = p, s = s, E = E, nT = flatRight.Unit * ts0, key = pkey(p) .. (if s > 0 then "+" else "-") })
		end
		breathe()
	end
	local feGrid = {}
	for _, f in freeEnds do
		local k = key(f.E)
		feGrid[k] = feGrid[k] or {}
		table.insert(feGrid[k], f)
	end
	for _, f1 in freeEnds do
		if isClaimed(f1.p, f1.s) then
			continue
		end
		local best, bestD = nil, GEO.GAP_MAX
		local look1 = flat(f1.p.CFrame.LookVector)
		for dx = -1, 1 do
			for dz = -1, 1 do
				for _, f2 in feGrid[(math.floor(f1.E.X / 32) + dx) .. "," .. (math.floor(f1.E.Z / 32) + dz)] or {} do
					local look2 = flat(f2.p.CFrame.LookVector)
					local d = flat(f2.E - f1.E).Magnitude
					if f2.p ~= f1.p and not isClaimed(f2.p, f2.s) and d < bestD and math.abs(f2.E.Y - f1.E.Y) < 3
						and look1.Magnitude > 0.5 and look2.Magnitude > 0.5
						and math.abs(look1.Unit:Dot(look2.Unit)) < math.cos(math.rad(20))
						and f1.nT:Dot(f2.E - f1.E) > -0.5 and f2.nT:Dot(f1.E - f2.E) > -0.5 then
						local inward = f1.nT + f2.nT
						if inward.Magnitude > 0.3 then
							local m = (f1.E + f2.E) / 2 + inward.Unit * 2
							local deck = (f1.p.CFrame * CFrame.new(0, -f1.p.Size.Y / 2, 0)).Position.Y + 1
							if floorAt(m.X, m.Z, deck) then
								best, bestD = f2, d
							end
						end
					end
				end
			end
		end
		if best then
			local p, q = f1.p, best.p
			local A = f1.E + f1.nT * (p.Size.X / 2) -- (the inner end corners, at each end face's middle height)
			local B = best.E + best.nT * (q.Size.X / 2)
			local ab = flat(B - A)
			if ab.Magnitude > 0.05 then
				local u = ab.Unit
				local away = V3(-u.Z, 0, u.X)
				if away:Dot(f1.nT + best.nT) > 0 then
					away = -away
				end
				local T = p.Size.X
				local c = (A + B) / 2 + away * (T / 2)
				c = V3(c.X, (f1.E.Y + best.E.Y) / 2, c.Z)
				-- (0.04 thinner and lower than the line: its face 0.02 behind the corners, never in one plane with
				-- either line's; T / 2 + 0.1 past each corner, so both old ends lie inside it)
				local size = V3(T - 0.04, p.Size.Y - 0.04, ab.Magnitude + T + 0.2)
				table.insert(plans, { kind = "gap", key = f1.key, src = p, cf = CFrame.lookAt(c, c + u, p.CFrame.UpVector), size = size, at = f1.E, len = bestD, corner = best.key })
				stats.gap += 1
				stats.cornerGap += 1
				claim(f1.p, f1.s)
				claim(best.p, best.s)
			end
		end
		breathe()
	end
	for i, p in list do
		local ts = nil
		for _, zEnd in { -p.Size.Z / 2, p.Size.Z / 2 } do
			stats.ends += 1
			local E = (p.CFrame * CFrame.new(0, 0, zEnd)).Position
			local dOut = p.CFrame:VectorToWorldSpace(V3(0, 0, if zEnd > 0 then 1 else -1))
			local endKey = pkey(p) .. (if zEnd > 0 then "+" else "-")
			if isClaimed(p, if zEnd > 0 then 1 else -1) then
				continue
			end
			if inSlipZone(E) then
				stats.slip += 1
				continue
			end
			ts = ts or trafficSign(p)
			local deck = (p.CFrame * CFrame.new(0, -p.Size.Y / 2, 0)).Position.Y + 1
			-- held: inside another barrier's box (a joint): a step is a joint whose end face stands out toward the traffic
			local holder, mineHolder = nil, nil
			for _, q in near(E) do
				if q ~= p and inside(q, E, 0.1) then
					holder = holder or q
					if q:GetAttribute("RoadFix") ~= nil and q:GetAttribute("RoadFixKind") ~= "copy" then
						mineHolder = q
					end
				end
			end
			if mineHolder then
				-- (closed by my own piece of an earlier run: a gap piece, a taper or a flare: the check's case)
				stats.held += 1
				stats.mineHeld += 1
				continue
			end
			if ts == 0 then
				stats.unclear += 1
				continue
			end
			local nT = flat(p.CFrame.RightVector).Unit * ts -- (toward the traffic)
			local front = false
			for _, ahead in { 4, 8 } do
				local q = E + dOut * ahead + nT * (p.Size.X / 2 - 0.5)
				if floorAt(q.X, q.Z, deck) then
					front = true
				end
			end
			local others = {}
			for _, q in near(E) do
				if q ~= p then
					table.insert(others, q)
				end
			end
			if holder then
				stats.held += 1
				if not front then
					continue
				end
				local collinear = math.abs(p.CFrame.LookVector:Dot(holder.CFrame.LookVector)) > math.cos(math.rad(20))
				local depth = exposure(p, zEnd, ts, 3, others)
				if collinear then
					-- a step in one line: a taper on the traffic side, from the line 8 x depth ahead to this end's corner
					if depth > GEO.STEP_MAX then
						local inner = E + nT * (p.Size.X / 2)
						local start = inner + dOut * (8 * depth) - nT * depth
						local cf, size = between(p, start - nT * (p.Size.X / 2), inner - nT * (p.Size.X / 2), 0.1)
						table.insert(plans, { kind = "step", key = endKey, src = p, cf = cf, size = size, at = E, depth = depth })
						stats.step += 1
					end
				elseif depth > 0.05 then
					-- a corner whose end face stands out toward the traffic. When the holder's own end lies inside this piece
					-- (two lines ending in each other: a highway's edge barrier and a bay's or stop's slanted taper barrier),
					-- the notch between the two square ends is FILLED (cornerFill): no end of either is moved, so neither is
					-- uncovered. Else (this end inside the side of a line that goes on) the road's own piece is flared as a
					-- free end; a bay's, stop's or stunt's own piece is never flared (that would open the corner).
					local tri, h = cornerFill(p, zEnd, ts, holder)
					if tri then
						table.insert(plans, { kind = "fill", key = endKey, src = p, tri = tri, height = h, at = E, depth = depth })
						stats.fill += 1
						for _, z in { -holder.Size.Z / 2, holder.Size.Z / 2 } do
							if inside(p, (holder.CFrame * CFrame.new(0, 0, z)).Position, 0.1) then
								claim(holder, if z > 0 then 1 else -1) -- (the other side of the same notch)
							end
						end
					elseif (if p:GetAttribute("RoadFix") then p:GetAttribute("RoadFixRoad") == true else p:IsDescendantOf(roads)) then
						local inner = endInside(p, zEnd, others)
						if inner then
							stats.guarded += 1
							table.insert(stats.notes, ("left: %s: %s ends inside its last %d studs (a flare would uncover that end)"):format(endKey, inner:GetFullName(), GEO.FLARE_LEN))
						else
							trimmed[p] = trimmed[p] or { ts = ts }
							trimmed[p][if zEnd > 0 then "hi" else "lo"] = { E = E, depth = depth, key = endKey, corner = true }
						end
					end
				end
				continue
			end
			-- a gap: along its own line within GAP_MAX another barrier (its end or its side), with floor in front of the gap
			-- on the traffic side (a car hugging the wall reaches it): closed by a piece from this end to it (a real opening
			-- is 20 and more; under 14 a car only wedges in)
			local gapTo = nil
			for _, w in { 0, p.Size.X / 2 - 0.2 } do
				local o = E + nT * w + dOut * 0.05
				local r = workspace:Raycast(o, dOut * GEO.GAP_MAX, gapParams)
				if r and r.Instance ~= p and r.Distance > 0.25 then
					gapTo = { F = r.Position - nT * w, q = r.Instance, dist = r.Distance + 0.05, normal = r.Normal }
					break
				end
			end
			if gapTo then
				local m = E + dOut * (gapTo.dist / 2) + nT * (p.Size.X / 2 + 2)
				if not floorAt(m.X, m.Z, deck) then
					gapTo = nil
				end
			end
			if gapTo then
				-- the piece: p's section 0.04 narrower and lower (no face in one plane with p's or the other's), from 0.1 inside
				-- this end to 0.3 inside the other barrier
				local cf, size = between(p, E, gapTo.F + dOut * 0.2, 0.2)
				size -= V3(0.04, 0.04, 0)
				table.insert(plans, { kind = "gap", key = endKey, src = p, cf = cf, size = size, at = E, len = gapTo.dist })
				stats.gap += 1
				-- (the other piece's end, when this ray met its END face, is closed by the same piece)
				local q = gapTo.q
				if q:IsA("BasePart") then
					local along = gapTo.normal:Dot(q.CFrame.LookVector)
					if math.abs(along) > 0.7 then
						claim(q, if along > 0 then -1 else 1)
					end
				end
				continue
			end
			if not front then
				stats.closed += 1
				continue
			end
			local depth = exposure(p, zEnd, ts, 12, others)
			if depth <= 0.05 then
				stats.covered += 1
				continue
			end
			local inner = endInside(p, zEnd, others)
			if inner then
				stats.guarded += 1
				table.insert(stats.notes, ("left: %s: %s ends inside its last %d studs (a flare would uncover that end)"):format(endKey, inner:GetFullName(), GEO.FLARE_LEN))
				continue
			end
			trimmed[p] = trimmed[p] or { ts = ts }
			trimmed[p][if zEnd > 0 then "hi" else "lo"] = { E = E, depth = depth, key = endKey }
		end
		local _ = i
		breathe()
	end
	-- flares (a piece with both ends to flare and too short: shifted out)
	for p, t in trimmed do
		local len = p.Size.Z
		local ts = t.ts
		local lo, hi = t.lo, t.hi
		local need = (if lo then GEO.FLARE_LEN else 0) + (if hi then GEO.FLARE_LEN else 0) + 2
		local function lp(z: number, x: number): Vector3
			return V3(x, 0, z)
		end
		if len < need then
			if lo and hi then
				table.insert(plans, { kind = "shift", key = pkey(p), src = p, cf = p.CFrame * CFrame.new(-ts * GEO.FLARE_OFF, 0, 0), size = p.Size, at = p.Position })
				stats.shift += 1
			elseif len >= 6 then
				-- (2026-11-23: one end to flare on a piece too short for a 16-stud flare: the WHOLE piece is turned about its
				-- other end's inner corner, its free end FLARE_OFF away from the traffic (1 in 6 at the steepest: a piece of
				-- 12+ studs gives the contract's "turned away over 12+"; under 12, len / 6 away))
				local e = lo or hi
				local zf = if hi then len / 2 else -len / 2
				local inner = ts * p.Size.X / 2
				local off = math.min(GEO.FLARE_OFF, len / 6)
				local a, b = lp(-zf, inner), lp(zf, inner - ts * off)
				-- (0.5 back past the pivot, so the joint at that end stays inside it: its face there 0.07 at most proud)
				local cf, size = flareBox(p, a - unit(b - a) * 0.5, b, ts)
				table.insert(plans, { kind = "flare", key = pkey(p), src = p, pieces = { { kind = "turn", cf = cf, size = size } }, at = e.E, ends = 1 })
				stats.turn += 1
			else
				stats.short += 1
				table.insert(stats.notes, ("left: %s: %.1f long, too short to turn"):format(pkey(p), len))
			end
			continue
		end
		local z0, z1 = -len / 2 + (if lo then GEO.FLARE_LEN else 0), len / 2 - (if hi then GEO.FLARE_LEN else 0)
		local inner = ts * p.Size.X / 2
		local pieces = {}
		table.insert(pieces, { kind = "copy", cf = p.CFrame * CFrame.new(0, 0, (z0 + z1) / 2), size = V3(p.Size.X, p.Size.Y, z1 - z0) })
		if hi then
			local cf, size = flareBox(p, lp(z1, inner), lp(len / 2, inner - ts * GEO.FLARE_OFF), ts)
			table.insert(pieces, { kind = "flare", cf = cf, size = size })
		end
		if lo then
			local cf, size = flareBox(p, lp(z0, inner), lp(-len / 2, inner - ts * GEO.FLARE_OFF), ts)
			table.insert(pieces, { kind = "flare", cf = cf, size = size })
		end
		table.insert(plans, { kind = "flare", key = pkey(p), src = p, pieces = pieces, at = (lo or hi).E, ends = (if lo then 1 else 0) + (if hi then 1 else 0) })
		stats.flare += (if lo then 1 else 0) + (if hi then 1 else 0)
	end
	return plans, stats
end
local function layEnds(plans: { any }, cap: number): (number, number)
	local f = fixRoot("Ends")
	local parts, skipped = 0, 0
	local function lay(src: BasePart, cf: CFrame, size: Vector3, what: string, key: string)
		local c = src:Clone()
		for _, ch in c:GetChildren() do
			ch:Destroy()
		end
		c.Size, c.CFrame = size, cf
		c.CastShadow = false
		c.CanTouch = false
		c.Anchored = true
		for _, t in CS:GetTags(c) do
			CS:RemoveTag(c, t)
		end
		c:SetAttribute("SlipFlare", nil)
		setFix(c, "ends", key)
		c:SetAttribute("RoadFixKind", what)
		c:SetAttribute("RoadFixRoad", src:IsDescendantOf(roads)) -- (a road's own line, not a bay's: the corner rule reads it)
		c:SetAttribute("RoadFixWasLook", src.CFrame.LookVector) -- (the line it belongs to: "check" measures a turn against it)
		c.Parent = f
		parts += 1
		breathe()
	end
	for _, pl in plans do
		local n = if pl.pieces then #pl.pieces elseif pl.kind == "fill" then 2 else 1
		if parts + n > cap then
			skipped += 1
			continue
		end
		if pl.kind == "gap" or pl.kind == "step" then
			lay(pl.src, pl.cf, pl.size, pl.kind, pl.key)
		elseif pl.kind == "fill" then
			-- the notch at a corner where two lines end in each other: a prism of two wedges, the road piece's look
			local src = pl.src :: BasePart
			for _, w in L.triangle(pl.tri[1], pl.tri[2], pl.tri[3], pl.height, {
				Name = src.Name, Material = src.Material, MaterialVariant = src.MaterialVariant, Color = src.Color,
				Transparency = src.Transparency, CastShadow = false, CanCollide = true, Parent = f }) do
				setFix(w, "ends", pl.key)
				w:SetAttribute("RoadFixKind", "fill")
				w:SetAttribute("RoadFixRoad", src:IsDescendantOf(roads))
				parts += 1
				breathe()
			end
		elseif pl.kind == "shift" then
			lay(pl.src, pl.cf, pl.size, "shift", pl.key)
			keepAway(pl.src, "ends", pl.key)
		else
			for _, q in pl.pieces do
				lay(pl.src, q.cf, q.size, q.kind, pl.key)
			end
			keepAway(pl.src, "ends", pl.key)
		end
	end
	return parts, skipped
end

---------------------------------------------------------------------------------------------------------------------
-- PADS
---------------------------------------------------------------------------------------------------------------------
local function piecesModule(): any
	local ms = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Race"):WaitForChild("TrackKit"):WaitForChild("Pieces")
	local ok, fresh = pcall(function()
		local fn = assert(loadstring(ms.Source, "=Pieces"))
		setfenv(fn, setmetatable({ script = ms }, { __index = getfenv(0) }))
		return fn()
	end)
	if ok and type(fresh) == "table" and type(fresh.boost) == "function" then
		return fresh
	end
	return require(ms)
end
local function chevrons(m: Instance): number
	local n = 0
	for _, q in m:GetChildren() do
		if q:IsA("BasePart") and q.Name == "Chevron" then
			n += 1
		end
	end
	return n
end
-- the nearest edge of a chain of `kind` to p: (edge, lateral offset of p right of a -> b, along unit, width)
local function nearestEdge(p: Vector3, kind: string?): (any?, number, Vector3, number)
	local best, bd, lat, dir = nil, math.huge, 0, V3(1, 0, 0)
	for _, e in RN.Edges do
		if kind and e.kind ~= kind then
			continue
		end
		local a, b = N[e.a], N[e.b]
		if math.abs(p.X - a.X) > 400 and math.abs(p.X - b.X) > 400 then
			continue
		end
		local d = GEO.distToSeg(p, a, b)
		if d < bd and math.abs(p.Y - (a.Y + b.Y) / 2) < 12 then
			local u = unit(flat(b - a))
			best, bd, dir = e, d, u
			lat = (flat(p - a)):Dot(unit(u:Cross(UP)))
		end
	end
	return best, lat, dir, if best then best.width else 0
end
-- the plane of the deck under a footprint (centre c, flat along f, right r, half sizes): (top at c, up) or nil
local function deckUnder(c: Vector3, f: Vector3, r: Vector3, hx: number, hz: number, yRef: number): (number?, Vector3?, number, number)
	local pts = {}
	for _, o in { { 0, 0 }, { hx, hz }, { -hx, hz }, { hx, -hz }, { -hx, -hz } } do
		local q = c + r * o[1] + f * o[2]
		local y = floorAt(q.X, q.Z, yRef, 1.2)
		if not y then
			return nil, nil, 0, 0
		end
		table.insert(pts, V3(q.X, y, q.Z))
	end
	-- the plane through the corner hits (least squares on y = a + b x' + c z' in the pad's frame)
	local sx, sz, sy, sxx, szz, sxy, szy = 0, 0, 0, 0, 0, 0, 0
	for _, q in pts do
		local x, z = (q - c):Dot(r), (q - c):Dot(f)
		sx += x
		sz += z
		sy += q.Y
		sxx += x * x
		szz += z * z
		sxy += x * q.Y
		szy += z * q.Y
	end
	local n = #pts
	local b = (sxy - sx * sy / n) / math.max(sxx - sx * sx / n, 1e-6)
	local cc = (szy - sz * sy / n) / math.max(szz - sz * sz / n, 1e-6)
	local a = sy / n
	-- (the plane's height at c; its normal)
	local up = unit(V3(0, 1, 0) - r * b - f * cc)
	local lo, hi = math.huge, -math.huge
	for _, q in pts do
		local x, z = (q - c):Dot(r), (q - c):Dot(f)
		local resid = q.Y - (a + b * x + cc * z)
		lo, hi = math.min(lo, resid), math.max(hi, resid)
	end
	return a, up, lo, hi
end
local PAD_TOP = 0.07 -- the plate's top over its deck (Pieces.boost: 0.13 over its cf, so the cf 0.06 under the deck)
-- where a pad of `width` belongs across a highway edge e (lat: its middle, studs right of a -> b): RoadNetwork's own lanes
-- (contract F3, 2026-11-23: four lanes of 15, middles 8.5 / 23.5, the dashed line between them at 16): a pad wider than a
-- lane spans both lanes of its carriageway, centred on the dashed line between them (the game's pad is 20 wide: it
-- stays 20, on 16); a pad that fits a lane goes on the middle of the lane it is on
local function highwaySlot(e: any, lat: number, width: number): (number, string)
	local s = if lat >= 0 then 1 else -1
	local lines = RN.laneLines(e)
	local lw = e.laneWidth or (e.width / e.lanes)
	if width > lw - 1 and #lines > 0 then
		local best, bd = lines[1], math.huge
		for _, l in lines do
			if math.abs(l - math.abs(lat)) < bd then
				best, bd = l, math.abs(l - math.abs(lat))
			end
		end
		return s * best, ("the dashed line at %.1f (spanning its carriageway's lanes)"):format(best)
	end
	local best, bd, bl = 0, math.huge, 1
	for lane = 1, e.lanes do
		local o = RN.laneOffset(e, lane)
		if math.abs(o - lat) < bd then
			best, bd, bl = o, math.abs(o - lat), lane
		end
	end
	return best, ("lane %d's middle at %.1f"):format(bl, best)
end
local function planPads(): ({ any }, any)
	local stats = { plates = 0, bare = 0, merged = 0, single = 0, complete = 0, noDeck = 0, moved = 0, entry = 0, reseat = 0, reseatLeft = 0 }
	local land = map:FindFirstChild("MXLand")
	local bare = {}
	local reseat = {} -- (game pads with a corner of the plate off its deck)
	local plans = {}
	for _, d in (if land then land:GetDescendants() else {}) do
		if d:IsA("BasePart") and d.Name == "BoostPad" and CS:HasTag(d, "RaceBoost") then
			stats.plates += 1
			local par = d.Parent
			if par and par:IsA("Model") and chevrons(par) >= 6 and d:GetAttribute("LoopEntryPad") ~= true then
				-- a game pad (the side roads' Models of 68_rural_places, the ones laid here): left as it is, unless a corner
				-- of its plate is off its deck (a pad laid on a bend): then the whole Model is moved and turned onto the
				-- road, one unit with its chevrons (reseat)
				stats.complete += 1
				local f0 = unit(flat(d.CFrame.LookVector))
				if not deckUnder(d.Position, f0, unit(f0:Cross(UP)), d.Size.X / 2, d.Size.Z / 2, (d.CFrame * CFrame.new(0, d.Size.Y / 2, 0)).Position.Y - 0.1) then
					table.insert(reseat, d)
				end
			elseif par and par:IsA("Model") and chevrons(par) >= 3 then
				stats.complete += 1 -- (the glide rows' own three-strip arrows: left as they are)
			elseif d:GetAttribute("LoopEntryPad") == true then
				-- a loop bay's entry pad 74_stunt_register.lua placed: its chevrons where it stands, nothing else
				if chevrons(d.Parent) < 3 then
					table.insert(plans, { kind = "chevrons", olds = { d }, at = d.Position })
					stats.entry += 1
				else
					stats.complete += 1
				end
			else
				table.insert(bare, d)
			end
		end
	end
	stats.bare = #bare
	local used = {}
	for _, p in bare do
		if used[p] then
			continue
		end
		used[p] = true
		local partner = nil
		for _, q in bare do
			if not used[q] and q.Parent == p.Parent and (q.Position - p.Position).Magnitude < 16 and q.CFrame.LookVector:Dot(p.CFrame.LookVector) < -0.9 then
				partner = q
				break
			end
		end
		local c = p.Position
		local olds = { p }
		if partner then
			used[partner] = true
			c = (p.Position + partner.Position) / 2
			table.insert(olds, partner)
		end
		local f = unit(flat(p.CFrame.LookVector))
		local size = V3(p.Size.X, 0.12, p.Size.Z)
		local onRoad = nil
		-- a pad on a highway's lanes: across them as RoadNetwork's lanes say (highwaySlot), its arrow along the road
		local e, lat, dir, w = nearestEdge(c, "highway")
		if e and math.abs(lat) < w / 2 then
			local want, what = highwaySlot(e, lat, size.X)
			local r = unit(dir:Cross(UP))
			c = c + r * (want - lat)
			f = if f:Dot(dir) >= 0 then dir else -dir
			onRoad = ("highway %s, %s"):format(e.road, what)
			if math.abs(want - lat) > 0.05 then
				stats.moved += 1
			end
		elseif partner then
			-- a pair on a side road: one pad on the road's middle (along it)
			local e2, lat2, dir2, w2 = nearestEdge(c, nil)
			if e2 and math.abs(lat2) < w2 / 2 then
				local r = unit(dir2:Cross(UP))
				c = c - r * lat2
				f = if f:Dot(dir2) >= 0 then dir2 else -dir2
				onRoad = ("%s middle"):format(e2.road)
			end
		end
		local r = unit(f:Cross(UP))
		local top, up, lo, hi = deckUnder(c, f, r, size.X / 2, size.Z / 2, p.Position.Y - 0.1)
		if not top then
			stats.noDeck += 1
			table.insert(plans, { olds = olds, err = "no deck under its footprint", at = c })
			continue
		end
		-- the plate's top PAD_TOP over the fitted plane, raised if a corner's deck stands higher (0.03 at least over it)
		local lift = math.max(PAD_TOP, hi + 0.03)
		-- (Pieces.boost lays the plate 0.07 over its cf, 0.12 thick: its top 0.13 over the cf; the frame looks along the
		-- road on the deck's plane)
		local at = V3(c.X, top, c.Z) + up * (lift - 0.13)
		local look = unit(f - up * f:Dot(up))
		local surf = CFrame.lookAt(at, at + look, up)
		table.insert(plans, { olds = olds, cf = surf, size = size, merged = partner ~= nil, onRoad = onRoad, lift = lift, spread = hi - lo, at = c })
		if partner then
			stats.merged += 1
		else
			stats.single += 1
		end
	end
	-- RESEAT (2026-11-23, the place's check: Rural.Boosts.Boost11 on a bend, a corner of its plate off the deck): the
	-- whole pad Model moved along its road (0, +-1, +-2 .. +-30 studs), set on the road's middle there (a road up to 36
	-- wide; a highway's pad keeps its lane slot) and turned to the road's direction there, until all five footprint points
	-- (middle and corners) are on the deck; its plate then 0.07 over the deck's plane as above. Kept one unit: the
	-- Model's pivot is moved, its chevrons with it; the old pivot in RoadFixPivot.
	for _, d in reseat do
		local m = d.Parent :: Model
		local f0 = unit(flat(d.CFrame.LookVector))
		local e0, _, dir0 = nearestEdge(d.Position, nil)
		local along = if e0 then dir0 else f0
		local done = false
		for _, s in { 0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6, -6, 8, -8, 10, -10, 12, -12, 15, -15, 18, -18, 21, -21, 24, -24, 27, -27, 30, -30 } do
			local q = d.Position + along * s
			local e, lat, dir, w = nearestEdge(q, nil)
			if not e or math.abs(lat) > w / 2 then
				continue
			end
			local r = unit(dir:Cross(UP))
			local c = q
			if e.kind == "highway" then
				local want = highwaySlot(e, lat, d.Size.X)
				c = q + r * (want - lat)
			elseif w <= 36 then
				c = q - r * lat
			end
			local f = if f0:Dot(dir) >= 0 then dir else -dir
			local rr = unit(f:Cross(UP))
			local top, up, lo, hi = deckUnder(c, f, rr, d.Size.X / 2, d.Size.Z / 2, d.Position.Y)
			if top then
				local lift = math.max(PAD_TOP, hi + 0.03)
				local at = V3(c.X, top, c.Z) + up * (lift - 0.13)
				local look = unit(f - up * f:Dot(up))
				local surf = CFrame.lookAt(at, at + look, up)
				-- the plate's new frame (Pieces.boost: 0.07 over the surface frame); the Model moved by the same transform
				local plateNew = surf * CFrame.new(0, 0.07, 0)
				local move = plateNew * d.CFrame:Inverse()
				table.insert(plans, { kind = "reseat", olds = { d }, model = m, pivot = move * m:GetPivot(), at = c, shift = s, lift = lift, spread = hi - lo })
				stats.reseat += 1
				done = true
				break
			end
		end
		if not done then
			stats.reseatLeft += 1
			table.insert(plans, { olds = { d }, err = "a corner off its deck and no spot on the deck within 30 studs along its road (left)", at = d.Position })
		end
	end
	return plans, stats
end
local function layPads(plans: { any }): number
	local P = piecesModule()
	local made = 0
	for i, pl in plans do
		if pl.err then
			continue
		end
		local old = pl.olds[1]
		local parent = old.Parent
		if pl.kind == "chevrons" then
			-- (a loop bay's entry pad: the plate stays as it is, where it is; the game pad's six chevrons laid beside it
			-- in its own frame, in its parent, which RaceFeatureController's flash reads)
			local tmp = Instance.new("Model")
			P.boost(tmp, { cf = old.CFrame * CFrame.new(0, -0.07, 0), size = old.Size })
			for _, q in tmp:GetDescendants() do
				if q:IsA("BasePart") and q.Name == "Chevron" then
					q.Anchored = true
					q.CanTouch = false
					q.CastShadow = false
					if old:GetAttribute("MX") ~= nil then
						q:SetAttribute("MX", old:GetAttribute("MX"))
					end
					setFix(q, "pads", old:GetFullName())
					q.Parent = parent
				end
			end
			tmp:Destroy()
			made += 1
			continue
		end
		if pl.kind == "reseat" then
			-- (a whole game pad moved onto its deck: its old pivot kept for "undo")
			local m = pl.model :: Model
			if m:GetAttribute("RoadFix") == "pads" and m:GetAttribute("RoadFixPivot") == nil then
				m:PivotTo(pl.pivot) -- (a pad this file laid: its undo deletes it, no old pivot needed)
			else
				if m:GetAttribute("RoadFixPivot") == nil then
					m:SetAttribute("RoadFixPivot", m:GetPivot())
				end
				m:PivotTo(pl.pivot)
				setFix(m, "pads", "reseat")
			end
			made += 1
			continue
		end
		local m = P.boost(parent, { cf = pl.cf, size = pl.size })
		m.Name = ("Boost_F2_%03d"):format(i)
		local plate = m:FindFirstChild("BoostPad")
		if plate then
			plate:SetAttribute("MaxAngle", old:GetAttribute("MaxAngle") or 60)
			if old:GetAttribute("MX") ~= nil then
				plate:SetAttribute("MX", old:GetAttribute("MX"))
			end
			setFix(plate, "pads", old:GetFullName())
		end
		for _, q in m:GetDescendants() do
			if q:IsA("BasePart") then
				q.Anchored = true
				q.CanTouch = false
				q.CastShadow = false
				if old:GetAttribute("MX") ~= nil then
					q:SetAttribute("MX", old:GetAttribute("MX"))
				end
			end
		end
		setFix(m, "pads", old:GetFullName())
		for _, o in pl.olds do
			keepAway(o, "pads", m:GetFullName())
		end
		made += 1
		breathe()
	end
	return made
end

---------------------------------------------------------------------------------------------------------------------
-- LANES
---------------------------------------------------------------------------------------------------------------------
local LB = nil
local function laneBoxes(): any
	LB = LB or GEO.laneBoxes(RN)
	return LB
end
-- the lane boxes a part's box meets (its chain names)
local function inLanes(cf: CFrame, size: Vector3, ignoreChain: string?): { string }
	local out = {}
	local r = size.Magnitude / 2 + 12
	for _, b in GEO.laneBoxesNear(laneBoxes(), cf.Position, r) do
		if b.chain ~= ignoreChain and (b.cf.Position - cf.Position).Magnitude < r and GEO.boxesMeet(cf, size, b.cf, b.size) then
			if not table.find(out, b.chain) then
				table.insert(out, b.chain)
			end
		end
	end
	return out
end
local function solidParts(m: Instance): { BasePart }
	local out = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.CanCollide then
			table.insert(out, d)
		end
	end
	if m:IsA("BasePart") and m.CanCollide then
		table.insert(out, m)
	end
	return out
end
local function modelInLanes(m: Instance): { string }
	local out = {}
	for _, q in solidParts(m) do
		for _, ch in inLanes(q.CFrame, q.Size) do
			if not table.find(out, ch) then
				table.insert(out, ch)
			end
		end
	end
	return out
end
-- the deck parts (any road surface) a pole's foot stands on
local deckParams = RaycastParams.new()
deckParams.FilterType = Enum.RaycastFilterType.Include
deckParams.FilterDescendantsInstances = { roads }
deckParams.RespectCanCollide = true
local function onDeck(p: Vector3): boolean
	local r = workspace:Raycast(p + V3(0, 6, 0), V3(0, -12, 0), deckParams)
	return r ~= nil and r.Instance.Name ~= "Sidewalk"
end
local function planLanes(): ({ any }, any)
	local stats = { barriers = 0, signs = 0, signsMoved = 0, signsStuck = 0, signsRing = 0, roadside = 0, kerb = 0, kerbReplace = 0, kerbDrop = 0 }
	local plans = {}
	local land = map:FindFirstChild("MXLand")
	-- 1. barrier pieces across the JSkyLink link (and any other road's barrier across a lane of the links named)
	for _, chain in { "JSkyLink" } do
		local only = { [chain] = true }
		local lb = GEO.laneBoxes(RN, only)
		for _, b in lb.boxes do
			for _, p in workspace:GetPartBoundsInBox(b.cf, b.size, OverlapParams.new()) do
				if p:IsA("BasePart") and p.CanCollide and p:IsDescendantOf(roads) and (p.Name == "Barrier" or p.MaterialVariant == "DP Barrier") and p:GetAttribute("RoadFix") == nil and not CS:HasTag(p, SLIP_TAG) then
					local seen = false
					for _, pl in plans do
						if pl.inst == p then
							seen = true
						end
					end
					if not seen then
						table.insert(plans, { kind = "barrier", inst = p, chain = chain })
						stats.barriers += 1
					end
				end
			end
		end
	end
	-- 2. stop signs and signal poles in a lane
	for _, f in (if land then land:GetChildren() else {}) do
		if not (string.match(f.Name, "^StopSigns") or string.match(f.Name, "^Signals")) then
			continue
		end
		for _, m in f:GetChildren() do
			local pole = m:IsA("Model") and m:FindFirstChild("Pole")
			if not (pole and pole:IsA("BasePart")) then
				continue
			end
			stats.signs += 1
			local hits = inLanes(pole.CFrame, pole.Size)
			if #hits == 0 then
				continue
			end
			-- away from its junction along its street: a stop sign's pivot looks at the drivers it stops (away from the
			-- junction), a signal's at the drivers coming across it (its pole stands past the junction: away = behind it)
			local look = flat(m:GetPivot().LookVector).Unit
			local away = if m.Name == "TrafficSignal" then -look else look
			local outward = unit(away:Cross(UP)) -- (try both sides across)
			local base = m:GetAttribute("Base")
			local foot = if typeof(base) == "Vector3" then base else V3(pole.Position.X, pole.Position.Y - pole.Size.X / 2, pole.Position.Z)
			local best = nil
			for step = 0, 60 do
				local a = step * 0.5
				for _, s in { 0, 1, -1, 2, -2, 3, -3, 4, -4 } do
					local off = away * a + outward * s
					local cf = pole.CFrame + off
					if #inLanes(cf, pole.Size) == 0 and not onDeck(foot + off) then
						best = off
						break
					end
				end
				if best then
					break
				end
			end
			if not best then
				-- (2026-11-23: a pole at a junction of more than four legs (Bowline's five-way at avenue 3 / street 7) finds no
				-- spot along its own street: every one is on a deck. Then the nearest spot round its foot, ring by ring out to
				-- 40 studs, 1 stud apart along each ring: a sidewalk corner of the junction or the island / wedge between two
				-- legs, off every deck and in no lane. Its facing is kept; its SignalJunction attribute, not its place, ties it
				-- to its junction.)
				for r = 1, 40 do
					local steps = math.max(12, math.ceil(2 * math.pi * r))
					local found, bestD = nil, math.huge
					local function solidAt(off: Vector3): boolean
						-- (anything solid but its own parts and the ground's slabs (decks, sidewalks, paving: tops under 1.5 over
						-- its foot) where the pole would stand: a wall, a lamp, a tree, a bench)
						for _, h in workspace:GetPartBoundsInBox(pole.CFrame + off + V3(0, 0.6, 0), pole.Size) do
							if h ~= workspace.Terrain and h.CanCollide and not h:IsDescendantOf(m) and h.Transparency < 0.99 then
								local cf, sz = h.CFrame, h.Size
								local tall = math.abs(cf.RightVector.Y) * sz.X + math.abs(cf.UpVector.Y) * sz.Y + math.abs(cf.LookVector.Y) * sz.Z
								if h.Position.Y + tall / 2 > foot.Y + 1.5 then
									return true
								end
							end
						end
						return false
					end
					for k = 0, steps - 1 do
						local a = (k / steps) * 2 * math.pi
						local off = V3(math.cos(a) * r, 0, math.sin(a) * r)
						if #inLanes(pole.CFrame + off, pole.Size) == 0 and not onDeck(foot + off) and not solidAt(off) then
							-- (prefer the spot of this ring nearest the old one's street direction: the least change)
							local d = (off.Unit - away).Magnitude
							if d < bestD then
								found, bestD = off, d
							end
						end
					end
					if found then
						best = found
						stats.signsRing += 1
						break
					end
				end
			end
			if best then
				-- (its foot on whatever surface is there: a sidewalk stands higher than a deck, a wedge's paving lower)
				local g = workspace:Raycast(foot + best + V3(0, 6, 0), V3(0, -12, 0), floorParams)
				if g and g.Normal.Y > 0.9 and math.abs(g.Position.Y - foot.Y) < 2 then
					best = V3(best.X, g.Position.Y - foot.Y, best.Z)
				end
				table.insert(plans, { kind = "sign", inst = m, off = best, chains = hits })
				stats.signsMoved += 1
			else
				table.insert(plans, { kind = "stuck", inst = m, chains = hits })
				stats.signsStuck += 1
			end
		end
	end
	-- 3. roadside trees in a lane; 4. the towns' kerb trees
	local fall = ServerStorage:FindFirstChild("MapProps") and ServerStorage.MapProps:FindFirstChild("Fall")
	local tree3 = fall and fall:FindFirstChild("Tree3")
	for _, f in (if land then land:GetChildren() else {}) do
		local roadside = string.match(f.Name, "^Roadside") ~= nil
		local kerb = f.Name == "PalmsTE" or f.Name == "PalmsTN" or f.Name == "PalmsTW"
		if not (roadside or kerb) then
			continue
		end
		for _, m in f:GetChildren() do
			if not m:IsA("Model") then
				continue
			end
			local hits = modelInLanes(m)
			if #hits == 0 then
				continue
			end
			if roadside then
				table.insert(plans, { kind = "tree", inst = m, chains = hits })
				stats.roadside += 1
			else
				stats.kerb += 1
				table.insert(plans, { kind = "kerb", inst = m, chains = hits, proto = if m.Name == "Tree1" then tree3 else nil })
			end
			breathe()
		end
	end
	return plans, stats
end
local function layLanes(plans: { any }): any
	local res = { moved = 0, signs = 0, replaced = 0, dropped = 0, removedSigns = 0 }
	local rng = Random.new(7302)
	for _, pl in plans do
		if pl.kind == "barrier" or pl.kind == "tree" then
			keepAway(pl.inst, "lanes", pl.chain or table.concat(pl.chains, ","))
			res.moved += 1
		elseif pl.kind == "stuck" then
			-- (no spot off every deck within 40 studs of its foot: a pole in a lane is worse than one pole fewer at its
			-- junction; the signal's phases are road data (RoadNetwork.signalPhase), so AI traffic does not change. Kept.)
			keepAway(pl.inst, "lanes", table.concat(pl.chains, ","))
			res.removedSigns += 1
		elseif pl.kind == "sign" then
			local m = pl.inst
			m:SetAttribute("RoadFixPivot", m:GetPivot())
			if typeof(m:GetAttribute("Base")) == "Vector3" then
				m:SetAttribute("RoadFixBase", m:GetAttribute("Base"))
				m:SetAttribute("Base", m:GetAttribute("Base") + pl.off)
			end
			m:PivotTo(m:GetPivot() + pl.off)
			setFix(m, "lanes", table.concat(pl.chains, ","))
			res.signs += 1
		elseif pl.kind == "kerb" then
			local m = pl.inst
			local _, bs = m:GetBoundingBox()
			local foot = m:GetPivot().Position
			local parent = m.Parent
			keepAway(m, "lanes", table.concat(pl.chains, ","))
			local done = false
			if pl.proto then
				local _, ps = pl.proto:GetBoundingBox()
				local scale = math.clamp(bs.Y / math.max(ps.Y, 1), 0.6, 1.6)
				local t = L.fallTree(pl.proto, V3(foot.X, foot.Y + 5, foot.Z), rng, scale, parent)
				if #modelInLanes(t) == 0 then
					for _, q in t:GetDescendants() do
						if q:IsA("BasePart") then
							q.CastShadow = false
						end
					end
					setFix(t, "lanes", "replaces " .. m.Name)
					t:SetAttribute("MX", m:GetAttribute("MX"))
					res.replaced += 1
					done = true
				else
					t:Destroy()
				end
			end
			if not done then
				res.dropped += 1
			end
		end
		breathe()
	end
	return res
end

---------------------------------------------------------------------------------------------------------------------
-- UNDO per item
---------------------------------------------------------------------------------------------------------------------
local function undoItem(what: string): string
	local laid, back, lost, dup = 0, 0, 0, 0
	-- what it laid
	local rf = roads:FindFirstChild("RoadFixes")
	local root = if what == "floors" then (rf and rf:FindFirstChild("Floors")) elseif what == "ends" then (rf and rf:FindFirstChild("Ends")) else nil
	if root then
		laid += #root:GetChildren()
		root:Destroy()
	end
	if what == "pads" or what == "lanes" then
		local land = map:FindFirstChild("MXLand")
		for _, d in (if land then land:GetDescendants() else {}) do
			if d.Parent and d:GetAttribute("RoadFix") == what and d:GetAttribute("RoadFixPivot") == nil
				and (d:IsA("Model") or (what == "pads" and d:IsA("BasePart") and d.Name == "Chevron" and not d.Parent:IsA("Model"))) then
				laid += 1
				d:Destroy()
			end
		end
	end
	if what == "lanes" or what == "pads" then
		-- moved signs ("lanes") and reseated pads ("pads") back where they stood
		local land = map:FindFirstChild("MXLand")
		for _, d in (if land then land:GetDescendants() else {}) do
			if d:IsA("Model") and d:GetAttribute("RoadFix") == what and typeof(d:GetAttribute("RoadFixPivot")) == "CFrame" then
				d:PivotTo(d:GetAttribute("RoadFixPivot"))
				if typeof(d:GetAttribute("RoadFixBase")) == "Vector3" then
					d:SetAttribute("Base", d:GetAttribute("RoadFixBase"))
				end
				d:SetAttribute("RoadFixPivot", nil)
				d:SetAttribute("RoadFixBase", nil)
				d:SetAttribute("RoadFix", nil)
				d:SetAttribute("RoadFixKey", nil)
				back += 1
			end
		end
	end
	-- what it took away
	for _, inst in store():GetChildren() do
		if inst:GetAttribute("RoadFix") == what and inst:GetAttribute("MXParent") then
			local r = putBack(inst)
			if r == "back" then
				back += 1
			elseif r == "duplicate" then
				dup += 1
			else
				lost += 1
			end
		end
	end
	return ("%s undo: %d laid pieces deleted, %d things put back, %d kept (their place stands again: a builder laid it anew), %d kept (where they stood is gone)"):format(what, laid, back, dup, lost)
end

---------------------------------------------------------------------------------------------------------------------
-- CHECK (read only)
---------------------------------------------------------------------------------------------------------------------
local function checkAll(): { string }
	local out = {}
	local function line(fmt: string, ...)
		table.insert(out, string.format(fmt, ...))
	end
	-- 1. noses
	line("mouths: SlipNose standing: %d (0 wanted)", nosesStanding())
	-- 1b. a car box from the road's last 60 studs straight onto the highway's nearest lane, and along both lanes
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Include
	op.FilterDescendantsInstances = { map }
	local blockedSides, blockedBoxes, boxes = 0, 0, 0
	local notes = {}
	for _, side in RN.slipSides() do
		local J, _, right, hw, rw = GEO.frame(RN, side)
		local out = unit(flat(N[side.street] - J))
		local rin = unit((-out):Cross(UP))
		local H = J.Y + TOP
		local path = {}
		-- (the inbound lane's middle: a quarter of the road right of its middle, for a driver heading for the highway)
		for t = hw + 60, hw - 8, -4 do
			table.insert(path, { J + out * t + rin * (rw / 2) + UP * (TOP + 1.2 + 2.5), -out })
		end
		-- (and the highway's curb lane on the road's side, its middle as RoadNetwork's lanes put it (four lanes: 23.5),
		-- 60 studs either way of the mouth)
		do
			local e = side.inEdge
			local ab = unit(flat(N[e.b] - N[e.a]))
			local sgn = if unit(ab:Cross(UP)):Dot(right) > 0 then 1 else -1
			local curb = 0
			for l = 1, e.lanes do
				curb = math.max(curb, sgn * RN.laneOffset(e, l))
			end
			local along = unit(flat(J - N[if e.a == side.node then e.b else e.a]))
			for s = -60, 60, 8 do
				table.insert(path, { J + along * s + right * curb + UP * (TOP + 1.2 + 2.5), along })
			end
		end
		local ex, me = GEO.sideCurves(RN, side)
		for _, c in { ex, me } do
			if c then
				for k = 1, #c.pts - 1, 2 do
					local a, b = c.pts[k], c.pts[math.min(k + 1, #c.pts)]
					local d = unit(flat(b - a))
					if d.Magnitude > 0.5 then
						table.insert(path, { a + UP * (1.2 + 2.5), d })
					end
				end
			end
		end
		local bad = 0
		for _, pr in path do
			boxes += 1
			local cf = CFrame.lookAt(pr[1], pr[1] + pr[2])
			for _, h in workspace:GetPartBoundsInBox(cf, GEO.CAR, op) do
				if h.CanCollide and h.Transparency < 0.99 then
					-- (the decks under the box are not in it: anything here stands in the car's way)
					local top = h.Position.Y + h.Size.Magnitude
					if h:IsDescendantOf(roads) and math.abs(h.CFrame.UpVector.Y) > 0.9 and h.Size.Y <= 3.2 and h.Position.Y + h.Size.Y / 2 <= H + 0.2 then
						continue
					end
					local _ = top
					bad += 1
					if #notes < 12 then
						table.insert(notes, ("  %s: %s"):format(side.node .. "|" .. side.street, h:GetFullName()))
					end
					break
				end
			end
		end
		if bad > 0 then
			blockedSides += 1
			blockedBoxes += bad
		end
		local _ = right
	end
	line("mouths: car boxes along each road's last 60 studs onto the highway and along both slip lanes: %d boxes, %d blocked at %d sides", boxes, blockedBoxes, blockedSides)
	for _, n in notes do
		table.insert(out, n)
	end
	-- 2. floors: every 1.5 studs inside each corner and mouth strip, and 6 studs beyond each slip lane's near edge
	local pts, pits, steps, worstDrop = 0, 0, 0, 0
	local pitNotes = {}
	for _, side in RN.slipSides() do
		local J = N[side.node]
		local H = J.Y + TOP
		local corners = GEO.corners(RN, side)
		for _, c in corners do
			if c.poly then
				local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
				for _, p in c.poly do
					x0, x1, z0, z1 = math.min(x0, p.X), math.max(x1, p.X), math.min(z0, p.Z), math.max(z1, p.Z)
				end
				local prevRow = {}
				for x = x0 + 0.4, x1, 1.5 do
					local row = {}
					for z = z0 + 0.4, z1, 1.5 do
						if GEO.inPoly(x, z, c.poly) then
							pts += 1
							local y = floorAt(x, z, H, 2)
							if not y or y < H - 0.3 then
								pits += 1
								worstDrop = math.max(worstDrop, if y then H - y else 99)
								if #pitNotes < 8 then
									table.insert(pitNotes, ("  pit at (%.1f, %.1f) by %s: %s"):format(x, z, side.node .. "|" .. side.street, if y then ("%.2f under"):format(H - y) else "no floor"))
								end
							end
							row[z] = y
							local l = prevRow[z]
							if y and l and math.abs(y - l) > 0.05 + 1e-3 then
								steps += 1
							end
						end
					end
					prevRow = row
				end
			end
		end
		breathe()
	end
	line("floors: %d points inside the corners: %d lower than 0.3 under the deck (worst %.2f); %d steps over 0.05 between neighbours 1.5 apart", pts, pits, worstDrop, steps)
	for _, n in pitNotes do
		table.insert(out, n)
	end
	-- 3. ends
	local plans, st = planEnds()
	line("ends: %d barrier pieces (with my trimmed copies), %d ends: %d at slip joins (the slip builder's), %d held (%d of them by my own pieces), %d no floor in front, %d covered, %d unclear side; STILL TO FIX: %d gaps, %d steps, %d corner notches, %d free ends (%d short pieces to turn), left: %d too short, %d with another barrier ending inside their last 16 studs",
		st.pieces, st.ends, st.slip, st.held, st.mineHeld, st.closed, st.covered, st.unclear, st.gap, st.step, st.fill, st.flare + st.shift + st.turn, st.turn, st.short, st.guarded)
	for _, pl in plans do
		table.insert(out, ("  still to fix: %s %s at (%.0f, %.0f, %.0f)"):format(pl.kind, pl.key, pl.at.X, pl.at.Y, pl.at.Z))
	end
	for _, n in st.notes do
		table.insert(out, "  " .. n)
	end
	do
		-- my own pieces: each flare no steeper than 1 in 8 against the line it ends (its copy)
		local rf = roads:FindFirstChild("RoadFixes")
		local fe = rf and rf:FindFirstChild("Ends")
		local kinds, copies, steep = {}, {}, 0
		for _, q in (if fe then fe:GetChildren() else {}) do
			if q:IsA("BasePart") then
				local k = q:GetAttribute("RoadFixKind") or "?"
				kinds[k] = (kinds[k] or 0) + 1
				if k == "copy" then
					copies[q:GetAttribute("RoadFixKey") or ""] = q
				end
			end
		end
		local steepTurn = 0
		for _, q in (if fe then fe:GetChildren() else {}) do
			local k = if q:IsA("BasePart") then q:GetAttribute("RoadFixKind") else nil
			if k == "flare" then
				local c = copies[q:GetAttribute("RoadFixKey") or ""]
				if c then
					local cosA = math.clamp(math.abs(q.CFrame.LookVector:Dot(c.CFrame.LookVector)), 0, 1)
					if math.tan(math.acos(cosA)) > 1 / 8 + 0.002 then
						steep += 1
					end
				else
					steep += 1
				end
			elseif k == "turn" then
				-- a short piece turned whole: against the line it was (its old look), 1 in 6 at the steepest
				local was = q:GetAttribute("RoadFixWasLook")
				if typeof(was) == "Vector3" then
					local cosA = math.clamp(math.abs(q.CFrame.LookVector:Dot(was)), 0, 1)
					if math.tan(math.acos(cosA)) > 1 / 6 + 0.01 then
						steepTurn += 1
					end
				end
			end
		end
		line("ends: my pieces in Map.Roads.RoadFixes.Ends: %d gap, %d taper, %d corner fill wedges, %d flare, %d trimmed copies, %d turned whole, %d shifted; flares steeper than 1 in 8 against their line (or with no copy): %d; turned pieces steeper than 1 in 6: %d",
			kinds.gap or 0, kinds.step or 0, kinds.fill or 0, kinds.flare or 0, kinds.copy or 0, kinds.turn or 0, kinds.shift or 0, steep, steepTurn)
	end
	-- 4. pads
	local land = map:FindFirstChild("MXLand")
	local padN, padBare, padBad, padOff, padEntry, padOwn, padOver = 0, 0, 0, 0, 0, 0, 0
	local byFolder = {}
	local padNotes = {}
	for _, d in (if land then land:GetDescendants() else {}) do
		if d:IsA("BasePart") and d.Name == "BoostPad" and CS:HasTag(d, "RaceBoost") then
			padN += 1
			local par = d.Parent
			local n = if par then chevrons(par) else 0
			local folder = if par and par:IsA("Model") and par.Parent then par.Parent:GetFullName() else (if par then par:GetFullName() else "?")
			byFolder[folder] = (byFolder[folder] or 0) + 1
			if n < 3 then
				padBare += 1
			end
			local entry = d:GetAttribute("LoopEntryPad") == true
			local own = par and par:IsA("Model") and n == 3 -- (the road stunts' glide rows: their own three-strip arrows)
			if entry then
				padEntry += 1
			elseif own then
				padOwn += 1
			end
			-- inside its deck, its top 0.03 .. 0.1 over it (the entry pads and the glide rows are not F2's: counted, not judged)
			local f = unit(flat(d.CFrame.LookVector))
			local r = unit(f:Cross(UP))
			local plateTop = (d.CFrame * CFrame.new(0, d.Size.Y / 2, 0)).Position.Y
			local inDeck, ok = true, true
			for _, o in { { 0, 0 }, { d.Size.X / 2, d.Size.Z / 2 }, { -d.Size.X / 2, d.Size.Z / 2 }, { d.Size.X / 2, -d.Size.Z / 2 }, { -d.Size.X / 2, -d.Size.Z / 2 } } do
				local q = d.Position + r * o[1] + f * o[2]
				local y = floorAt(q.X, q.Z, plateTop - 0.1, 0.6)
				local qTop = (d.CFrame * CFrame.new(o[1], d.Size.Y / 2, -o[2])).Position.Y
				if not y then
					inDeck = false
				elseif qTop - y < 0.03 - 1e-3 or qTop - y > 0.1 + 1e-3 then
					ok = false
				end
			end
			if not inDeck then
				padOver += 1
			end
			if not (entry or own) and (not ok or not inDeck) then
				padBad += 1
				if #padNotes < 8 then
					table.insert(padNotes, ("  %s at (%.0f, %.0f): %s"):format(d:GetFullName(), d.Position.X, d.Position.Z, if inDeck then "plate top not 0.03 .. 0.1 over its deck at every corner" else "a corner off its deck"))
				end
			end
			-- centred: on a highway, on its slot (highwaySlot); on a narrower road, on its middle
			if not entry then
				local e, lat, _, w = nearestEdge(d.Position, "highway")
				if e and math.abs(lat) < w / 2 then
					local want = highwaySlot(e, lat, d.Size.X)
					if math.abs(want - lat) > 0.3 then
						padOff += 1
					end
				else
					local e2, lat2, _, w2 = nearestEdge(d.Position, nil)
					if e2 and e2.kind ~= "highway" and math.abs(lat2) < w2 / 2 and w2 <= 36 and math.abs(lat2) > 0.3 and not own then
						padOff += 1
						if #padNotes < 12 then
							table.insert(padNotes, ("  %s at (%.0f, %.0f): %.2f off its %.0f-wide road's middle"):format(d:GetFullName(), d.Position.X, d.Position.Z, lat2, w2))
						end
					end
				end
			end
		end
	end
	line("pads: %d RaceBoost plates in Map.MXLand: %d without their chevrons, %d of F2's rule not inside / 0.03 .. 0.1 over their deck, %d off-centre (a highway: its slot; a road up to 36 wide: its middle), %d with a corner off any deck; not judged: %d loop entry pads (74's), %d glide-row pads (62's own arrows)",
		padN, padBare, padBad, padOff, padOver, padEntry, padOwn)
	for folder, n in byFolder do
		table.insert(out, ("  %s: %d"):format(folder, n))
	end
	for _, n in padNotes do
		table.insert(out, n)
	end
	-- 5. lanes
	local lp, ls = planLanes()
	line("lanes: barrier pieces across JSkyLink %d; sign poles in a lane %d (of %d); roadside trees in a lane %d; town kerb trees reaching a lane %d", ls.barriers, ls.signsMoved + ls.signsStuck, ls.signs, ls.roadside, ls.kerb)
	local _ = lp
	-- 5b. the circus islands: the lane boxes their bounding boxes meet, tested against the island's true shape
	local isl, boxMeet, trueMeet = 0, 0, 0
	for _, d in (if land then land:GetDescendants() else {}) do
		if d:IsA("Part") and d.Name == "Island" and d.Shape == Enum.PartType.Cylinder then
			isl += 1
			local axis = d.CFrame.RightVector -- (a cylinder's axis: its X)
			local radius = math.min(d.Size.Y, d.Size.Z) / 2
			local h = d.Size.X / 2
			for _, b in GEO.laneBoxesNear(laneBoxes(), d.Position, radius + 20) do
				if GEO.boxesMeet(d.CFrame, d.Size, b.cf, b.size) then
					boxMeet += 1
					-- the box's nearest point to the axis, within the cylinder's height span
					local best = math.huge
					for ix = -1, 1, 0.25 do
						for iy = -1, 1, 0.5 do
							for iz = -1, 1, 0.125 do
								local q = b.cf * V3(ix * b.size.X / 2, iy * b.size.Y / 2, iz * b.size.Z / 2)
								local rel = q - d.Position
								local along = rel:Dot(axis)
								if math.abs(along) <= h then
									best = math.min(best, (rel - axis * along).Magnitude)
								end
							end
						end
					end
					if best < radius then
						trueMeet += 1
					end
				end
			end
		end
	end
	line("lanes: circus islands %d: lane boxes their bounding box meets %d, their true cylinder meets %d", isl, boxMeet, trueMeet)
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- RUN
---------------------------------------------------------------------------------------------------------------------
local function run()
	-- ("mouths" lays its corner paving through "floors": the contract's item 1 is the open, paved mouth)
	local list = if item == "all" then ITEMS elseif item == "mouths" and mode ~= "undo" then { "mouths", "floors" } else { item }
	if mode == "check" then
		state.phase = "check"
		for _, l in checkAll() do
			say("%s", l)
		end
		return
	end
	if mode == "undo" then
		C.waypoint("Before MX road fixes (undo " .. item .. ")")
		for k = #list, 1, -1 do
			local what = list[k]
			state.phase = "undo " .. what
			if what == "mouths" then
				say("mouths undo: the slip builder with SlipOpenMouths = false:\n%s", slipBuilder(false, false))
				say("mouths: SlipNose standing now: %d", nosesStanding())
			else
				say("%s", undoItem(what))
			end
		end
		C.waypoint("MX road fixes (undo " .. item .. ")")
		return
	end
	local dry = mode == "dry"
	if not dry then
		C.waypoint("Before MX road fixes (" .. item .. ")")
	end
	for _, what in list do
		state.phase = what
		if what == "mouths" then
			say("mouths: SlipNose standing before: %d", nosesStanding())
			say("mouths: the slip builder (SlipOpenMouths = true%s):\n%s", if dry then ", dry" else "", slipBuilder(true, dry))
			if not dry then
				say("mouths: SlipNose standing after: %d", nosesStanding())
				-- (the lanes were just laid anew: rays must see them before "floors" tests the corners against them)
				local seen = waitForSlips(30)
				say("mouths: rays see the new slip lanes: %s", if seen then "yes" else "NOT after 30 s (floors will stop rather than lay nothing)")
			end
		elseif what == "floors" then
			local plan, notes, stopped = planFloors()
			local corners, strips, tris = 0, 0, 0
			for _, pl in plan do
				if pl.kind == "strip" then
					strips += 1
				else
					corners += 1
					tris += #pl.poly - 2
				end
			end
			say("floors: %d corners (%d triangles = %d wedges), %d mouth strips; %d notes", corners, tris, tris * 2, strips, #notes)
			for _, n in notes do
				say("  %s", n)
			end
			if not dry and not stopped then
				local parts, terr = layFloors(plan)
				say("floors: %d parts laid in Map.Roads.RoadFixes.Floors; terrain at or over the paving's top at %d probe points", parts, terr)
			end
		elseif what == "ends" then
			if not dry then
				-- (a re-run replaces its own: its pieces gone, its originals back first; the plan printed below is then
				-- the one laid)
				say("%s", undoItem("ends"))
				for _ = 1, 6 do
					task.wait() -- (a few engine steps, so the rays see the pieces just put back)
				end
			end
			local plans, st = planEnds()
			say("ends: %d barrier pieces judged (%d of the old map left out: newOnly; %d of other road folders only holding ends: allRoads judges them; %d slip-builder lengths holding ends), %d ends: %d at slip joins (the slip builder's), %d held (joints), %d with no floor in front, %d covered (no ray along the line meets the end face), %d traffic side unclear",
				st.pieces, st.old, st.outScope, st.slipLengths, st.ends, st.slip, st.held, st.closed, st.covered, st.unclear)
			say("ends: to change: %d gaps closed (%d of them across a corner, two ends at once), %d steps tapered, %d corner notches filled (two lines ending in each other), %d ends flared, %d short pieces turned whole, %d short pieces shifted out; left: %d too short, %d with another barrier ending inside their last 16 studs (listed)",
				st.gap, st.cornerGap, st.step, st.fill, st.flare, st.turn, st.shift, st.short, st.guarded)
			for _, pl in plans do
				local kind = if pl.kind == "flare" and pl.pieces and pl.pieces[1] and pl.pieces[1].kind == "turn" then "turn" else pl.kind
				say("  %s %s at (%.0f, %.0f, %.0f)%s", kind, pl.key, pl.at.X, pl.at.Y, pl.at.Z, if pl.depth then (" face out %.2f"):format(pl.depth) elseif pl.len then (" gap %.1f"):format(pl.len) else "")
			end
			for _, n in st.notes do
				say("  %s", n)
			end
			if not dry then
				local cap = opt.cap or 500
				local parts, skipped = layEnds(plans, cap)
				say("ends: %d parts laid in Map.Roads.RoadFixes.Ends (cap %d), %d changes over the cap left", parts, cap, skipped)
			end
		elseif what == "pads" then
			local plans, st = planPads()
			say("pads: %d RaceBoost plates in Map.MXLand: %d with their chevrons already (left as they are: the side roads' Models, the glide rows'; %d of them with a corner off the deck to be moved onto it whole, %d of those finding no spot), %d loop entry pads (LoopEntryPad) to get their chevrons where they stand, %d bare -> %d pads (%d pairs merged onto a road's middle, %d single), %d moved across onto their highway slot, %d with no deck under them (left)",
				st.plates, st.complete, st.reseat + st.reseatLeft, st.reseatLeft, st.entry, st.bare, st.merged + st.single, st.merged, st.single, st.moved, st.noDeck)
			for _, pl in plans do
				if pl.kind == "reseat" then
					say("  reseat %s: %.0f studs along its road, on its middle, turned to it (plate top %.2f over the deck's plane)", pl.model:GetFullName(), pl.shift, pl.lift)
				elseif pl.err then
					say("  LEFT %s at (%.0f, %.0f): %s", pl.olds[1]:GetFullName(), pl.at.X, pl.at.Z, pl.err)
				elseif pl.kind == "chevrons" then
					say("  chevrons beside %s (LoopEntryPad: not moved)", pl.olds[1]:GetFullName())
				else
					say("  %s -> %s%s", pl.olds[1]:GetFullName(), pl.onRoad or "where it is (an apron)", if pl.spread and pl.spread > 0.04 then (" (the deck under it uneven by %.2f; plate top %.2f over its plane)"):format(pl.spread, pl.lift) else "")
				end
			end
			if not dry then
				local made = layPads(plans)
				say("pads: %d done (%d new pads of 7 parts, %d sets of 6 chevrons beside a loop entry pad, %d game pads moved whole onto their deck)", made, made - st.entry - st.reseat, st.entry, st.reseat)
			end
		elseif what == "lanes" then
			local plans, st = planLanes()
			say("lanes: %d barrier pieces across JSkyLink's lanes; %d of %d sign poles in a lane (%d can move, %d of them to the nearest spot round their foot; %d find no spot within 40); %d roadside trees in a lane; %d town kerb trees reaching a lane",
				st.barriers, st.signsMoved + st.signsStuck, st.signs, st.signsMoved, st.signsRing, st.signsStuck, st.roadside, st.kerb)
			for _, pl in plans do
				say("  %s %s in %s%s", pl.kind, pl.inst:GetFullName(), table.concat(pl.chains or { pl.chain or "" }, ","), if pl.off then (" -> moved (%.1f, %.1f)"):format(pl.off.X, pl.off.Z) else "")
			end
			if not dry then
				local r = layLanes(plans)
				say("lanes: %d things moved away, %d signs moved, %d signs with no spot within 40 removed (kept), %d kerb trees replaced by Tree3, %d dropped", r.moved, r.signs, r.removedSigns, r.replaced, r.dropped)
			end
		end
	end
	if not dry then
		C.waypoint("MX road fixes (" .. item .. ")")
	end
end

task.spawn(function()
	local ok, err = pcall(run)
	state.err = if ok then nil else tostring(err)
	state.finished = true
end)
return ("73_road_fixes %s %s started: poll _G.MX_RoadFixes (finished, err, report)"):format(mode, item)
