--!strict
--[[
	Peds (2026-11-20, user: "add running npc's in the game, have them abide by rules like no going when cars are going in
	a green light. Npc cars on road should never hit walking npc's"): who walks where and when. Pure maths on the
	RoadNetwork and the inflated traffic plan (Shared/Traffic), the same on the server and every client, like Traffic:
	nothing is replicated. Every number is in Shared/PedConfig; the design contract is
	backups\2026-11-20-peds-wanted-daynight\SPEC.md (section A).

	How it works
	  * Corner graph: at every node of a road with sidewalks (the Downtown grid's "City" edges, the Uptown chains with a
	    `sidewalk` width) the legs (every road leaving the node) are sorted by angle; a corner sits between two
	    neighbouring legs where their walking lines meet (kerb + Route.Line's share of the sidewalk, a ped's own sideways
	    offset scaled by its other share, so Uptown's peds keep to the kerb half clear of the planters; a leg without a
	    sidewalk: half its width + Cross.NoWalkOut, the whole offset, crossable but never walked along). Corners between
	    two legs without a sidewalk are left out.
	    A wide corner (the outside of a bend, a straight side) is walked round the node on an arc.
	  * Moves: ALONG a sidewalk leg to the far node's corner on the same side, or ACROSS a leg (no highway, no flyover,
	    nothing wider than Cross.MaxWidth, no short stub between two junctions) on a line Cross.Past outside the kerb of
	    the widest road beside it. A crossing that traffic turning in on the walk phase blocks every cycle is closed.
	  * A ped: a seeded walk of Route.MovesMin..MovesMax moves out from a start corner (spread evenly by sidewalk length),
	    the far rest, the same moves back, then standing at the start until the lap's period P is up. P is fixed per ped
	    (walking + rest + Cross.BudgetBase + Cross.Budget per crossing), so lap k starts at phase + k * P and anyone can
	    work out where a ped is at any time without history. A lap that waits longer than its budget is cut short by the
	    next one (the ped jumps to its start: PedController fades it).
	  * Crossing: the ped steps off at the earliest moment from its arrival (+ a seeded look where there are no lights)
	    when (1) at lights the crossed road is red for the whole walk with Cross.WalkLead / ClearBy to spare, and (2) no
	    traffic car's centre comes within Cross.Zone of the crossing line from Cross.Margin before it steps off until
	    Margin after it is across. (2) is exact interval arithmetic on the traffic timetable, worked out once per
	    (crossing, tour) at build: the stretches of each tour's polyline within the zone -> tour-time intervals (a wait at
	    a line included) -> every car's blocked times modulo its tour's period (its lag, slot and, for a follower, its gap).
	    No free moment within Cross.MaxWait: the ped stays at the kerb for the rest of the lap.

	API (the contract Controllers/PedController codes against)
	  Peds.build(RoadNetwork, trafficPlan) -> plan     sliced (hands the frame back every 10 ms when it can yield);
	                                                    cached per trafficPlan. plan = { peds = { ped }, n = number, ... }
	  ped = { id, run, speed, look (1..2^20, a stable seed for its looks), lo, hi (bounds of its route) }
	  Peds.at(plan, ped, t) -> (pos, dir, mode)        server time t; pos.Y = road level (node Y + ROAD_TOP); dir = unit flat
	                                                    heading; mode "walk" | "run" | "wait" | "rest" | "cross" | "crossrun"
	  Peds.near(plan, pos, radius, t) -> { ped }       peds within radius of pos at t (bounds first)
	Test hooks (Studio checks): plan.corners, plan.crossings, Peds.lap(plan, ped, k) -> that lap's schedule.

	PEDS EVERYWHERE 2026-11-24 (user: "add walking npcs in all cities like main one"; contract
	[update 2 tree\map-expansion\contracts\P1_walking_people_every_city.md). The plan is built in GROUPS:
	  * group 0 = the streets above (the Downtown grid + the Uptown chains), built first and exactly as before, ped for ped
	    (ids 1 .. PedConfig.Count, PedConfig.Seed);
	  * then one group per row of Shared/PedWalks (a GENERATED data module: per city, the chains with a real sidewalk
	    beside them and its width on each side, measured from the sidewalk parts by tools\p1_walks.py; never edit it by
	    hand). A group's peds have ids row.id x 1000 + 1 .. row.count and their own seed, so one city re-laid changes no
	    other city's people. A city leg is walked only on a side the data gives (chain L / R = left / right looking along
	    its node order) and not in that side's `off` list; it is never steeper than PedConfig.Walks.MaxGrade; a corner
	    with a highway leg, and so every crossing there (slip lanes), is left out; a ped's height follows its leg's
	    grade (the road's height under the walking line, not the node's), so it stands on graded streets.
	Peds.build makes group 0 only (as fast as before, SLICE 10 ms); the cities come ON DEMAND, one at a time, nearest
	first: Peds.pending(plan, camPos, keep) -> the nearest of the `keep` nearest cities (nil = all) not built yet,
	Peds.grow(plan, RN, trafficPlan, camPos, keep, slice) builds it in slices of `slice` s, Peds.surplus(plan, camPos,
	keep) -> a built city no longer among the `keep` nearest, Peds.drop(plan, row) lets it go (a phone keeps
	PedConfig.Walks.PhoneKeep cities). PedController calls them from its pick. Peds.near skips a whole city by its
	bounds first. Every ped is a pure function of its city's data, the traffic plan and the time: a city built late,
	again, or in another order is the same people.
	Peds.groupOf(id) -> the PedWalks row (or "core") a ped id belongs to, nil for an id no group has (WantedService).
	ROUND 3 (PEDS EVERYWHERE 2026-11-24; the user, told city people walked through kerb trees, poles and retaining walls:
	"Yes, fix them"): a city side walks its own BAND (PedWalks bl / br = { centre out from the kerb, half width }: a ped's
	Route.Lateral offset is scaled to the half width), clear of every trunk, pole, wall and post beside it; the corners and
	the crossing ends follow the bands; a crossing's line may be moved along its leg clear of a corner pole (PedWalks
	xShift). The generator (tools\p1_bands.py, p1_xshift.py, p1_walks.py) proves every piece with the Studio survey's own
	two tests (tools\p1_proof.py, p1_survey_port.py).
]]

local ChaseConfig = require(script.Parent:WaitForChild("ChaseConfig"))
local PedConfig = require(script.Parent:WaitForChild("PedConfig"))
local PedWalks = require(script.Parent:WaitForChild("PedWalks")) -- PEDS EVERYWHERE 2026-11-24

local Peds = {}

