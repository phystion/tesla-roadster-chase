--!strict
--[[
	RoadNetwork (map agent): every drivable road of the open world as data.

	The map builders lay asphalt from this file, and the GPS, minimap, traffic and police AI
	all read it, so they can never disagree. Pure data and maths: no Instances.

	Coordinates: ground is Y = 0. A node's Y is the ground level of the road there (the
	overpass rises to Y = 24); the driving surface is node.Y + ROAD_TOP.

	Nodes  = { [name] = Vector3 }
	Edges  = { Edge }, where an Edge is
	  { [1] = a, [2] = b, a = a, b = b,         -- node names (both forms, for old readers)
	    kind = "highway" | "road" | "dirt",
	    lanes = 2 | 6,                          -- total lanes, both directions
	    width = studs of surface,
	    speed = traffic cruise speed (studs/s),
	    bank = degrees at a, bank2 = degrees at b (+ raises the right side looking a -> b),
	    traffic = false on dead-end stubs (traffic generators should skip them; police may use them),
	    road = "Ring" | "City" | "North" | ... (display name),
	    index = position in Edges }
	Lanes: lane 1 is the leftmost looking from a to b. The right half (lanes/2+1 .. lanes)
	drives a -> b, the left half drives b -> a (right-hand traffic).

	Helpers
	  nearestNode(pos) -> name                    (3D, so the underpass and the overpass differ)
	  nearestOnRoad(pos) -> (point, a, b, edge)   (closest point on any edge centre line)
	  neighbours(name) -> { {node, edge, length, cost} }
	  path(from, to, opts?) -> {names}?           (A*, cost = travel seconds; opts.trafficOnly)
	  route(fromPos, toPos) -> {Vector3}          (node points from a position to a position)
	  edgeBetween(a, b) -> (edge?, forward)
	  edgeLength(edge) -> studs
	  laneOffset(edge, lane) -> studs right of the centre line (looking a -> b)
	  laneForward(edge, lane) -> true when the lane drives a -> b
	  edgeFrame(edge, t, lane?) -> CFrame         (t 0..1 from a to b; on the lane surface,
	                                               facing the lane's travel direction, banked)
	  edgeKind(a, b) -> kind                      (reference compatibility)
	  Traffic controls (2026-10-27; the lights and stop signs build/map/streetfurniture.lua placed):
	  Signals = {junction}                        (the junctions with lights)
	  signalOffset(jn) -> s                       (the poles' SignalOffset attribute)
	  signalPhase(jn, from) -> 0 | 1              (the poles' SignalPhase attribute)
	  approachControl(jn, from) -> "signal" | "stop" | nil
	  highwayJunction(jn) -> "ramps" | "bend" | "terminus" | nil   (how traffic may turn there)
	  trafficLanes(edge) -> {lane}                (lanes per direction AI traffic uses, 1 = inner)

	Chains = ordered polylines the builders lay as continuous ribbons (Ring is closed and has
	a gap at the old open drawbridge between RW_BS and RW_BN: build/map/bridgedeck.lua decks it
	over since 2026-10-27, and the edge RW_BS-RW_BN is the last one added; stunt pieces are not in
	the network).
	The coast (2026-10-20): chains Coast (6-lane highway loop outside the ring, RW_W ->
	west hills -> beach -> east side -> RE_E), Beach, Marina, and the suburb streets Maple,
	Oak, Elm, Birch, Pine. RoadNetwork.CoastBounds and RoadNetwork.coastZ(x) describe the
	beach stretch (the coast builders read them). RoadNetwork.WorldBounds {min, max},
	RoadNetwork.SeaLevel and RoadNetwork.shoreZ(x) describe the playable world (bounds.lua).
	2026-10-21: North and East are 4-lane boulevards (lanes = 4, width 52); Uptown (chains
	Grand, UptownNorth, UptownAve1, UptownAve3, UptownCrossW/E; RoadNetwork.Uptown) north of
	East; flyovers Skyway (CO_SK on the Coast -> over the ring's NE corner -> SKJ) and
	EastViaduct (RE_HS on the ring -> CO_HS on the Coast), elevated to 24 (node Y), chain flag
	flyover; West3 (A3 -> rail crossing -> DT_1, no AI traffic). Chains carry lanes /
	flyover / sidewalk / district when set.
]]

local RoadNetwork = {}

RoadNetwork.ROAD_TOP = 0.4
RoadNetwork.LANE_WIDTH = 11 -- highway lane
RoadNetwork.ROAD_WIDTH = 36 -- city street and connectors (2 lanes)
RoadNetwork.HIGHWAY_WIDTH = 66 -- ring (6 lanes)
RoadNetwork.DIRT_WIDTH = 28
RoadNetwork.SIDEWALK = 10
RoadNetwork.LANE_OFFSET = 9 -- city lane centre from the centre line (reference compatibility)
RoadNetwork.OVERPASS_HEIGHT = 24

RoadNetwork.Width = { highway = 66, road = 36, dirt = 28 }
RoadNetwork.Speed = { highway = 95, road = 60, dirt = 45 }
local MAX_SPEED = 95

local function flatUnit(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-6 then f.Unit else Vector3.new(0, 0, -1)
end

local V = Vector3.new
local Nodes: { [string]: Vector3 } = {}
RoadNetwork.Nodes = Nodes
local Edges: { any } = {}
RoadNetwork.Edges = Edges
local Chains: { any } = {}
RoadNetwork.Chains = Chains

local function node(name: string, x: number, y: number, z: number)
	assert(Nodes[name] == nil, "duplicate node " .. name)
	Nodes[name] = V(x, y, z)
end

local function addEdge(a: string, b: string, o: { [string]: any })
	assert(Nodes[a] and Nodes[b], "edge to unknown node " .. a .. "-" .. b)
	local kind = o.kind or "road"
	local e = {
		a, b, a = a, b = b,
		kind = kind,
		lanes = o.lanes or (if kind == "highway" then 6 else 2),
		width = o.width or RoadNetwork.Width[kind],
		speed = o.speed or RoadNetwork.Speed[kind],
		bank = o.bank or 0,
		bank2 = o.bank2 or 0,
		traffic = if o.traffic == false then false else true,
		road = o.road or "Road",
	}
	table.insert(Edges, e)
	e.index = #Edges
	return e
end

-- A named polyline of existing nodes: one edge per consecutive pair.
local function chain(name: string, list: { string }, o: { [string]: any })
	for i = 1, #list - 1 do
		local eo = table.clone(o)
		eo.road = name
		addEdge(list[i], list[i + 1], eo)
	end
	table.insert(Chains, {
		name = name, nodes = list, kind = o.kind or "road", width = o.width or RoadNetwork.Width[o.kind or "road"],
		lanes = o.lanes, flyover = o.flyover, sidewalk = o.sidewalk, district = o.district,
	})
end

----------------------------------------------------------------------------------------
-- City grid (the reference town, rethemed): 2-lane streets, 36 wide
----------------------------------------------------------------------------------------
local COLS = { A = -420, B = -160, C = 100, D = 360 }
local ROWS = { -360, -110, 140, 390 }
for c, x in COLS do
	for r, z in ROWS do
		node(c .. r, x, 0, z)
	end
end
node("V1", -30, 0, -360)
node("VG", -30, 0, -470) -- the premiere venue gate

local CITY = { kind = "road", speed = 55, road = "City" }
for r = 1, 4 do
	local row = if r == 1 then { "A1", "B1", "V1", "C1", "D1" } else { "A" .. r, "B" .. r, "C" .. r, "D" .. r }
	for i = 1, #row - 1 do
		addEdge(row[i], row[i + 1], CITY)
	end
end
for c in COLS do
	for r = 1, 3 do
		addEdge(c .. r, c .. (r + 1), CITY)
	end
end
addEdge("V1", "VG", CITY)

----------------------------------------------------------------------------------------
-- Ring highway: rounded rectangle, 6 lanes, banked corners, an overpass on the north
-- side (over the railway and the service road) and an open drawbridge on the west side.
-- Order: north straight eastward, then clockwise seen from above (the inside is on the right).
----------------------------------------------------------------------------------------
local RING = { W = -1250, E = 1550, N = -1150, S = 1050, R = 420 }
RoadNetwork.RingBounds = RING
local OVER = { riseFrom = -830, riseTo = -600, fallFrom = -460, fallTo = -220 }
RoadNetwork.Overpass = OVER

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

-- Ground level of the north straight at x (the overpass profile).
local function northY(x: number): number
	local h = RoadNetwork.OVERPASS_HEIGHT
	if x <= OVER.riseFrom or x >= OVER.fallTo then
		return 0
	elseif x < OVER.riseTo then
		return h * smooth((x - OVER.riseFrom) / (OVER.riseTo - OVER.riseFrom))
	elseif x <= OVER.fallFrom then
		return h
	else
		return h * smooth((OVER.fallTo - x) / (OVER.fallTo - OVER.fallFrom))
	end
end

local ringList: { { name: string, pos: Vector3, bank: number } } = {}
local ringCount = 0
local function ringNode(pos: Vector3, bank: number, name: string?)
	ringCount += 1
	local n = name or string.format("R%03d", ringCount)
	node(n, pos.X, pos.Y, pos.Z)
	table.insert(ringList, { name = n, pos = pos, bank = bank })
end

-- Straight from p0 to p1 (p1 excluded), with named pins (distance from p0 -> name),
-- extra break points and a max spacing.
local function straight(p0: Vector3, p1: Vector3, pins: { [number]: string }, maxStep: number, yAt: ((Vector3) -> number)?, breaks: { number }?)
	local len = (p1 - p0).Magnitude
	local dir = (p1 - p0).Unit
	local stops = { 0 }
	for d in pins do
		table.insert(stops, d)
	end
	for _, d in breaks or {} do
		table.insert(stops, d)
	end
	table.sort(stops)
	local out: { { d: number, name: string? } } = {}
	for i, d in stops do
		if i == 1 or d - stops[i - 1] > 1 then
			table.insert(out, { d = d, name = pins[d] })
		end
	end
	table.insert(out, { d = len })
	for i = 1, #out - 1 do
		local d0, d1 = out[i].d, out[i + 1].d
		-- never place a node inside the drawbridge gap (RW_BS -> RW_BN is one open span)
		local n = if out[i].name == "RW_BS" then 1 else math.max(1, math.ceil((d1 - d0) / maxStep))
		for k = 0, n - 1 do
			local d = d0 + (d1 - d0) * k / n
			local p = p0 + dir * d
			local y = if yAt then yAt(p) else 0
			ringNode(V(p.X, y, p.Z), 0, if k == 0 then out[i].name else nil)
		end
	end
end

-- Quarter arc (end excluded): centre, start angle direction function, 11 segments.
local CORNER_SEGMENTS = 11
local BANK = -5 -- outside is on the left, so the left side rises
local function corner(f: (number) -> Vector3)
	for k = 0, CORNER_SEGMENTS - 1 do
		local phi = (math.pi / 2) * k / CORNER_SEGMENTS
		local bank = if k == 0 then 0 elseif k == 1 or k == CORNER_SEGMENTS - 1 then BANK * 0.6 else BANK
		ringNode(f(phi), bank)
	end
end

local cNW, cNE, cSE, cSW = V(RING.W + RING.R, 0, RING.N + RING.R), V(RING.E - RING.R, 0, RING.N + RING.R), V(RING.E - RING.R, 0, RING.S - RING.R), V(RING.W + RING.R, 0, RING.S - RING.R)
local R = RING.R

-- North straight, eastward, with the overpass profile.
do
	local p0, p1 = V(cNW.X, 0, RING.N), V(cNE.X, 0, RING.N)
	local breaks = {}
	local function addRange(x0: number, x1: number, n: number)
		for k = 0, n do
			table.insert(breaks, (x0 + (x1 - x0) * k / n) - p0.X)
		end
	end
	-- ramps every ~14 studs (2026-10-20, "the road is bumpy"): fewer degrees per kink
	addRange(OVER.riseFrom, OVER.riseTo, 16)
	addRange(OVER.riseTo, OVER.fallFrom, 4)
	addRange(OVER.fallFrom, OVER.fallTo, 16)
	straight(p0, p1, { [-100 - p0.X] = "RN_SVC", [360 - p0.X] = "RN_N" }, 160, function(p)
		return northY(p.X)
	end, breaks)
end
corner(function(phi)
	return cNE + V(R * math.sin(phi), 0, -R * math.cos(phi))
end)
-- East straight, southward.
straight(V(RING.E, 0, cNE.Z), V(RING.E, 0, cSE.Z), { [-110 - cNE.Z] = "RE_E", [200 - cNE.Z] = "RE_HS" }, 160)
corner(function(phi)
	return cSE + V(R * math.cos(phi), 0, R * math.sin(phi))
end)
-- South straight, westward.
straight(V(cSE.X, 0, RING.S), V(cSW.X, 0, RING.S), { [cSE.X - 900] = "RS_P", [cSE.X - (-160)] = "RS_S" }, 160)
corner(function(phi)
	return cSW + V(-R * math.sin(phi), 0, R * math.cos(phi))
end)
-- West straight, northward: the open drawbridge over the canyon between RW_BS and RW_BN.
straight(V(RING.W, 0, cSW.Z), V(RING.W, 0, cNW.Z), {
	[cSW.Z - 450] = "RW_D",
	[cSW.Z - 280] = "RW_BS",
	[cSW.Z - 20] = "RW_BN",
	[cSW.Z - (-110)] = "RW_W",
}, 160)
corner(function(phi)
	return cNW + V(-R * math.cos(phi), 0, -R * math.sin(phi))
end)

-- Ring edges (closed loop, minus the drawbridge gap: its edge RW_BS -> RW_BN is added last, below,
-- now that a deck closes it). The stretches either side of the gap (RW_D..RW_BS, RW_BN..RW_W) were
-- dead ends with no AI traffic until 2026-10-27; with the deck AI traffic drives the whole Ring.
RoadNetwork.DrawbridgeGap = { "RW_BS", "RW_BN" }
do
	local names, banks = {}, {}
	for _, r in ringList do
		table.insert(names, r.name)
		banks[r.name] = r.bank
	end
	for i, r in ringList do
		local nxt = ringList[i % #ringList + 1]
		if r.name ~= "RW_BS" then -- RW_BS -> RW_BN: the bridge deck's edge, added last
			addEdge(r.name, nxt.name, { kind = "highway", road = "Ring", bank = r.bank, bank2 = nxt.bank })
		end
	end
	table.insert(Chains, { name = "Ring", nodes = names, kind = "highway", width = 66, closed = true, gapAfter = "RW_BS", banks = banks })
end

----------------------------------------------------------------------------------------
-- Connectors (2-lane asphalt) from the ring into the city, the venue drive, the park
-- boulevard through the stunt park, and the desert dirt roads.
----------------------------------------------------------------------------------------
-- North: ring -> D1, past the police HQ.
node("N1", 360, 0, -560)
node("N2", 360, 0, -760)
node("N3", 360, 0, -960)
chain("North", { "D1", "N1", "N2", "N3", "RN_N" }, { kind = "road", speed = 70, lanes = 4, width = 52 })

-- West: city A2 -> service road -> rail crossing -> desert -> ring.
node("W_SV", -520, 0, -110)
node("W_RX", -560, 0, -110) -- train-track crossing
node("W_2", -700, 0, -110)
node("W_DT", -850, 0, -110) -- desert detour junction
node("W_1", -1060, 0, -110) -- canyon jump road branches south here (not in the network)
chain("West", { "A2", "W_SV", "W_RX", "W_2", "W_DT", "W_1", "RW_W" }, { kind = "road", speed = 70 })

-- South: city B4 -> desert road -> ring.
node("S_1", -160, 0, 600)
node("S_DR", -160, 0, 800)
node("S_2", -160, 0, 930)
chain("South", { "B4", "S_1", "S_DR", "S_2", "RS_S" }, { kind = "road", speed = 70 })

-- East: city D2 -> car wash -> stunt park -> ring.
node("E_1", 470, 0, -110)
node("E_CW", 570, 0, -110) -- car wash lot
node("E_UA", 640, 0, -110) -- Uptown avenue 1
node("E_2", 770, 0, -110)
node("E_P", 900, 0, -110) -- park boulevard / Grand Avenue junction
node("E_3", 1050, 0, -110)
node("E_UC", 1200, 0, -110) -- Uptown avenue 3
node("E_4", 1380, 0, -110)
chain("East", { "D2", "E_1", "E_CW", "E_UA", "E_2", "E_P", "E_3", "E_UC", "E_4", "RE_E" }, { kind = "road", speed = 70, lanes = 4, width = 52 })

-- Park boulevard through the stunt park to the south ring.
node("P_1", 900, 0, 100)
node("P_2", 900, 0, 350)
node("P_3", 900, 0, 600)
node("P_4", 900, 0, 850)
chain("Park", { "E_P", "P_1", "P_2", "P_3", "P_4", "RS_P" }, { kind = "road", speed = 55 })

-- Venue drive: the premiere plaza's east lane (the stage's getaway side, StageAnchor -RightVector) out to the venue gate (no traffic).
node("VW2", 65, 0, -470)
node("VW1", 65, 0, -630)
chain("Venue", { "VG", "VW2", "VW1" }, { kind = "road", speed = 35, traffic = false })

-- Desert detour around the canyon (the way cops must go when you jump the drawbridge).
node("DT_1", -850, 0, 100)
node("DT_2", -850, 0, 300)
node("DT_3", -850, 0, 450)
node("DT_4", -1060, 0, 450)
chain("Detour", { "W_DT", "DT_1", "DT_2", "DT_3", "DT_4", "RW_D" }, { kind = "dirt" })

-- Desert road: detour -> rail crossing -> south connector.
node("DR_1", -850, 0, 620)
node("DR_2", -850, 0, 800)
node("DR_3", -560, 0, 800) -- second train-track crossing
node("DR_4", -360, 0, 800)
chain("Desert", { "DT_3", "DR_1", "DR_2", "DR_3", "DR_4", "S_DR" }, { kind = "dirt" })

-- Rail service road: west connector -> along the tracks -> under the overpass -> ring.
node("SV_1", -520, 0, -330)
node("SV_2", -520, 0, -560)
node("SV_3", -520, 0, -800)
node("SV_3B", -520, 0, -1000)
node("SV_U", -520, 0, -1150) -- under the overpass (hideout)
node("SV_4", -520, 0, -1290)
node("SV_5", -310, 0, -1290)
node("SV_6", -100, 0, -1290)
chain("Service", { "W_SV", "SV_1", "SV_2", "SV_3", "SV_3B", "SV_U", "SV_4", "SV_5", "SV_6", "RN_SVC" }, { kind = "dirt" })

----------------------------------------------------------------------------------------
-- The coast (fall expansion, 2026-10-20). The world grows south and east:
--   Coast   6-lane highway looping outside the ring (the Western Viaduct lifts its west side
--           30 studs over a valley; the east side runs through a tunnel): from RW_W west, round the west
--           hills, south to the shore, east along the beach in a gentle double S-curve,
--           north up the east side and back west to RE_E. Corners are radius-300 arcs
--           (nodes ~59 apart); the beach stretch has a node every 60 studs.
--   Beach   2-lane connector RS_S (ring south) -> suburbs -> the coast at x = -160.
--   Marina  2-lane connector RS_P (ring south, park boulevard) -> the coast at x = 900.
--   Maple, Oak (east-west), Elm, Birch (north-south) and Pine: the suburb streets between
--           the ring and the shore (x -900..-160, z 1550..1800); Pine runs on to the coast.
-- All junctions are T's (one chain passes through, the other ends there).
----------------------------------------------------------------------------------------
local COAST = { W = -2000, E = 3300, N = -110, Z = 2150, R = 300, AMP = 80 }
RoadNetwork.Viaduct = { x = -2000, z0 = 260, z1 = 520, z2 = 1480, z3 = 1740, h = 30 } -- Coast west side
RoadNetwork.Tunnel = { x = 3300, z0 = 600, z1 = 1100 } -- Coast east side, through Lighthouse Hill
COAST.X0 = COAST.W + COAST.R -- the beach stretch runs x X0..X1 at z = coastZ(x)
COAST.X1 = COAST.E - COAST.R
RoadNetwork.CoastBounds = COAST

-- Centre line of the beach stretch: two full waves, flat (heading due east) at both ends.
function RoadNetwork.coastZ(x: number): number
	local u = math.clamp((x - COAST.X0) / (COAST.X1 - COAST.X0), 0, 1)
	return COAST.Z + COAST.AMP * (1 - math.cos(u * 4 * math.pi)) / 2
end
local coastZ = RoadNetwork.coastZ

do
	local list = { "RW_W" }
	local count = 0
	local function cnode(p: Vector3, name: string?)
		count += 1
		local n = name or string.format("C%03d", count)
		node(n, p.X, p.Y, p.Z)
		table.insert(list, n)
	end
	-- points along a straight from a to b (a included, b excluded), at most `step` apart
	local function run(a: Vector3, b: Vector3, step: number, firstName: string?)
		local len = (b - a).Magnitude
		local n = math.max(1, math.ceil(len / step))
		for k = 0, n - 1 do
			cnode(a:Lerp(b, k / n), if k == 0 then firstName else nil)
		end
	end
	local SEG = 8 -- per quarter arc: 471 / 8 = 59 studs
	local function arc(f: (number) -> Vector3)
		for k = 0, SEG - 1 do
			cnode(f((math.pi / 2) * k / SEG))
		end
	end
	local R = COAST.R
	local ringW = Nodes.RW_W
	-- west from the ring (RW_W itself is the chain's first node)
	run(V(ringW.X - 150, 0, COAST.N), V(COAST.W + R, 0, COAST.N), 160)
	-- NW corner: heading west, turning south
	local c = V(COAST.W + R, 0, COAST.N + R)
	arc(function(phi)
		return c + V(-R * math.sin(phi), 0, -R * math.cos(phi))
	end)
	-- west side, southward: the Western Viaduct (DP VEXA style) carries it 30 studs up over
	-- the valley between z 520 and 1480, with 260-stud ramps either side (nodes every 80)
	local VIA = RoadNetwork.Viaduct
	local function viaY(z: number): number
		if z <= VIA.z0 or z >= VIA.z3 then
			return 0
		elseif z < VIA.z1 then
			return VIA.h * smooth((z - VIA.z0) / (VIA.z1 - VIA.z0))
		elseif z <= VIA.z2 then
			return VIA.h
		end
		return VIA.h * smooth((VIA.z3 - z) / (VIA.z3 - VIA.z2))
	end
	do
		-- 80 studs on the level, 16 on the ramps so each vertical kink is under ~1.5 degrees
		local z = COAST.N + R
		local zEnd = COAST.Z - R
		while z < zEnd - 1 do
			cnode(V(COAST.W, viaY(z), z))
			local onRamp = (z >= VIA.z0 - 1 and z < VIA.z1) or (z >= VIA.z2 - 1 and z < VIA.z3)
			z += if onRamp then 16 else math.min(80, math.max(16, (if z < VIA.z0 then VIA.z0 elseif z < VIA.z2 then VIA.z2 else zEnd) - z))
		end
	end
	-- SW corner: heading south, turning east
	c = V(COAST.X0, 0, COAST.Z - R)
	arc(function(phi)
		return c + V(-R * math.cos(phi), 0, R * math.sin(phi))
	end)
	-- the beach stretch: every 60 studs, plus exact junction points
	local JUNCTIONS = { [-900] = "CO_W", [-160] = "CO_B", [900] = "CO_M" }
	local xs = {}
	local x = COAST.X0
	while x < COAST.X1 - 1 do
		table.insert(xs, x)
		x += 60
	end
	for jx in JUNCTIONS do
		local i = 1
		while i <= #xs do
			if math.abs(xs[i] - jx) < 20 then
				table.remove(xs, i)
			else
				i += 1
			end
		end
		table.insert(xs, jx)
	end
	table.sort(xs)
	for _, xx in xs do
		cnode(V(xx, 0, coastZ(xx)), JUNCTIONS[xx])
	end
	-- SE corner: heading east, turning north
	c = V(COAST.X1, 0, COAST.Z - R)
	arc(function(phi)
		return c + V(R * math.sin(phi), 0, R * math.cos(phi))
	end)
	-- east side, northward (CO_HS: the East Viaduct from the ring joins here)
	run(V(COAST.E, 0, COAST.Z - R), V(COAST.E, 0, 300), 160)
	run(V(COAST.E, 0, 300), V(COAST.E, 0, COAST.N + R), 160, "CO_HS")
	-- NE corner: heading north, turning west
	c = V(COAST.E - R, 0, COAST.N + R)
	arc(function(phi)
		return c + V(R * math.cos(phi), 0, -R * math.sin(phi))
	end)
	-- north side, westward back to the ring at RE_E (CO_SK: the Uptown Skyway leaves here)
	run(V(COAST.E - R, 0, COAST.N), V(2960, 0, COAST.N), 160)
	run(V(2960, 0, COAST.N), V(Nodes.RE_E.X + 150, 0, COAST.N), 160, "CO_SK")
	cnode(V(Nodes.RE_E.X + 150, 0, COAST.N))
	table.insert(list, "RE_E")
	chain("Coast", list, { kind = "highway", speed = 95 })
end

-- Beach connector: ring south -> suburbs -> the coast at x = -160.
node("BC_1", -160, 0, 1300)
node("SB_1", -160, 0, 1550)
node("SB_2", -160, 0, 1800)
chain("Beach", { "RS_S", "BC_1", "SB_1", "SB_2", "CO_B" }, { kind = "road", speed = 70 })

-- Marina connector: ring south (park boulevard junction) -> the coast at x = 900.
node("MR_1", 900, 0, 1350)
node("MR_2", 900, 0, 1700)
chain("Marina", { "RS_P", "MR_1", "MR_2", "CO_M" }, { kind = "road", speed = 70 })

-- Suburb streets.
node("M1", -400, 0, 1550)
node("M2", -650, 0, 1550)
node("M3", -900, 0, 1550)
node("O1", -400, 0, 1800)
node("O2", -650, 0, 1800)
node("O3", -900, 0, 1800)
local SUBURB = { kind = "road", speed = 45 }
chain("Maple", { "SB_1", "M1", "M2", "M3" }, SUBURB)
chain("Oak", { "SB_2", "O1", "O2", "O3" }, SUBURB)
chain("Elm", { "M1", "O1" }, SUBURB)
chain("Birch", { "M2", "O2" }, SUBURB)
chain("Pine", { "M3", "O3", "CO_W" }, SUBURB)

----------------------------------------------------------------------------------------
-- Uptown and the flyovers (2026-10-21, user: "more like ramps that go to the side and up on
-- highway ... make roads go to city more. overall make the city bigger and more spread
-- out between both larger roads and more space between buildings").
--   Uptown   a new district north of the East boulevard (x 640..1480, z -110..-760): Grand
--            Avenue (x 900, 4 lanes) continues the park boulevard north from E_P; Uptown
--            North street (z -760, 4 lanes) runs from the North connector (N2) east to UC3;
--            avenues x 640 and x 1200 and the cross street z -420 (2 lanes, sidewalks).
--   Skyway   flyover from the Coast highway's north side (CO_SK) climbing north-west on piers,
--            over the ring's NE corner ~23 studs up, down onto Uptown North street (SKJ).
--   East Viaduct  from the ring's east straight (RE_HS) out over the eastern valley on
--            piers to the Coast highway's east side (CO_HS).
--   West 3   city row 3 (A3) west over a third rail crossing to the desert detour (DT_1).
-- Flyover chains are 2-lane roads with barriers and piers (chain flag flyover); the arterial
-- chains carry lanes = 4. A node's Y is the deck's ground level, as everywhere.
----------------------------------------------------------------------------------------
RoadNetwork.Uptown = { x0 = 640, x1 = 1480, z0 = -760, z1 = -110, cols = { 640, 900, 1200 }, rows = { -420, -760 } }
do
	local U = RoadNetwork.Uptown
	node("UA1", 640, 0, -420)
	node("UA3", 640, 0, -760)
	node("UB1", 900, 0, -420)
	node("UB3", 900, 0, -760)
	node("UC1", 1200, 0, -420)
	node("UC3", 1200, 0, -760)
	node("SKJ", 1240, 0, -760) -- Uptown North street hands over to the Skyway here
	local UP2 = { kind = "road", speed = 55, sidewalk = 12, district = "Uptown" }
	local UP4 = { kind = "road", speed = 60, lanes = 4, width = 52, sidewalk = 14, district = "Uptown" }
	chain("Grand", { "E_P", "UB1", "UB3" }, UP4)
	chain("UptownNorth", { "N2", "UA3", "UB3", "UC3", "SKJ" }, UP4)
	chain("UptownAve1", { "E_UA", "UA1", "UA3" }, UP2)
	chain("UptownAve3", { "E_UC", "UC1", "UC3" }, UP2)
	-- two chains so Grand Avenue passes through UB1 (crossing ribbons would z-fight)
	chain("UptownCrossW", { "UA1", "UB1" }, UP2)
	chain("UptownCrossE", { "UB1", "UC1" }, UP2)
	local _ = U
end

-- Smooth node runs for the flyovers: a Catmull-Rom curve through control points (XZ), a
-- node every `step` studs, Y from a height profile over the distance travelled.
local function smoothRun(prefix: string, ctrl: { Vector3 }, step: number, height: (number, number) -> number): { string }
	local pts = {}
	local n = #ctrl
	for i = 1, n - 1 do
		local p0 = ctrl[math.max(1, i - 1)]
		local p1, p2 = ctrl[i], ctrl[i + 1]
		local p3 = ctrl[math.min(n, i + 2)]
		local segs = 24
		for k = 0, segs - 1 do
			local t = k / segs
			local t2, t3 = t * t, t * t * t
			local p = 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3)
			table.insert(pts, p)
		end
	end
	table.insert(pts, ctrl[n])
	-- arc length, then resample every `step`
	local acc = { 0 }
	for i = 2, #pts do
		acc[i] = acc[i - 1] + (pts[i] - pts[i - 1]).Magnitude
	end
	local total = acc[#pts]
	local count = math.max(2, math.ceil(total / step))
	local names = {}
	local j = 1
	for k = 1, count - 1 do -- the ends are existing junction nodes
		local d = total * k / count
		if d < 45 or d > total - 45 then
			continue -- keep clear of the junctions: a highway end trims ~32 studs off
		end
		while acc[j + 1] < d do
			j += 1
		end
		local u = (d - acc[j]) / math.max(1e-6, acc[j + 1] - acc[j])
		local p = pts[j]:Lerp(pts[j + 1], u)
		local name = string.format("%s%02d", prefix, k)
		node(name, p.X, height(d, total), p.Z)
		table.insert(names, name)
	end
	return names
end

-- Skyway: Coast north side (CO_SK) -> over the ring's NE corner -> Uptown North street (UC3).
RoadNetwork.Skyway = { h = 24 }
do
	local H = RoadNetwork.Skyway.h
	local ctrl = {
		V(2960, 0, -110), V(2950, 0, -200), V(2880, 0, -340), V(2740, 0, -470), V(2540, 0, -580),
		V(2300, 0, -660), V(2040, 0, -720), V(1760, 0, -755), V(1560, 0, -760), V(1240, 0, -760),
	}
	-- climb over the first 520 studs, level, down over the last 360 (into Uptown)
	local names = smoothRun("SK", ctrl, 30, function(d, total)
		if d < 520 then
			return H * smooth(d / 520)
		elseif d > total - 360 then
			return H * smooth((total - d) / 360)
		end
		return H
	end)
	local list = { "CO_SK" }
	for _, nm in names do
		table.insert(list, nm)
	end
	table.insert(list, "SKJ")
	chain("Skyway", list, { kind = "road", speed = 75, flyover = true })
end

-- East Viaduct: ring east straight (RE_HS) -> over the eastern valley -> Coast east side (CO_HS).
RoadNetwork.EastViaduct = { h = 24 }
do
	local H = RoadNetwork.EastViaduct.h
	local ctrl = { V(1550, 0, 200), V(1700, 0, 200), V(2300, 0, 195), V(2900, 0, 205), V(3120, 0, 250), V(3300, 0, 300) }
	local names = smoothRun("EV", ctrl, 30, function(d, total)
		if d < 380 then
			return H * smooth((d - 40) / 340)
		elseif d > total - 360 then
			return H * smooth((total - d - 40) / 320)
		end
		return H
	end)
	local list = { "RE_HS" }
	for _, nm in names do
		table.insert(list, nm)
	end
	table.insert(list, "CO_HS")
	chain("EastViaduct", list, { kind = "road", speed = 75, flyover = true })
end

-- West 3: city row 3 west over a third rail crossing to the desert detour.
node("W3_1", -620, 0, 140)
node("W3_2", -760, 0, 120)
-- no AI traffic on it (with it, Traffic.build could not fit one tour: 0 dropped without)
chain("West3", { "A3", "W3_1", "W3_2", "DT_1" }, { kind = "road", speed = 55, traffic = false })

-- The drawbridge, closed (2026-10-27, user: "the bridge im on remove the gap and make it a bridge
-- across", "i dont like the red and white paint for it either it should just be road"): a flat road
-- deck spans the canyon between RW_BS and RW_BN (build/map/bridgedeck.lua), so cars, cops and routes
-- cross it. Added last so no other edge's index moves. AI traffic crosses it too (traffic session,
-- once the user had the 12 barrels on its approaches removed): the Ring is one loop for traffic, RW_D
-- and RW_W are ordinary highway junctions (highwayJunction "ramps"), no highway traffic turns round.
addEdge("RW_BS", "RW_BN", { kind = "highway", road = "Ring" })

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

-- The waterline z at column x: the sea is z > shoreZ(x) (terrain.lua carves it from here;
-- 150 studs past the Coast highway's sea edge, with a harbour basin biting 80 studs into the
-- shore at x 2250..2950).
function RoadNetwork.shoreZ(x: number): number
	local z = coastZ(math.clamp(x, COAST.X0, COAST.X1)) + 33 + 150
	if x > 2250 and x < 2950 then
		z -= 80 * math.sin(math.pi * (x - 2250) / 700)
	end
	return z
end
RoadNetwork.SeaLevel = -3 -- the sea's surface Y (terrain water top)

-- The playable world (build/map/bounds.lua puts invisible walls on these planes, 1020 studs
-- tall, so a rocket off the highway can't clear them). Server safety nets return any car
-- found outside, or below SeaLevel - 2 out at sea, to the nearest road.
-- MAP UPDATE (local copy): was { min = V(-2300, -60, -1550), max = V(3600, 960, 2950) } (RoadNetwork.Expansion.OldBounds)
RoadNetwork.WorldBounds = { min = V(-3700, -60, -4700), max = V(4700, 960, 2950) }

-- The boulevards' last stretch before a highway junction carries AI traffic in its outer lane
-- only (trafficLanes): one lane each way meets the highway's right-in / right-out junction. The
-- same where Summit Blvd (4 lanes) hands over to the 2-lane Skyway at SKJ (else a lane U-turns there).
for _, e in Edges do
	local a, b = e.a, e.b
	local pair = if a < b then a .. "|" .. b else b .. "|" .. a
	if pair == "N2|N3" or pair == "N3|RN_N" or pair == "E_4|E_UC" or pair == "E_4|RE_E" or pair == "SKJ|UC3" then
		e.trafficLanes = 1
	end
end

----------------------------------------------------------------------------------------
-- Lookup tables
----------------------------------------------------------------------------------------
local adjacency: { [string]: { any } } = {}
local edgeIndex: { [string]: any } = {}
for _, e in Edges do
	local len = (Nodes[e.a] - Nodes[e.b]).Magnitude
	e.length = len
	local cost = len / e.speed
	adjacency[e.a] = adjacency[e.a] or {}
	adjacency[e.b] = adjacency[e.b] or {}
	table.insert(adjacency[e.a], { node = e.b, edge = e, length = len, cost = cost })
	table.insert(adjacency[e.b], { node = e.a, edge = e, length = len, cost = cost })
	edgeIndex[e.a .. "|" .. e.b] = e
end
RoadNetwork.Adjacency = adjacency

local function toEdge(edge: any): any
	if type(edge) == "number" then
		return Edges[edge]
	end
	return edge
end

function RoadNetwork.edgeBetween(a: string, b: string): (any, boolean)
	local e = edgeIndex[a .. "|" .. b]
	if e then
		return e, true
	end
	e = edgeIndex[b .. "|" .. a]
	return e, false
end

function RoadNetwork.edgeKind(a: string, b: string): string
	local e = RoadNetwork.edgeBetween(a, b)
	return if e then e.kind else "road"
end

function RoadNetwork.edgeLength(edge: any): number
	return toEdge(edge).length
end

function RoadNetwork.neighbours(name: string): { any }
	return adjacency[name] or {}
end

function RoadNetwork.nearestNode(pos: Vector3): string
	local best, bestD = "A1", math.huge
	for name, p in Nodes do
		local d = (pos - p).Magnitude
		if d < bestD then
			best, bestD = name, d
		end
	end
	return best
end

-- Closest point on any edge centre line (3D). Returns point, a, b, edge.
function RoadNetwork.nearestOnRoad(pos: Vector3): (Vector3, string, string, any)
	local bestP, bestD, bestE = pos, math.huge, Edges[1]
	for _, e in Edges do
		local p1, p2 = Nodes[e.a], Nodes[e.b]
		local d = p2 - p1
		local t = math.clamp((pos - p1):Dot(d) / d:Dot(d), 0, 1)
		local q = p1 + d * t
		local dist = (pos - q).Magnitude
		if dist < bestD then
			bestP, bestD, bestE = q, dist, e
		end
	end
	return bestP, bestE.a, bestE.b, bestE
end

-- A* over the node graph; cost is travel time at each edge's speed.
function RoadNetwork.path(from: string, to: string, opts: { trafficOnly: boolean? }?): { string }?
	if not Nodes[from] or not Nodes[to] then
		return nil
	end
	if from == to then
		return { from }
	end
	local trafficOnly = opts and opts.trafficOnly
	local goal = Nodes[to]
	local open: { [string]: boolean } = { [from] = true }
	local came: { [string]: string } = {}
	local g: { [string]: number } = { [from] = 0 }
	local closed: { [string]: boolean } = {}
	while next(open) do
		local current, bestF = nil, math.huge
		for n in open do
			local f = g[n] + (Nodes[n] - goal).Magnitude / MAX_SPEED
			if f < bestF then
				current, bestF = n, f
			end
		end
		assert(current)
		if current == to then
			local out = { to }
			local c = to
			while came[c] do
				c = came[c]
				table.insert(out, 1, c)
			end
			return out
		end
		open[current] = nil
		closed[current] = true
		for _, link in adjacency[current] or {} do
			if not closed[link.node] and (not trafficOnly or link.edge.traffic) then
				local tentative = g[current] + link.cost
				if g[link.node] == nil or tentative < g[link.node] then
					came[link.node] = current
					g[link.node] = tentative
					open[link.node] = true
				end
			end
		end
	end
	return nil
end

-- How cars may turn at a node (2026-10-27, the median): where a road meets a highway
-- (highwayJunction) right in / right out only, U-turns only where a highway's traffic ends;
-- elsewhere anything but a U-turn (unless it is a dead end).
local hwjCache: { [string]: any } = {}
local function turnOk(prev: string, node: string, nxt: string, eIn: any, eOut: any): boolean
	local rule = hwjCache[node]
	if rule == nil then
		rule = RoadNetwork.highwayJunction(node) or false
		hwjCache[node] = rule
	end
	if not rule then
		return nxt ~= prev or #(adjacency[node] or {}) <= 1
	end
	local ah, bh = eIn.kind == "highway", eOut.kind == "highway"
	if nxt == prev then
		return rule == "terminus" and ah
	elseif rule == "terminus" then
		return true
	end
	local dIn, dOut = flatUnit(Nodes[node] - Nodes[prev]), flatUnit(Nodes[nxt] - Nodes[node])
	local ang = math.atan2(dIn:Cross(dOut).Y, dIn:Dot(dOut)) -- < 0 = right turn
	local straight, right = math.abs(ang) < 0.6, ang < -0.6
	if ah and bh then
		return straight or right or rule == "bend"
	elseif ah then
		return right or (rule == "bend" and straight)
	elseif bh then
		return right
	end
	return false
end

-- A* like path(), but only along turns turnOk allows: its states are (came from, node), so a
-- junction is entered knowing the way the car comes in. `prev` = the node the car comes from.
function RoadNetwork.pathTurns(from: string, to: string, prev: string?): { string }?
	if not Nodes[from] or not Nodes[to] then
		return nil
	end
	if from == to then
		return { from }
	end
	local goal = Nodes[to]
	local startKey = (prev or "") .. "|" .. from
	local open: { [string]: boolean } = { [startKey] = true }
	local nodeOf: { [string]: string } = { [startKey] = from }
	local prevOf: { [string]: string } = { [startKey] = prev or "" }
	local came: { [string]: string } = {}
	local g: { [string]: number } = { [startKey] = 0 }
	local closed: { [string]: boolean } = {}
	while next(open) do
		local cur, bestF = nil, math.huge
		for k in open do
			local f = g[k] + (Nodes[nodeOf[k]] - goal).Magnitude / MAX_SPEED
			if f < bestF then
				cur, bestF = k, f
			end
		end
		assert(cur)
		open[cur] = nil
		closed[cur] = true
		local n = nodeOf[cur]
		if n == to then
			local out = { to }
			local k = cur
			while came[k] do
				k = came[k]
				table.insert(out, 1, nodeOf[k])
			end
			return out
		end
		local p = prevOf[cur]
		local eIn = if p ~= "" then (RoadNetwork.edgeBetween(p, n)) else nil
		for _, link in adjacency[n] or {} do
			if p == "" or not eIn or turnOk(p, n, link.node, eIn, link.edge) then
				local key = n .. "|" .. link.node
				if not closed[key] then
					local tentative = g[cur] + link.cost
					if g[key] == nil or tentative < g[key] then
						g[key] = tentative
						came[key] = cur
						nodeOf[key] = link.node
						prevOf[key] = n
						open[key] = true
					end
				end
			end
		end
	end
	return nil
end

-- The lane a car keeps to on the right (patrolling police): studs right of a road's centre line
-- to the middle of the first lane right of it (a street's only lane; a highway's lane 1, where AI
-- traffic drives too since 2026-10-27: PoliceService.patrolSpeed keeps a patrol at its speed there).
function RoadNetwork.rightLaneOffset(edge: any): number
	local e = toEdge(edge)
	return e.width / math.max(1, e.lanes) * 0.5
end

-- Points (node positions) from a position to a position along the roads. With `heading` (the
-- driver's look; police autopilot) a route on a highway starts toward the node ahead, ends on
-- the target's carriageway, takes only the turns junctions allow (pathTurns) and keeps right:
-- each point on a highway moves onto the carriageway it drives. keepLane (patrolling police,
-- 2026-10-27, user: "make poliece when driving on street drive on right side and within lines,
-- obviously if there are not chasing you or someone"): on every road the route starts toward the
-- node ahead (no U-turn) and each point moves into the lane right of the middle (rightLaneOffset).
function RoadNetwork.route(fromPos: Vector3, toPos: Vector3, heading: Vector3?, keepLane: boolean?): { Vector3 }
	local _, a1, b1, e1 = RoadNetwork.nearestOnRoad(fromPos)
	local q2, a2, b2, e2 = RoadNetwork.nearestOnRoad(toPos)
	local starts, ends = { a1, b1 }, { a2, b2 }
	local prevOf: { [string]: string } = { [a1] = b1, [b1] = a1 }
	if heading and (keepLane or e1.kind == "highway") then
		starts = { if (Nodes[b1] - Nodes[a1]):Dot(flatUnit(heading)) >= 0 then b1 else a1 }
	end
	if heading and e2.kind == "highway" and not keepLane then
		-- a target right of a2 -> b2 is on the carriageway driven a2 -> b2: arrive through a2
		local side = (toPos - q2):Dot(flatUnit(Nodes[b2] - Nodes[a2]):Cross(Vector3.yAxis))
		ends = { if side >= 0 then a2 else b2 }
	end
	local bestList, bestLen = nil, math.huge
	for _, s in starts do
		for _, t in ends do
			local p = if heading then (RoadNetwork.pathTurns(s, t, prevOf[s]) or RoadNetwork.path(s, t)) else RoadNetwork.path(s, t)
			if p then
				local len = (Nodes[s] - fromPos).Magnitude
				for i = 1, #p - 1 do
					len += (Nodes[p[i]] - Nodes[p[i + 1]]).Magnitude
				end
				len += (Nodes[t] - toPos).Magnitude
				if len < bestLen then
					bestLen, bestList = len, p
				end
			end
		end
	end
	local pts = {}
	for _, n in bestList or {} do
		table.insert(pts, Nodes[n])
	end
	if heading and bestList then
		-- keep right: in the lane right of the middle (keepLane), else on a highway's carriageway
		for i, n in bestList do
			local before = if i > 1 then Nodes[bestList[i - 1]] else fromPos
			local after = if i < #bestList then Nodes[bestList[i + 1]] else toPos
			local eIn = if i > 1 then (RoadNetwork.edgeBetween(bestList[i - 1], n)) else e1
			local eOut = if i < #bestList then (RoadNetwork.edgeBetween(n, bestList[i + 1])) else nil
			if keepLane then
				local din, dout = Nodes[n] - before, after - Nodes[n]
				din, dout = V(din.X, 0, din.Z), V(dout.X, 0, dout.Z)
				local d = (if din.Magnitude > 1 then din.Unit else Vector3.zero) + (if dout.Magnitude > 1 then dout.Unit else Vector3.zero)
				local e = eOut or eIn
				if e and d.Magnitude > 0.1 then
					pts[i] = pts[i] + d.Unit:Cross(Vector3.yAxis) * RoadNetwork.rightLaneOffset(e)
				end
			else
				local e = if eOut and eOut.kind == "highway" then eOut elseif eIn and eIn.kind == "highway" then eIn else nil
				if e then
					pts[i] = RoadNetwork.carriagewayPoint(e, pts[i], flatUnit(Nodes[n] - before) + flatUnit(after - Nodes[n]))
				end
			end
		end
	end
	-- slip roads: a turn between a highway and a road with slip roads drives the ramp's curve,
	-- not through the junction (its old mouth is closed by a barrier)
	if heading and bestList then
		local turns = RoadNetwork.slipTurns()
		local out = {}
		for i, n in bestList do
			local pv = bestList[i - 1] or (if i == 1 then prevOf[n] else nil)
			local nx = bestList[i + 1] or (if i == #bestList then (if n == a2 then b2 elseif n == b2 then a2 else nil) else nil)
			local curve = if pv and nx then turns[pv .. ">" .. n .. ">" .. nx] else nil
			if curve then
				table.move(curve, 1, #curve, #out + 1, out)
			else
				table.insert(out, pts[i])
			end
		end
		pts = out
	end
	table.insert(pts, toPos)
	-- drop a first node that is behind us (already past it on the same edge)
	if #pts >= 2 then
		local d1 = (pts[1] - fromPos).Magnitude
		local d12 = (pts[2] - pts[1]).Magnitude
		local d2 = (pts[2] - fromPos).Magnitude
		if d2 < d12 and d1 < d12 then
			table.remove(pts, 1)
		end
	end
	return pts
end

----------------------------------------------------------------------------------------
-- Traffic controls (2026-10-27, user: "Make npc cars stop at red lights and go on green, and
-- also stop and slowly turn on stop signs"). The same rules build/map/streetfurniture.lua used
-- to place the poles, so AI traffic (Shared/Traffic) obeys exactly what players see; the lights'
-- timing is ChaseConfig.Traffic.Signal (TrafficSignalController).
----------------------------------------------------------------------------------------
RoadNetwork.Signals = { "A2", "A3", "B2", "B3", "B4", "C2", "C3", "D1", "D2", "E_P", "E_UA", "E_UC", "N2", "UA3", "UB1", "UB3", "UC3", "SB_1", "SB_2" }
local signalIndex: { [string]: number } = {}
for i, n in RoadNetwork.Signals do
	signalIndex[n] = i
end

-- Seconds added to server time at a junction with lights (so junctions don't all switch
-- together): the poles' SignalOffset attribute.
function RoadNetwork.signalOffset(jn: string): number?
	local i = signalIndex[jn]
	return if i then (i * 7.3) % 33 else nil
end

-- The light phase of the approach into junction jn from neighbour node `from`: 0 = the axis of
-- jn's first neighbour, 1 = the crossing one (opposing approaches share a phase); the poles'
-- SignalPhase attribute.
function RoadNetwork.signalPhase(jn: string, from: string): number
	local adj = adjacency[jn]
	local c = Nodes[jn]
	local ref = flatUnit(Nodes[adj[1].node] - c)
	local d = flatUnit(Nodes[from] - c)
	return if math.abs(d:Dot(ref)) > 0.7 then 0 else 1
end

-- What controls the approach into junction jn from neighbour `from`: "signal" (lights), "stop"
-- (a stop sign: every approach without a straight-through partner at a 3+ way junction, and every
-- road or ramp end where it joins a highway) or nil.
function RoadNetwork.approachControl(jn: string, from: string): string?
	if signalIndex[jn] then
		return "signal"
	end
	local adj = adjacency[jn]
	if not adj or #adj < 3 then
		return nil
	end
	local approach, highway = nil, false
	for _, a in adj do
		if a.edge.kind == "highway" then
			highway = true
		end
		if a.node == from then
			approach = a.edge
		end
	end
	if not approach then
		return nil
	end
	if highway then
		-- (a road with slip roads merges onto the highway: no stop sign)
		return if approach.kind ~= "highway" and not RoadNetwork.isSlipSide(jn, from) then "stop" else nil
	end
	local d = flatUnit(Nodes[from] - Nodes[jn])
	for _, b in adj do
		if b.node ~= from and flatUnit(Nodes[b.node] - Nodes[jn]):Dot(d) < -0.9 then
			return nil
		end
	end
	return "stop"
end

-- How traffic may turn where a road meets a highway (2026-10-27, user: "For the intersection
-- between highway and street, cars can not go straight. instead if cars want to go out make it
-- so its an exit"; a median runs down the highways' middle): "ramps" = right in / right out only
-- (no left turns, no U-turns, nothing straight across), "bend" = the highway turns here (two
-- highways meeting at an angle with no third one; RW_W was one until the drawbridge was decked
-- over on 2026-10-27), "terminus" = the highway's traffic ends here (cars turn round; RW_D was one
-- while the drawbridge was open, so the median stopped short of it). nil = no highway.
function RoadNetwork.highwayJunction(jn: string): string?
	local hw, other = {}, 0
	for _, a in adjacency[jn] or {} do
		if a.edge.traffic then
			if a.edge.kind == "highway" then
				table.insert(hw, flatUnit(Nodes[a.node] - Nodes[jn]))
			else
				other += 1
			end
		end
	end
	if #hw == 0 then
		return nil
	elseif #hw == 1 then
		return if other > 0 then "terminus" else nil
	elseif #hw == 2 and hw[1]:Dot(hw[2]) > -0.9 then
		return "bend"
	end
	return if other > 0 or #hw > 2 then "ramps" else nil
end

-- Lanes (per direction, 1 = next to the centre line) AI traffic drives on: every lane (the
-- highways' three are one band in Shared/Traffic since 2026-10-27, user: "put highway cars in all
-- 3 lanes"; they kept lanes 2 / 3 and left lane 1 free before) except where an edge is flagged
-- trafficLanes = 1: only its outer lane (the boulevards' last stretch before a highway junction).
function RoadNetwork.trafficLanes(edge: any): { number }
	local e = toEdge(edge)
	local n = math.max(1, e.lanes // 2)
	if e.trafficLanes == 1 then
		return { n }
	end
	local out = {}
	for i = 1, n do
		out[i] = i
	end
	return out
end

-- The grass median down the highways' middle (2026-10-27, build/map/median.lua lays it; user: "in
-- the center of the highway add this boarder between the streets", then "the middle is way too
-- wide. should not be a cars length": 23 -> 9 studs): from -Half to +Half, from Start studs past
-- RW_W to TerminusPad short of RW_D on the Ring and to CoastEndPad short of RE_E on the Coast,
-- outside the Coast tunnel (+-TunnelPad). The rest of the old inner lane is an inner shoulder: its
-- dashed line at +-EdgeLine is painted solid. Lane = the middle of a carriageway (between traffic
-- lanes 2 and 3), studs from the centre line.
RoadNetwork.Median = { Half = 4.5, EdgeLine = 11, Start = 50, TerminusPad = 55, CoastEndPad = 47, TunnelPad = 40, Lane = 22 }

-- Where a car heading `dir` drives when `point` is on a highway's centre line (the median is
-- there): the middle of its own carriageway (right-hand traffic). Other roads: the point itself.
function RoadNetwork.carriagewayPoint(edge: any, point: Vector3, dir: Vector3): Vector3
	local e = if edge then toEdge(edge) else nil
	if not e or e.kind ~= "highway" then
		return point
	end
	local f = Vector3.new(dir.X, 0, dir.Z)
	if f.Magnitude < 1e-3 then
		return point
	end
	return point + f.Unit:Cross(Vector3.yAxis) * RoadNetwork.Median.Lane
end

function RoadNetwork.laneOffset(edge: any, lane: number): number
	local e = toEdge(edge)
	local w = e.width / e.lanes
	return (lane - (e.lanes + 1) / 2) * w
end

function RoadNetwork.laneForward(edge: any, lane: number): boolean
	local e = toEdge(edge)
	return lane > e.lanes / 2
end

-- CFrame on the driving surface at fraction t (0..1 from a to b) of the edge, on the lane
-- (default: the first a -> b lane), facing the lane's travel direction, rolled by the bank.
function RoadNetwork.edgeFrame(edge: any, t: number, lane: number?): CFrame
	local e = toEdge(edge)
	local l = lane or (e.lanes // 2 + 1)
	local pa, pb = Nodes[e.a], Nodes[e.b]
	local top = V(0, RoadNetwork.ROAD_TOP, 0)
	local p = pa:Lerp(pb, t) + top
	local bank = math.rad(e.bank + (e.bank2 - e.bank) * t)
	local base = CFrame.lookAt(p, p + (pb - pa)) * CFrame.Angles(0, 0, bank)
	local cf = base * CFrame.new(RoadNetwork.laneOffset(e, l), 0, 0)
	if not RoadNetwork.laneForward(e, l) then
		cf = cf * CFrame.Angles(0, math.pi, 0)
	end
	return cf
end

----------------------------------------------------------------------------------------
-- Slip roads where a road meets a highway (2026-10-27, user: "if cars want to go out make it
-- so its an exit and not an intersection between highway"). Per side (node + the road's
-- neighbour `street`, or the road's chain name `road`): the highway's curb lane leaves `exit`
-- studs before the node and curves into the road (reaching its lane `reach` studs along it);
-- the road's lane curves out and joins the curb lane `merge` studs after the node. lanes = 2:
-- both of the highway's traffic lanes turn (the Coast meeting the Ring). Lengths are capped
-- to 80 % of the edges they run on. build/map/sliproads.lua lays the asphalt along
-- slipCurves(), Shared/Traffic drives exactly those curves (and stops at no sign there), police
-- routes follow them. RW_W (the bend) and RW_D (the Ring's traffic end) keep their junctions.
----------------------------------------------------------------------------------------
-- OFF since 2026-10-27 (user: "okay some change of plans, no middle section, revert to prior map,
-- new npcs is fine"): no slip roads, roads join the highways at their junctions again (stop sign,
-- right in / right out). The sides as built: RoadNetwork.SlipRoadsBuilt; SlipRoads = SlipRoadsBuilt
-- (+ build/map/sliproads.lua) brings them back.
RoadNetwork.SlipRoads = {}
local SLIP_ROADS_BUILT = {
	{ node = "RN_SVC", street = "SV_6", exit = 96, merge = 90, reach = 70 },
	{ node = "RN_N", street = "N3", exit = 110, merge = 25, reach = 80 }, -- (merge: the apron jump starts 28 past it)
	{ node = "RE_E", street = "E_4", exit = 95, merge = 110, reach = 80 }, -- (exit: clear of the east wall's flare)
	{ node = "RE_E", road = "Coast", exit = 110, merge = 110, reach = 105, lanes = 2 },
	{ node = "RE_HS", road = "EastViaduct", exit = 100, merge = 110, reach = 45 },
	{ node = "RS_P", street = "P_4", exit = 90, merge = 110, reach = 75 },
	{ node = "RS_P", street = "MR_1", exit = 110, merge = 90, reach = 75 },
	{ node = "RS_S", street = "S_2", exit = 110, merge = 100, reach = 75 },
	{ node = "RS_S", street = "BC_1", exit = 100, merge = 110, reach = 75 },
	{ node = "CO_W", street = "O3", exit = 46, merge = 46, reach = 70 },
	{ node = "CO_B", street = "SB_2", exit = 46, merge = 46, reach = 70 },
	{ node = "CO_M", street = "MR_2", exit = 46, merge = 46, reach = 70 },
	{ node = "CO_HS", road = "EastViaduct", exit = 85, merge = 110, reach = 45 },
	{ node = "CO_SK", road = "Skyway", exit = 30, merge = 110, reach = 28 }, -- (reach: the Skyway's side walls start ~32 out)
}

RoadNetwork.SlipRoadsBuilt = SLIP_ROADS_BUILT

-- the RoadNetwork lane number (1 = leftmost looking a -> b) of traffic lane idx (1 = next to the
-- centre line) of edge e for a car driving it toward node `to`
local function laneNumber(e: any, idx: number, to: string): number
	local half = e.lanes // 2
	return if e.b == to then half + idx else half + 1 - idx
end

-- the point / frame on lane idx of edge e, `dist` studs from its end node `at`, facing the travel
-- toward (inbound = true) or away from `at`
local function laneFrameAt(e: any, idx: number, at: string, dist: number, inbound: boolean): CFrame
	local t = math.clamp(dist / e.length, 0, 1)
	local frac = if e.b == at then 1 - t else t
	local towardNode = if inbound then at else (if e.a == at then e.b else e.a)
	return RoadNetwork.edgeFrame(e, frac, laneNumber(e, idx, towardNode))
end

local slipSpecCache: any = nil
local slipSet: { [string]: boolean } = {}
-- The sides resolved: { node, street (node), edge (to the street), exit, merge, reach (capped),
-- lanes = { {highway idx, street idx} }, inEdge / outEdge (highway edges the exit / merge run on) }.
function RoadNetwork.slipSides(): { any }
	if slipSpecCache then
		return slipSpecCache
	end
	local out = {}
	for _, spec in RoadNetwork.SlipRoads do
		local J = spec.node
		local street, eS = spec.street, nil
		for _, a in adjacency[J] or {} do
			if (street and a.node == street) or (spec.road and a.edge.road == spec.road) then
				street, eS = a.node, a.edge
				break
			end
		end
		if not eS then
			continue
		end
		local s = flatUnit(Nodes[street] - Nodes[J])
		local inEdge, outEdge = nil, nil
		for _, a in adjacency[J] do
			if a.edge ~= eS and a.edge.kind == "highway" and a.edge.traffic then
				local dIn = flatUnit(Nodes[J] - Nodes[a.node]) -- driving toward J on it
				if s:Dot(dIn:Cross(Vector3.yAxis)) > 0.2 then
					inEdge = a.edge -- the street is on that carriageway's right: it exits here
				end
				local dOut = flatUnit(Nodes[a.node] - Nodes[J])
				if s:Dot(dOut:Cross(Vector3.yAxis)) > 0.2 then
					outEdge = a.edge -- leaving J with the street on its right: it merges here
				end
			end
		end
		if not inEdge or not outEdge then
			continue
		end
		local cap = function(v: number, e: any): number
			return math.min(v, e.length * 0.8 - 2)
		end
		local sLanes = RoadNetwork.trafficLanes(eS)
		local lanePairs = {}
		if spec.lanes == 2 then
			for _, i in sLanes do
				table.insert(lanePairs, { i, i })
			end
		else
			table.insert(lanePairs, { 3, sLanes[#sLanes] })
		end
		local side = {
			node = J,
			street = street,
			edge = eS,
			inEdge = inEdge,
			outEdge = outEdge,
			exit = cap(spec.exit, inEdge),
			merge = cap(spec.merge, outEdge),
			reach = cap(spec.reach, eS),
			lanes = lanePairs,
		}
		table.insert(out, side)
		slipSet[J .. "|" .. street] = true
	end
	slipSpecCache = out
	return out
end

-- Is the road from `from` into junction jn a slip-road side (no stop sign: it merges)?
function RoadNetwork.isSlipSide(jn: string, from: string): boolean
	RoadNetwork.slipSides()
	return slipSet[jn .. "|" .. from] == true
end

-- A Bezier from p0 (heading d0) to p3 (heading d3), its handles from where the two headings'
-- lines cross (a circle-like curve that never bulges toward the median); points every ~3 studs.
local function slipBezier(p0: Vector3, d0: Vector3, p3: Vector3, d3: Vector3): { Vector3 }
	local f0, f3 = flatUnit(d0), flatUnit(d3)
	local chord = (p3 - p0).Magnitude
	local h0, h3 = chord * 0.5, chord * 0.5
	local den = f0.X * f3.Z - f0.Z * f3.X
	if math.abs(den) > 0.05 then
		-- p0 + f0 * s = p3 - f3 * u (Cramer's rule on f0 * s + f3 * u = p3 - p0)
		local dx, dz = p3.X - p0.X, p3.Z - p0.Z
		local sAlong = (dx * f3.Z - dz * f3.X) / den
		local uAlong = (f0.X * dz - f0.Z * dx) / den
		if sAlong > 0 and uAlong > 0 then
			h0, h3 = sAlong * 0.55, uAlong * 0.55
		end
	end
	local c1, c2 = p0 + f0 * h0, p3 - f3 * h3
	local n = math.clamp(math.ceil(chord / 3), 4, 60)
	local pts = {}
	for k = 0, n do
		local t = k / n
		local q = 1 - t
		local p = p0 * (q * q * q) + c1 * (3 * q * q * t) + c2 * (3 * q * t * t) + p3 * (t * t * t)
		pts[k + 1] = Vector3.new(p.X, p0.Y + (p3.Y - p0.Y) * t, p.Z)
	end
	return pts
end

local slipCurveCache: any = nil
-- Every slip road's centre line: { node, street, kind = "exit" | "merge", hw (highway lane idx),
-- st (road lane idx), fromEdge / toEdge, pts = { Vector3 } (lane end -> lane start, every ~3
-- studs), width (studs of asphalt) }.
function RoadNetwork.slipCurves(): { any }
	if slipCurveCache then
		return slipCurveCache
	end
	local out = {}
	for _, side in RoadNetwork.slipSides() do
		local J = side.node
		for _, pr in side.lanes do
			local hw, st = pr[1], pr[2]
			-- exit: highway lane (inEdge, toward J, `exit` out) -> road lane (away from J, `reach` out)
			local a = laneFrameAt(side.inEdge, hw, J, side.exit, true)
			local b = laneFrameAt(side.edge, st, J, side.reach, false)
			table.insert(out, {
				node = J, street = side.street, kind = "exit", hw = hw, st = st,
				fromEdge = side.inEdge, toEdge = side.edge,
				pts = slipBezier(a.Position, a.LookVector, b.Position, b.LookVector), width = 14,
			})
			-- merge: road lane (toward J, `reach` out) -> highway lane (outEdge, away from J, `merge` out)
			local c = laneFrameAt(side.edge, st, J, side.reach, true)
			local d = laneFrameAt(side.outEdge, hw, J, side.merge, false)
			table.insert(out, {
				node = J, street = side.street, kind = "merge", hw = hw, st = st,
				fromEdge = side.edge, toEdge = side.outEdge,
				pts = slipBezier(c.Position, c.LookVector, d.Position, d.LookVector), width = 14,
			})
		end
	end
	slipCurveCache = out
	return out
end

local slipTurnCache: any = nil
-- The slip roads as turns for routes: "came from>junction>going to" -> the curve's points (on a
-- side where two lanes turn, the curb lane's curve).
function RoadNetwork.slipTurns(): { [string]: { Vector3 } }
	if slipTurnCache then
		return slipTurnCache
	end
	local out = {}
	for _, c in RoadNetwork.slipCurves() do
		local J = c.node
		local fromFar = if c.fromEdge.a == J then c.fromEdge.b else c.fromEdge.a
		local toFar = if c.toEdge.a == J then c.toEdge.b else c.toEdge.a
		local key = fromFar .. ">" .. J .. ">" .. toFar
		if not out[key] or c.hw == 3 then
			out[key] = c.pts
		end
	end
	slipTurnCache = out
	return out
end

-- Stats for reports.
function RoadNetwork.stats(): { [string]: number }
	local n, len = 0, 0
	for _ in Nodes do
		n += 1
	end
	local byKind = {}
	for _, e in Edges do
		len += e.length
		byKind[e.kind] = (byKind[e.kind] or 0) + e.length
	end
	return { nodes = n, edges = #Edges, length = len, highway = byKind.highway or 0, road = byKind.road or 0, dirt = byKind.dirt or 0 }
end

return RoadNetwork