local SG = ChaseConfig.Traffic.Signal
local HALF = SG.Green + SG.Amber + SG.AllRed
local CYCLE = HALF * 2
local W, R, X = PedConfig.Walk, PedConfig.Route, PedConfig.Cross
local TIME_PAD = 0.05 -- s added round every blocked interval (float residue of the timetable's maths)

local V3 = Vector3.new
local abs, max, min, floor, sqrt = math.abs, math.max, math.min, math.floor, math.sqrt

-- The build hands the frame back every SLICE s when its thread can yield (as Traffic's breathe).
-- PEDS EVERYWHERE 2026-11-24: a city built on demand uses the slice its caller gives (PedController: Walks.ClientSlice,
-- 2 ms; the start's group 0 keeps SLICE), and every loop of a build breathes, so no piece of it runs whole in one frame.
-- Peds.slices (tests) = the longest stretch of work seen between two chances to yield, and where it ended.
-- A city's short slices also look ahead: they hand the frame back AHEAD s before their size is up, as the next stretch of
-- work (about 1 ms at most, measured) runs on past the check; group 0's 10 ms slices are cut as they always were.
local SLICE = 0.01
local slice = SLICE
local sliceStart = os.clock()
local lastMark = sliceStart
local AHEAD = 0.0007
local ahead = 0 -- AHEAD while a city builds, 0 for group 0
Peds.slices = { longest = 0, where = "", over1ms = 0 }
local function breathe(where: string?)
	local now = os.clock()
	local stretch = now - lastMark
	if stretch > Peds.slices.longest then
		Peds.slices.longest = stretch
		Peds.slices.where = where or "?"
	end
	if stretch > 0.001 then
		Peds.slices.over1ms += 1
	end
	lastMark = now
	if now - sliceStart + ahead >= slice and coroutine.isyieldable() then
		task.wait()
		sliceStart = os.clock()
		lastMark = sliceStart
	end
end
-- every n-th call of a tight inner loop only (os.clock is not free)
local function breatheEvery(i: number, n: number, where: string)
	if i % n == 0 then
		breathe(where)
	end
end

local function flatUnit(v: Vector3): Vector3
	local f = V3(v.X, 0, v.Z)
	return if f.Magnitude > 1e-6 then f.Unit else V3(0, 0, -1)
end

-- +90 / -90 degrees in the angle order the legs are sorted by (atan2(z, x))
local function left(u: Vector3): Vector3
	return V3(-u.Z, 0, u.X)
end
local function right(u: Vector3): Vector3
	return V3(u.Z, 0, -u.X)
end

-- index i with arr[i] <= x < arr[i+1] (n = #arr)
local function search(arr: { number }, x: number, n: number): number
	local lo, hi = 1, n - 1
	while lo < hi do
		local mid = (lo + hi + 1) // 2
		if arr[mid] <= x then
			lo = mid
		else
			hi = mid - 1
		end
	end
	return lo
end

-- Corner graph ----------------------------------------------------------------------------

-- A corner's walking point for a ped `lat` studs outside the walking lines: p . nA = oA + lat, p . nB = oB + lat.
-- A wide corner (SPLIT_ANGLE+: the outside of a bend, a straight side) has no meeting point near the node: a ped walks each
-- leg's line up to the node and round it on an arc (the sidewalk stops short of the junction, and past the node's end
-- there is none). `leg` = the leg the ped walks in or out by.
local SPLIT_ANGLE = math.rad(150)
local ARC_STEP = math.rad(30)

-- A ped's walking line along a leg: the leg's line + its own sideways offset, scaled by the leg's Route.Line share.
-- PEDS EVERYWHERE 2026-11-24: per SIDE of a leg (s = 1 its left, -1 its right: a city street may have a sidewalk on one
-- side only); a corner holds the two lines it is between (c.A's left side, c.B's right side). Group 0 has the same
-- numbers on both sides, so every line is the one it always was.
local function line(leg: any, s: number, lat: number): number
	return leg.oS[s] + lat * leg.lsS[s]
end
local function lineA(c: any, lat: number): number
	return c.oA + lat * c.lsA
end
local function lineB(c: any, lat: number): number
	return c.oB + lat * c.lsB
end

-- PEDS EVERYWHERE 2026-11-24: a graded group's heights. The road's height under a flat point on a leg: its edge's grade
-- from the junction (clamped to the edge), + ROAD_TOP. A corner's: the mean of its two legs' (the leg it is walked by
-- on a split corner).
local function legY(leg: any, p: Vector3): number
	local d = leg.oth - leg.j
	local L2 = d.X * d.X + d.Z * d.Z
	local f = if L2 > 1e-9 then math.clamp(((p.X - leg.j.X) * d.X + (p.Z - leg.j.Z) * d.Z) / L2, 0, 1) else 0
	return leg.j.Y + d.Y * f + leg.top
end
local function graded(c: any, p: Vector3, leg: any?): Vector3
	if not c.graded then
		return p
	end
	local y = if leg == c.A then legY(c.A, p) elseif leg == c.B then legY(c.B, p) else (legY(c.A, p) + legY(c.B, p)) / 2
	return V3(p.X, y, p.Z)
end

local function cornerPoint(c: any, lat: number, leg: any): Vector3
	if c.split then
		return graded(c, c.at + (if leg == c.A then c.nA * lineA(c, lat) else c.nB * lineB(c, lat)), if leg == c.A then c.A else c.B)
	end
	local nA, nB = c.nA, c.nB
	local oA, oB = lineA(c, lat), lineB(c, lat)
	local det = nA.X * nB.Z - nB.X * nA.Z
	return graded(c, c.at + V3((oA * nB.Z - oB * nA.Z) / det, 0, (nA.X * oB - nB.X * oA) / det), nil)
end

-- The walk round a split corner from one leg's line to the other's: the points after the first.
local function cornerTurn(c: any, lat: number, fromLeg: any, toLeg: any): { Vector3 }
	if not c.split or fromLeg == toLeg then
		return {}
	end
	local pts = {}
	local span = c.wedge - math.pi -- (the arc from nA round to nB; none for a wedge under 180 degrees)
	local m = if span > 0 then math.ceil(span / ARC_STEP) else 1
	local a0 = math.atan2(c.nA.Z, c.nA.X)
	for j = 1, m - 1 do
		local f = j / m
		local a = a0 + span * f
		local r = lineA(c, lat) + (lineB(c, lat) - lineA(c, lat)) * f
		table.insert(pts, graded(c, c.at + V3(math.cos(a) * r, 0, math.sin(a) * r), nil))
	end
	if fromLeg == c.B then
		local rev = {}
		for j = #pts, 1, -1 do
			table.insert(rev, pts[j])
		end
		pts = rev
	end
	table.insert(pts, cornerPoint(c, lat, toLeg))
	return pts
end

-- PEDS EVERYWHERE 2026-11-24: `grp` = a Shared/PedWalks row (nil = group 0: the City edges and the chains with a
-- `sidewalk`, exactly as before). The group's corners and crossings are appended to `corners` / `crossings` (ids = their
-- places there); the new ones are returned.
local function setOf(list: { any }?): { [any]: boolean }
	local s = {}
	for _, i in list or {} do
		s[i] = true
	end
	return s
end

local chainMaps: { [any]: { [string]: any } } = setmetatable({}, { __mode = "k" }) :: any -- RoadNetwork -> chain name -> chain
local function buildCorners(RN: any, grp: any?, plan: any): ({ any }, { any })
	local walkW: { [string]: number } = {} -- chain name -> sidewalk width
	local flyover: { [string]: boolean } = {}
	for _, ch in RN.Chains do
		if ch.sidewalk then
			walkW[ch.name] = ch.sidewalk
		end
		if ch.flyover then
			flyover[ch.name] = true
		end
	end
	-- a group's sidewalks per edge, in the edge's own a -> b frame: { [1] = left width, [-1] = right width }
	local sideW: { [any]: { [number]: number? } } = {}
	if grp then
		local byName = chainMaps[RN]
		if not byName then
			byName = {}
			for _, ch in RN.Chains do
				byName[ch.name] = ch
			end
			chainMaps[RN] = byName
		end
		local k = 0
		for name, row in grp.chains do
			local ch = byName[name]
			k += 1
			breatheEvery(k, 4, "chains")
			if ch then
				local offL, offR = setOf(row.offL), setOf(row.offR)
				for i = 1, #ch.nodes - 1 do
					local e = RN.edgeBetween(ch.nodes[i], ch.nodes[i + 1])
					if e and e.road == ch.name and e.kind ~= "highway" then
						local pa, pb = RN.Nodes[e.a], RN.Nodes[e.b]
						local flat = V3(pb.X - pa.X, 0, pb.Z - pa.Z).Magnitude
						if flat > 1e-6 and abs(pb.Y - pa.Y) / flat <= PedConfig.Walks.MaxGrade then
							-- (the chain's left is the edge's left when the edge runs the chain's way)
							local fwd = e.a == ch.nodes[i]
							local l = if offL[i] then nil else row.l
							local r = if offR[i] then nil else row.r
							if l or r then
								-- (ROUND 3: each side's walking band { centre out from the kerb, half width } clear of the kerb
								-- furniture, PedWalks bl / br; nil = the middle of the sidewalk, Route.Line.City)
								local bl = if l then row.bl else nil
								local br = if r then row.br else nil
								sideW[e] = if fwd then { [1] = l, [-1] = r, b1 = bl, b2 = br } else { [1] = r, [-1] = l, b1 = br, b2 = bl }
							end
						end
					end
				end
			end
		end
	end
	local function sidewalk(e: any): (number?, number?, any, any)
		if grp then
			local s = sideW[e]
			if s then
				return s[1], s[-1], s.b1, s.b2
			end
			return nil, nil, nil, nil
		end
		local w = if e.road == "City" then RN.SIDEWALK else walkW[e.road]
		return w, w, nil, nil
	end
	-- a group's corners ("node>leg A's far node>leg B's far node") and crossings ("node>crossed leg's far node") whose walk
	-- pieces the proof found off the sidewalk parts or on a carriageway (PedWalks noCorner / noCross)
	local noCorner, noCross = setOf(grp and grp.noCorner), setOf(grp and grp.noCross)
	local inSet: { [string]: boolean } = {}
	if grp then
		local k = 0
		for e in sideW do
			inSet[e.a], inSet[e.b] = true, true
			k += 1
			breatheEvery(k, 256, "node set")
		end
	else
		for _, e in RN.Edges do
			local wl, wr = sidewalk(e)
			if wl or wr then
				inSet[e.a], inSet[e.b] = true, true
			end
		end
	end
	local names = {}
	for name in inSet do
		table.insert(names, name)
		if grp then
			breatheEvery(#names, 256, "node list")
		end
	end
	breathe("node set")
	table.sort(names)
	breathe("sort nodes")

	local newCorners, newCrossings = {}, {}
	local legsAt: { [string]: { any } } = {}
	for _, name in names do
		local J = RN.Nodes[name]
		local legs = {}
		local hasHighway = false
		for _, a in RN.Adjacency[name] do
			if a.edge.kind == "highway" then
				hasHighway = true
			end
		end
		for _, a in RN.Adjacency[name] do
			local e = a.edge
			local u = flatUnit(RN.Nodes[a.node] - J)
			local wl, wr, bl, br = sidewalk(e)
			if e.b == name then
				wl, wr, bl, br = wr, wl, br, bl -- (seen from J = its b end, the edge's left is the leg's right)
			end
			local hw = e.width / 2
			-- where the walking line runs across the sidewalk (Uptown's planters fill its building half; a city's sidewalk
			-- parts are bare: down the middle, as Downtown)
			local share = if grp or e.road == "City" then R.Line.City else R.Line.Chain
			local leg = {
				edge = e,
				other = a.node,
				u = u,
				ang = math.atan2(u.Z, u.X),
				hw = hw,
				walkS = { [1] = wl ~= nil, [-1] = wr ~= nil },
				-- (a band: its centre, a ped's Route.Lateral offset scaled to its half width)
				oS = {
					[1] = if bl then hw + bl[1] elseif wl then hw + wl * share[1] else hw + X.NoWalkOut,
					[-1] = if br then hw + br[1] elseif wr then hw + wr * share[1] else hw + X.NoWalkOut,
				},
				lsS = { [1] = if bl then bl[2] / R.Lateral elseif wl then share[2] else 1, [-1] = if br then br[2] / R.Lateral elseif wr then share[2] else 1 }, -- share of a ped's Route.Lateral offset used
				-- (a group: nothing is crossed at a junction with a highway: its slip lanes)
				crossable = e.kind ~= "highway" and e.width <= X.MaxWidth and not flyover[e.road] and not (grp and hasHighway),
				highway = e.kind == "highway",
				side = {}, -- [1] = the corner on its left (+90), [-1] = on its right
				j = J,
				oth = RN.Nodes[a.node],
				top = RN.ROAD_TOP,
			}
			table.insert(legs, leg)
		end
		-- (a group: a dead end, as the towns' side streets: a stub leg straight on past its end, with the street's own
		-- walking lines swapped, gives each sidewalk a corner at the end, where a ped turns back; nothing is crossed there)
		if grp and #legs == 1 then
			local A = legs[1]
			local u = -A.u
			table.insert(legs, {
				other = "",
				u = u,
				ang = math.atan2(u.Z, u.X),
				hw = 0,
				walkS = { [1] = false, [-1] = false },
				oS = { [1] = A.oS[-1], [-1] = A.oS[1] },
				lsS = { [1] = A.lsS[-1], [-1] = A.lsS[1] },
				crossable = false,
				highway = false,
				stub = true,
				side = {},
				j = J,
				oth = J,
				top = RN.ROAD_TOP,
			})
			A.crossable = false
		end
		table.sort(legs, function(p, q)
			return if p.ang ~= q.ang then p.ang < q.ang else p.other < q.other
		end)
		legsAt[name] = legs
		breathe("corners")
		local n = #legs
		if n >= 2 then
			for i = 1, n do
				local A, B = legs[i], legs[i % n + 1]
				local wedge = (B.ang - A.ang) % (2 * math.pi)
				local oA, lsA, oB, lsB = A.oS[1], A.lsS[1], B.oS[-1], B.lsS[-1]
				-- (a split corner between walking lines at different distances, a street running on into a wider road with
				-- no sidewalk as D2 into the North road at D1, would take a ped round the node through the wider road: none;
				-- a group: no corner beside a highway, whose slip lanes cut it)
				if (A.walkS[1] or B.walkS[-1]) and not (wedge > SPLIT_ANGLE and (abs(oA - oB) > 1e-6 or lsA ~= lsB)) and not (grp and (A.highway or B.highway)) and not noCorner[name .. ">" .. A.other .. ">" .. B.other] then
					plan.nCorners += 1
					local c = { id = plan.nCorners, node = name, at = J + V3(0, RN.ROAD_TOP, 0), A = A, B = B, nA = left(A.u), nB = right(B.u), wedge = wedge, split = wedge > SPLIT_ANGLE, moves = {}, oA = oA, lsA = lsA, oB = oB, lsB = lsB, graded = grp ~= nil }
					plan.corners[c.id] = c
					table.insert(newCorners, c)
					A.side[1], B.side[-1] = c, c
				end
			end
		end
	end

	-- moves out of each corner: along a sidewalk leg, or across a leg
	for _, name in names do
		for i, A in legsAt[name] do
			if A.stub then
				continue -- (a dead end's stub: nothing is walked along or across it)
			end
			for _, s in { 1, -1 } do
				local c = A.side[s]
				if c and A.walkS[s] then
					-- the same side seen from the far node: its leg back here, the other way round
					for _, B in legsAt[A.other] or {} do
						if B.edge == A.edge and B.side[-s] then
							local to = B.side[-s]
							table.insert(c.moves, { to = to, leg = A, toLeg = B, len = (cornerPoint(to, 0, B) - cornerPoint(c, 0, A)).Magnitude })
						end
					end
				end
			end
			local c1, c2 = A.side[1], A.side[-1]
			local legs = legsAt[name]
			local n = #legs
			local nextLeg, prevLeg = legs[i % n + 1], legs[(i - 2) % n + 1]
			local d = max(nextLeg.hw, prevLeg.hw) + X.Past
			if grp and grp.xShift then
				-- (ROUND 3: a city crossing's line moved along its leg clear of a corner pole, PedWalks xShift)
				d += grp.xShift[name .. ">" .. A.other] or 0
			end
			-- the far junction's roads keep Past clear of the line too (a short stub between two junctions has no crossing)
			local farHw = 0
			for _, a in RN.Adjacency[A.other] do
				if a.edge ~= A.edge then
					farHw = max(farHw, a.edge.width / 2)
				end
			end
			-- (a group: nor a crossing of a leg steeper than Walks.MaxGrade)
			local steep = false
			if grp then
				local dv = A.oth - A.j
				local flat = V3(dv.X, 0, dv.Z).Magnitude
				steep = flat < 1e-6 or abs(dv.Y) / flat > PedConfig.Walks.MaxGrade
			end
			if A.crossable and not steep and not noCross[name .. ">" .. A.other] and c1 and c2 and c1 ~= c2 and A.edge.length - d >= farHw + X.Past then
				local J = c1.at
				if grp then
					J = V3(J.X, legY(A, J + A.u * d), J.Z) -- (the road's height at the crossing line)
				end
				local nrm = left(A.u)
				local reach1, reach2 = line(A, 1, R.Lateral), line(A, -1, R.Lateral)
				local x = {
					id = plan.nCrossings + 1,
					node = name,
					leg = A,
					d = d,
					mid = J + A.u * d,
					n = nrm,
					q0 = J + A.u * d + nrm * reach1, -- the crossing line, widest ped to widest ped (the zone's segment)
					q1 = J + A.u * d - nrm * reach2,
					lights = RN.signalOffset(name) ~= nil,
					offset = RN.signalOffset(name) or 0,
					phase = RN.signalPhase(name, A.other), -- the crossed approach (into this node from A.other)
					block = {},
				}
				plan.nCrossings += 1
				plan.crossings[x.id] = x
				table.insert(newCrossings, x)
				table.insert(c1.moves, { x = x.id, side = 1, to = c2, leg = A, toLeg = A })
				table.insert(c2.moves, { x = x.id, side = -1, to = c1, leg = A, toLeg = A })
			end
		end
		breathe()
	end
	return newCorners, newCrossings
end

-- Traffic on the crossings ----------------------------------------------------------------

-- The part [u0, u1] of segment P0 -> P1 within r of segment Q0 -> Q1 (flat), or nil: the line against the capsule
-- round Q (a rectangle and two discs; the union of the three intervals, the capsule being convex).
local function capsuleHit(p0: Vector3, p1: Vector3, q0: Vector3, q1: Vector3, r: number): (number?, number?)
	local dx, dz = p1.X - p0.X, p1.Z - p0.Z
	local lo, hi = math.huge, -math.huge
	-- the discs
	for _, q in { q0, q1 } do
		local fx, fz = p0.X - q.X, p0.Z - q.Z
		local a = dx * dx + dz * dz
		local b = 2 * (fx * dx + fz * dz)
		local c = fx * fx + fz * fz - r * r
		if a < 1e-12 then
			if c <= 0 then
				lo, hi = 0, 1
			end
		else
			local disc = b * b - 4 * a * c
			if disc >= 0 then
				local sq = sqrt(disc)
				lo, hi = min(lo, (-b - sq) / (2 * a)), max(hi, (-b + sq) / (2 * a))
			end
		end
	end
	-- the rectangle: along Q in [0, len], across in [-r, r] (Liang-Barsky)
	local ex, ez = q1.X - q0.X, q1.Z - q0.Z
	local len = sqrt(ex * ex + ez * ez)
	ex, ez = ex / len, ez / len
	local ax, az = p0.X - q0.X, p0.Z - q0.Z
	local a0, a1 = ax * ex + az * ez, dx * ex + dz * ez -- along(u) = a0 + a1 u
	local b0, b1 = -ax * ez + az * ex, -dx * ez + dz * ex -- across(u) = b0 + b1 u
	local t0, t1 = 0, 1
	local ok = true
	for _, lim in { { a1, a0, 0, len }, { b1, b0, -r, r } } do
		local k, c, l0, l1 = lim[1], lim[2], lim[3], lim[4]
		if abs(k) < 1e-12 then
			if c < l0 or c > l1 then
				ok = false
			end
		else
			local u0, u1 = (l0 - c) / k, (l1 - c) / k
			if u0 > u1 then
				u0, u1 = u1, u0
			end
			t0, t1 = max(t0, u0), min(t1, u1)
		end
	end
	if ok and t0 <= t1 then
		lo, hi = min(lo, t0), max(hi, t1)
	end
	lo, hi = max(lo, 0), min(hi, 1)
	if lo > hi then
		return nil, nil
	end
	return lo, hi
end

-- Tour time at which a car (of no lag, no gap) is first (first = true) / last at arc x: Traffic's carArc turned round.
local function arcTime(tour: any, x: number, first: boolean): number
	if x <= 0 then
		return 0
	elseif x >= tour.L then
		return tour.T
	end
	local cs, ct, vs = tour.cs, tour.ct, tour.vs
	local i = search(cs, x, tour.nV)
	local dx = x - cs[i]
	if dx < 1e-9 then
		if first then
			while i > 1 and cs[i] - cs[i - 1] < 1e-9 do -- (it arrived before its wait there)
				i -= 1
			end
		end
		return ct[i]
	end
	local Dt = ct[i + 1] - ct[i]
	local v0, v1 = vs[i], vs[i + 1]
	local acc = (v1 - v0) / Dt
	local dt = if abs(acc) < 1e-9 then dx / max(v0, 1e-6) else (-v0 + sqrt(max(0, v0 * v0 + 2 * acc * dx))) / acc
	return ct[i] + math.clamp(dt, 0, Dt)
end

-- Every crossing's blocked times: per tour near it, { T, iv = { a, b, a, b ... } } = the moments (mod T) some car of that
-- tour has its centre within the zone (a in [0, T), b may pass T).
-- (PEDS EVERYWHERE 2026-11-24: the cars by tour, worked out once per traffic plan, at group 0's build)
local tourCache: { [any]: any } = setmetatable({}, { __mode = "k" }) :: any
local function carsByTour(trafficPlan: any): any
	local tc = tourCache[trafficPlan]
	if tc then
		return tc
	end
	local reachMax = X.Zone
	local spread: { [any]: number } = {} -- a band car's sideways offset widens its tour's zone
	local carsOf: { [any]: { any } } = {}
	for k, car in trafficPlan.cars do
		local tour = car.tour
		spread[tour] = max(spread[tour] or 0, abs(car.off or 0))
		carsOf[tour] = carsOf[tour] or {}
		table.insert(carsOf[tour], car)
		reachMax = max(reachMax, X.Zone + abs(car.off or 0))
		breatheEvery(k, 256, "cars by tour")
	end
	tc = { spread = spread, carsOf = carsOf, reachMax = reachMax }
	tourCache[trafficPlan] = tc
	return tc
end

local function buildBlocks(trafficPlan: any, crossings: { any })
	local CELL = 64
	local tc = carsByTour(trafficPlan)
	local reachMax, spread, carsOf = tc.reachMax, tc.spread, tc.carsOf
	-- the grid cells round the crossings, then the tour segments in them
	local function key(cx: number, cz: number): number
		return cx * 65536 + cz
	end
	local want: { [number]: { any } } = {}
	for _, x in crossings do
		breathe("crossing cells")
		for cx = floor((min(x.q0.X, x.q1.X) - reachMax) / CELL), floor((max(x.q0.X, x.q1.X) + reachMax) / CELL) do
			for cz = floor((min(x.q0.Z, x.q1.Z) - reachMax) / CELL), floor((max(x.q0.Z, x.q1.Z) + reachMax) / CELL) do
				want[key(cx, cz)] = want[key(cx, cz)] or {}
			end
		end
	end
	breathe("crossing cells")
	for ti, tour in trafficPlan.tours do
		if carsOf[tour] then
			local px, pz = tour.px, tour.pz
			for i = 1, tour.nV - 1 do
				breatheEvery(i, 128, "tour cells")
				for cx = floor(min(px[i], px[i + 1]) / CELL), floor(max(px[i], px[i + 1]) / CELL) do
					for cz = floor(min(pz[i], pz[i + 1]) / CELL), floor(max(pz[i], pz[i + 1]) / CELL) do
						local list = want[key(cx, cz)]
						if list then
							table.insert(list, ti * 1048576 + i)
						end
					end
				end
			end
		end
		breathe("tour cells")
	end
	for _, x in crossings do
		local yc = x.mid.Y
		local seen: { [number]: boolean } = {}
		local arcs: { [number]: { { number } } } = {} -- tour index -> { {s0, s1} } within the zone
		for cx = floor((min(x.q0.X, x.q1.X) - reachMax) / CELL), floor((max(x.q0.X, x.q1.X) + reachMax) / CELL) do
			for cz = floor((min(x.q0.Z, x.q1.Z) - reachMax) / CELL), floor((max(x.q0.Z, x.q1.Z) + reachMax) / CELL) do
				breathe("crossing blocks: arcs")
				for j, k in want[key(cx, cz)] do
					breatheEvery(j, 16, "crossing blocks: arcs")
					if not seen[k] then
						seen[k] = true
						local ti, i = k // 1048576, k % 1048576
						local tour = trafficPlan.tours[ti]
						local py = tour.py
						-- (the overpass over a street is not on its crossing: Traffic.overlap ignores 8+ studs of height)
						if min(abs(py[i] - yc), abs(py[i + 1] - yc)) <= 10 then
							local p0 = V3(tour.px[i], 0, tour.pz[i])
							local p1 = V3(tour.px[i + 1], 0, tour.pz[i + 1])
							local u0, u1 = capsuleHit(p0, p1, x.q0, x.q1, X.Zone + (spread[tour] or 0))
							if u0 and u1 then
								local s0, seg = tour.cs[i], tour.cs[i + 1] - tour.cs[i]
								arcs[ti] = arcs[ti] or {}
								table.insert(arcs[ti], { s0 + u0 * seg, s0 + u1 * seg })
							end
						end
					end
				end
			end
		end
		local tis = {}
		for ti in arcs do
			table.insert(tis, ti)
		end
		table.sort(tis)
		for _, ti in tis do
			local tour = trafficPlan.tours[ti]
			local L, T = tour.L, tour.T
			local byGap: { [number]: { { number } } } = {} -- a car's gap -> tour-time intervals it is in the zone
			local raw = {}
			for k, car in carsOf[tour] do
				breatheEvery(k, 4, "crossing blocks: cars")
				local g = car.gap or 0
				local taus = byGap[g]
				if not taus then
					taus = {}
					-- a follower is in the zone while the drive it repeats is gap studs further on
					for _, a in arcs[ti] do
						local s0, s1 = a[1] + g, a[2] + g
						local pieces = if s0 >= L then { { s0 - L, s1 - L } } elseif s1 > L then { { s0, L }, { 0, s1 - L } } else { { s0, s1 } }
						for _, pc in pieces do
							table.insert(taus, { arcTime(tour, pc[1], true) - TIME_PAD, arcTime(tour, pc[2], false) + TIME_PAD })
						end
					end
					byGap[g] = taus
				end
				-- tau = (t - lag + o + slot * h) % T: the car is there at t = tau + c0 (mod T)
				local c0 = car.lag - tour.o - car.slot * tour.h
				for _, iv in taus do
					local a = (iv[1] + c0) % T
					table.insert(raw, { a, a + iv[2] - iv[1] })
				end
			end
			breathe("crossing blocks: before sort")
			table.sort(raw, function(p, q)
				return p[1] < q[1]
			end)
			breathe("crossing blocks: sort")
			local iv = {}
			for _, r in raw do
				local n = #iv
				if n > 0 and r[1] <= iv[n] then
					iv[n] = max(iv[n], r[2])
				else
					table.insert(iv, r[1])
					table.insert(iv, r[2])
				end
			end
			table.insert(x.block, { T = T, iv = iv })
			breathe("crossing blocks")
		end
		breathe("crossing blocks")
	end
end

-- The earliest step-off ts in [tmin, limit] for a walk of D seconds over crossing x (nil = none).
local function stepOff(x: any, tmin: number, limit: number, D: number): number?
	local M = X.Margin
	-- forbidden step-off times: (a - D - M, b + M) round every blocked interval [a, b] that meets [tmin - M, limit + D + M]
	local lo, hi = tmin - M, limit + D + M
	local forb = {}
	for _, b in x.block do
		local T, iv = b.T, b.iv
		for j = 1, #iv, 2 do
			local a, bb = iv[j], iv[j + 1]
			for k = math.ceil((lo - bb) / T), floor((hi - a) / T) do
				table.insert(forb, { a + k * T - D - M, bb + k * T + M })
			end
		end
	end
	table.sort(forb, function(p, q)
		return p[1] < q[1]
	end)
	-- at lights: the walk window of each cycle (the other phase's green; the crossed road red until ClearBy after the walk)
	local s0 = (1 - x.phase) * HALF - x.offset
	local wEnd = min(SG.Green, HALF - X.ClearBy - D)
	if x.lights and wEnd < X.WalkLead then
		return nil
	end
	local c = tmin
	local j = 1
	for _ = 1, 10000 do
		if x.lights then
			local m = floor((c - s0) / CYCLE)
			local ws, we = s0 + m * CYCLE + X.WalkLead, s0 + m * CYCLE + wEnd
			if c > we then
				c = ws + CYCLE
			elseif c < ws then
				c = ws
			end
		end
		if c > limit then
			return nil
		end
		while j <= #forb and forb[j][2] <= c do
			j += 1
		end
		local moved = false
		local k = j
		while k <= #forb and forb[k][1] < c do
			if forb[k][2] > c then
				c = forb[k][2]
				moved = true
			end
			k += 1
		end
		if not moved then
			return c
		end
	end
	return nil
end

-- A crossing where traffic turning in on the walk phase takes every chance (a turn each light cycle at the same moment)
-- would hold a ped at the kerb for good: tried by the slowest walker arriving TRY_COUNT times TRY_EVERY s apart, it must
-- be crossable within MaxWait every time, else no route uses it (x.open).
local TRY_COUNT, TRY_EVERY = 24, 37.7
local function tryCrossing(x: any): boolean
	local D = (line(x.leg, 1, R.Lateral) + line(x.leg, -1, R.Lateral)) / (W.Speed * (1 - W.Jitter))
	for k = 0, TRY_COUNT - 1 do
		breathe("try crossing")
		local ta = k * TRY_EVERY
		if not stepOff(x, ta, ta + X.MaxWait, D) then
			return false
		end
	end
	return true
end

-- Routes -----------------------------------------------------------------------------------

-- A ped's lap as steps: { kind = "walk" | "cross" | "rest", p0, p1, len, x (crossing id), along (a sidewalk move) }
local function routeSteps(plan: any, start: any, moves: { any }, lat: number, rest: number): { any }
	local steps = {}
	local function walk(p0: Vector3, p1: Vector3, along: boolean)
		local len = (p1 - p0).Magnitude
		if len > 0.01 then
			table.insert(steps, { kind = "walk", p0 = p0, p1 = p1, len = len, along = along })
		end
	end
	local function go(from: any, mv: any, side: number)
		local p0, p1 = cornerPoint(from, lat, mv.leg), cornerPoint(mv.to, lat, mv.toLeg)
		if not mv.x then
			walk(p0, p1, true)
			return
		end
		local x = plan.crossings[mv.x]
		-- (from the kerb on its own side to the kerb on the other: side 1 = from the leg's left)
		local o0, o1 = line(x.leg, side, lat), line(x.leg, -side, lat)
		local k0, k1 = x.mid + x.n * (o0 * side), x.mid - x.n * (o1 * side)
		walk(p0, k0, false)
		table.insert(steps, { kind = "cross", p0 = k0, p1 = k1, len = (k1 - k0).Magnitude, x = mv.x })
		walk(k1, p1, false)
	end
	-- round a split corner from the leg it came by to the leg it leaves by
	local function turn(c: any, fromLeg: any, toLeg: any)
		local p = cornerPoint(c, lat, fromLeg)
		for _, q in cornerTurn(c, lat, fromLeg, toLeg) do
			walk(p, q, false)
			p = q
		end
	end
	local at, came = start, nil
	local visited = { start }
	for _, mv in moves do
		if came then
			turn(at, came, mv.leg)
		end
		go(at, mv, mv.side or 0)
		at, came = mv.to, mv.toLeg
		table.insert(visited, at)
	end
	local far = cornerPoint(at, lat, came)
	table.insert(steps, { kind = "rest", p0 = far, p1 = far, len = 0, rest = rest })
	for i = #moves, 1, -1 do
		local mv = moves[i]
		turn(visited[i + 1], came, mv.toLeg)
		go(visited[i + 1], { to = visited[i], leg = mv.toLeg, toLeg = mv.leg, x = mv.x }, -(mv.side or 0))
		came = mv.leg
	end
	return steps
end

local function pickRoute(rng: Random, start: any): { any }
	local n = rng:NextInteger(R.MovesMin, R.MovesMax)
	local moves = {}
	local at, last = start, nil
	for _ = 1, n do
		local along, cross, back = {}, {}, nil
		for _, mv in at.moves do
			if last and mv.to == last.from and mv.x == last.x then
				back = mv
			elseif mv.x then
				if not (last and last.x) then
					table.insert(cross, mv)
				end
			else
				table.insert(along, mv)
			end
		end
		local mv
		if #cross > 0 and (#along == 0 or rng:NextNumber() < R.CrossShare) then
			mv = cross[rng:NextInteger(1, #cross)]
		elseif #along > 0 then
			mv = along[rng:NextInteger(1, #along)]
		elseif back and not back.x then
			mv = back -- (a dead end: back along the way it came)
		else
			break
		end
		table.insert(moves, { to = mv.to, leg = mv.leg, toLeg = mv.toLeg, x = mv.x, side = mv.side })
		last = { from = at, x = mv.x }
		at = mv.to
	end
	return moves
end

-- Build ------------------------------------------------------------------------------------

local cache: { [any]: any } = setmetatable({}, { __mode = "k" }) :: any

-- One group's corners, crossings and people, added to the plan (PEDS EVERYWHERE 2026-11-24: group 0 = grp nil, as the
-- whole plan was before; a PedWalks row's people get ids row.id x 1000 + i and their own seed). plan.groups[k] = the
-- group: name, id, row, peds, corners, crossings, bounds, walked length (studs of sidewalk side, each side once), open
-- crossings, build CPU seconds (tests).
local function addGroup(plan: any, RN: any, trafficPlan: any, grp: any?)
	local t0 = os.clock()
	local corners, crossings = buildCorners(RN, grp, plan)
	buildBlocks(trafficPlan, crossings)
	for _, x in crossings do
		x.open = tryCrossing(x)
		breathe("try crossings")
	end
	for k, c in corners do
		for j = #c.moves, 1, -1 do
			if c.moves[j].x and not plan.crossings[c.moves[j].x].open then
				table.remove(c.moves, j)
			end
		end
		breatheEvery(k, 64, "closed crossings")
	end

	-- start corners spread evenly over the sidewalks by length: ped i at (i - 0.5) / n of the whole length
	local sides, total = {}, 0
	for k, c in corners do
		for _, mv in c.moves do
			if not mv.x then
				total += mv.len
				table.insert(sides, { c = c, upTo = total })
			end
		end
		breatheEvery(k, 64, "sides")
	end
	local rng = Random.new(if grp then grp.seed else PedConfig.Seed)
	local count = if #sides > 0 then (if grp then grp.count else PedConfig.Count) else 0
	local base = if grp then grp.id * 1000 else 0
	breathe("sides")
	local g = { name = if grp then grp.name else "core", id = if grp then grp.id else 0, row = grp, peds = {}, cornerList = corners, crossingList = crossings, walked = total / 2, corners = #corners, crossings = #crossings, open = 0, lights = 0 }
	for _, x in crossings do
		if x.open then
			g.open += 1
			if x.lights then
				g.lights += 1
			end
		end
	end
	local si = 1
	for id = 1, count do
		local pos = (id - 0.5) / count * total
		while sides[si].upTo < pos do
			si += 1
		end
		local start = sides[si].c
		local run = rng:NextNumber() < W.RunShare
		local speed = (if run then W.RunSpeed else W.Speed) * (1 + W.Jitter * (2 * rng:NextNumber() - 1))
		local lat = R.Lateral * (2 * rng:NextNumber() - 1)
		local look = rng:NextInteger(1, 2 ^ 20)
		local moves = pickRoute(rng, start)
		breathe("people: route")
		local rest = R.Rest[1] + (R.Rest[2] - R.Rest[1]) * rng:NextNumber()
		local steps = routeSteps(plan, start, moves, lat, rest)
		local walkTime, nCross = 0, 0
		local lo, hi = steps[1].p0, steps[1].p0
		for _, st in steps do
			walkTime += st.len / speed
			if st.kind == "cross" then
				nCross += 1
			end
			lo, hi = lo:Min(st.p0):Min(st.p1), hi:Max(st.p0):Max(st.p1)
		end
		local P = walkTime + rest + X.BudgetBase + X.Budget * nCross
		table.insert(g.peds, {
			id = base + id,
			run = run,
			speed = speed,
			look = look,
			lo = lo,
			hi = hi,
			steps = steps,
			P = P,
			phase = rng:NextNumber() * P,
			seed = rng:NextInteger(1, 2 ^ 30),
		})
		g.lo = if g.lo then g.lo:Min(lo) else lo
		g.hi = if g.hi then g.hi:Max(hi) else hi
		breathe("people")
	end
	g.cpu = os.clock() - t0
	table.insert(plan.groups, g)
	for _, ped in g.peds do
		table.insert(plan.peds, ped)
	end
	plan.n = #plan.peds
	return g
end

function Peds.build(RN: any, trafficPlan: any): any
	local cached = cache[trafficPlan]
	if cached then
		return cached
	end
	slice = SLICE
	sliceStart = os.clock()
	lastMark = sliceStart
	local plan = { peds = {}, n = 0, corners = {}, crossings = {}, nCorners = 0, nCrossings = 0, groups = {}, pending = table.clone(PedWalks.Groups) }
	addGroup(plan, RN, trafficPlan, nil)
	cache[trafficPlan] = plan
	return plan
end

-- PEDS EVERYWHERE 2026-11-24: the cities are built ON DEMAND, after group 0, one at a time, nearest first, in slices
-- of the caller's size (PedController: Walks.ClientSlice), and each city may be dropped again (a phone keeps
-- Walks.PhoneKeep). Every ped is a pure function of its own city's data, the traffic plan and the time, so a city built
-- late, again, or in another order on another machine has exactly the people it would have had from the start.

-- flat distance from pos to a PedWalks row's box (the generator writes it: { x0, z0, x1, z1 })
local function boxDist(row: any, pos: Vector3): number
	local b = row.box
	local dx = max(b[1] - pos.X, 0, pos.X - b[3])
	local dz = max(b[2] - pos.Z, 0, pos.Z - b[4])
	return sqrt(dx * dx + dz * dz)
end

-- The cities that should be built for a camera at pos: the `keep` nearest (nil = every city), nearest first.
local function wanted(pos: Vector3, keep: number?): { any }
	local list = {}
	for _, row in PedWalks.Groups do
		table.insert(list, { row = row, d = boxDist(row, pos) })
	end
	table.sort(list, function(a, b)
		return a.d < b.d
	end)
	local out = {}
	for i = 1, min(#list, keep or #list) do
		out[i] = list[i].row
	end
	return out
end

-- The pending city to build next for a camera at pos (the nearest of the wanted ones not built), or nil.
-- pos nil = the next one in PedWalks' order (tests).
-- (a phone with `keep` cities built swaps one only for a city at least Walks.SwapMargin nearer than the farthest it keeps,
-- so a camera between two cities does not drop and rebuild them over and over)
function Peds.pending(plan: any, pos: Vector3?, keep: number?): any
	if not pos then
		return plan.pending[1]
	end
	local built, farthest = 0, 0
	for _, g in plan.groups do
		if g.row then
			built += 1
			farthest = max(farthest, boxDist(g.row, pos))
		end
	end
	for _, row in wanted(pos, keep) do
		if table.find(plan.pending, row) then
			if keep and built >= keep and boxDist(row, pos) + PedConfig.Walks.SwapMargin > farthest then
				return nil
			end
			return row
		end
	end
	return nil
end

-- A built city that is no longer wanted at pos (the farthest such), or nil: drop it before building another. Never one
-- within Walks.KeepNear of `here` (the camera itself, when pos is a point ahead of it): its people may be in sight.
function Peds.surplus(plan: any, pos: Vector3, keep: number?, here: Vector3?): any
	if not keep then
		return nil
	end
	local want = {}
	for _, row in wanted(pos, keep) do
		want[row] = true
	end
	local worst, worstD = nil, -1
	for _, g in plan.groups do
		if g.row and not want[g.row] and not (here and boxDist(g.row, here) <= PedConfig.Walks.KeepNear) then
			local d = boxDist(g.row, pos)
			if d > worstD then
				worst, worstD = g.row, d
			end
		end
	end
	return worst
end

-- Build one city into the plan (the row, or Peds.pending's pick), sliced at `sliceSeconds` (nil = SLICE). Returns it.
function Peds.grow(plan: any, RN: any, trafficPlan: any, pos: Vector3?, keep: number?, sliceSeconds: number?): any
	local row = Peds.pending(plan, pos, keep)
	if not row then
		return nil
	end
	table.remove(plan.pending, table.find(plan.pending, row))
	slice = sliceSeconds or SLICE
	sliceStart = os.clock()
	lastMark = sliceStart
	ahead = if slice < SLICE then AHEAD else 0
	local c0, x0 = plan.nCorners, plan.nCrossings
	local ok, err = pcall(addGroup, plan, RN, trafficPlan, row)
	slice = SLICE
	ahead = 0
	if not ok then
		-- (half a city is never shown: its people were not in plan.groups yet; its corners and crossings are let go)
		for id = c0 + 1, plan.nCorners do
			plan.corners[id] = nil
		end
		for id = x0 + 1, plan.nCrossings do
			plan.crossings[id] = nil
		end
		error(err)
	end
	return row
end

-- Drop a built city: its people, corners and crossings leave the plan (the collector frees them) and it is pending
-- again. Returns its group record (PedController lets go of any of its people it draws), or nil.
function Peds.drop(plan: any, row: any): any
	for i, g in plan.groups do
		if g.row == row then
			table.remove(plan.groups, i)
			for _, c in g.cornerList do
				plan.corners[c.id] = nil
			end
			for _, x in g.crossingList do
				plan.crossings[x.id] = nil
			end
			local peds = {}
			for _, gg in plan.groups do
				for _, ped in gg.peds do
					table.insert(peds, ped)
				end
			end
			plan.peds = peds
			plan.n = #peds
			table.insert(plan.pending, row)
			return g
		end
	end
	return nil
end

-- Test hook (PEDS EVERYWHERE 2026-11-24: the coverage / height proof walks every move of the corner graph, not only the
-- routes the people drew): the steps of a route of `moves` from corner `start` at sideways offset `lat`.
Peds.routeSteps = routeSteps

-- The group a ped id belongs to: "core" (group 0) or its PedWalks row; nil = no ped has that id (PEDS EVERYWHERE
-- 2026-11-24: WantedService checks a reported id without building anything).
function Peds.groupOf(id: number): any
	if id >= 1 and id <= PedConfig.Count then
		return "core"
	end
	local k, i = id // 1000, id % 1000
	for _, grp in PedWalks.Groups do
		if grp.id == k then
			return if i >= 1 and i <= grp.count then grp else nil
		end
	end
	return nil
end

-- Laps -------------------------------------------------------------------------------------

-- Lap k of a ped: pieces (times from the lap's start) t0 / t1 / p0 / p1 / mode / dir, plus overrun (it needs more than P)
-- and stuck (it gave up at a kerb).
function Peds.lap(plan: any, ped: any, k: number): any
	local start = ped.phase + k * ped.P
	local rng = Random.new((ped.seed + k * 7919) % 2147483647)
	local t0s, t1s, p0s, p1s, modes, dirs = {}, {}, {}, {}, {}, {}
	local waits = {}
	local u, dir = 0, V3(0, 0, -1)
	local stuck = false
	local function piece(dur: number, p0: Vector3, p1: Vector3, mode: string, d: Vector3)
		table.insert(t0s, u)
		table.insert(t1s, u + dur)
		table.insert(p0s, p0)
		table.insert(p1s, p1)
		table.insert(modes, mode)
		table.insert(dirs, d)
		u += dur
	end
	local moving = if ped.run then "run" else "walk"
	for _, st in ped.steps do
		if st.kind == "rest" then
			piece(st.rest, st.p0, st.p0, "rest", dir)
		else
			dir = flatUnit(st.p1 - st.p0)
			local D = st.len / ped.speed
			if st.kind == "cross" then
				local x = plan.crossings[st.x]
				local ta = start + u
				local tmin = if x.lights then ta else ta + X.Look[1] + (X.Look[2] - X.Look[1]) * rng:NextNumber()
				local ts = stepOff(x, tmin, ta + X.MaxWait, D)
				if not ts then
					stuck = true
					piece(max(ped.P - u, 0), st.p0, st.p0, "wait", dir)
					break
				end
				if ts > ta then
					piece(ts - ta, st.p0, st.p0, "wait", dir)
				end
				table.insert(waits, { x = st.x, wait = ts - ta, lights = x.lights })
				piece(D, st.p0, st.p1, if ped.run then "crossrun" else "cross", dir)
			else
				piece(D, st.p0, st.p1, moving, dir)
			end
		end
	end
	local overrun = u > ped.P
	if u < ped.P then
		local home = ped.steps[1].p0
		piece(ped.P - u, home, home, "rest", dir)
	end
	return { k = k, start = start, t0 = t0s, t1 = t1s, p0 = p0s, p1 = p1s, mode = modes, dir = dirs, n = #t0s, overrun = overrun, stuck = stuck, waits = waits, used = u }
end

function Peds.at(plan: any, ped: any, t: number): (Vector3, Vector3, string)
	local k = floor((t - ped.phase) / ped.P)
	local lap = ped.lapCache
	if not lap or lap.k ~= k then
		lap = Peds.lap(plan, ped, k)
		ped.lapCache = lap
	end
	local u = t - lap.start
	local t0 = lap.t0
	local i = lap.ix
	if not (i and t0[i] <= u and u < lap.t1[i]) then
		i = if u <= 0 then 1 else search(t0, u, lap.n + 1) -- (t0[n + 1] is nil: search never reads past n)
		lap.ix = i
	end
	local d = lap.t1[i] - t0[i]
	local a = if d > 1e-6 then math.clamp((u - t0[i]) / d, 0, 1) else 0
	return lap.p0[i]:Lerp(lap.p1[i], a), lap.dir[i], lap.mode[i]
end

-- PEDS EVERYWHERE 2026-11-24: a whole city's people are skipped by its bounds first, so the pick costs what it did
-- Downtown wherever the camera is. `lapBudget` (seconds; PedController: Walks.PickLaps) caps the new lap schedules
-- this call works out for a CITY's people (0.1 ms each: coming into a city, dozens are due at once): one whose lap is
-- not worked out yet once the budget is spent is left for the next pick (0.25 s later). Group 0 has no cap, as before.
function Peds.near(plan: any, pos: Vector3, radius: number, t: number, lapBudget: number?): { any }
	local out = {}
	local x, z = pos.X, pos.Z
	local c0 = os.clock()
	for _, g in plan.groups do
		local glo, ghi = g.lo, g.hi
		if glo and x >= glo.X - radius and x <= ghi.X + radius and z >= glo.Z - radius and z <= ghi.Z + radius then
			local capped = lapBudget ~= nil and g.row ~= nil
			for _, ped in g.peds do
				if x >= ped.lo.X - radius and x <= ped.hi.X + radius and z >= ped.lo.Z - radius and z <= ped.hi.Z + radius then
					if capped then
						local lap = ped.lapCache
						if not (lap and lap.k == floor((t - ped.phase) / ped.P)) and os.clock() - c0 > (lapBudget :: number) then
							continue
						end
					end
					local p = Peds.at(plan, ped, t)
					if (p - pos).Magnitude <= radius then
						table.insert(out, ped)
					end
				end
			end
		end
	end
	return out
end

return Peds
