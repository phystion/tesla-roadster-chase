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
	    density = 0 < share <= 1, or nil = all: the share of today's AI traffic the road asks for
	              (Shared/Traffic; contract G, 2026-11-21: the map expansion's long trunks),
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
		density = o.density, -- contract G (2026-11-21): the chain's share of today's AI traffic (Shared/Traffic); nil = all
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
-- MT2 LOOP 1 BEGIN (generated by [update 2 tree/mt2/60_world.lua from layout_mid.lua: the South Link; in the main place since the 2026-11-14 map port)
do
	node("SL_02", -1899.00, 30.00, 1252.00)
	node("SL_03", -1798.01, 30.00, 1252.00)
	node("SL_04", -1697.01, 30.00, 1252.00)
	node("SL_05", -1596.01, 30.00, 1252.00)
	node("SL_06", -1495.02, 30.00, 1252.00)
	node("SL_07", -1394.02, 30.00, 1252.00)
	node("SL_08", -1293.02, 30.00, 1252.00)
	node("SL_09", -1192.03, 30.00, 1252.00)
	node("SL_10", -1150.08, 30.00, 1250.74)
	node("SL_11", -1108.27, 30.00, 1246.97)
	node("SL_12", -1006.12, 30.00, 1234.66)
	node("SL_13", -903.96, 30.00, 1222.35)
	node("SL_14", -856.49, 30.00, 1218.26)
	node("SL_15", -808.84, 30.00, 1217.41)
	node("SL_16", -761.25, 30.00, 1219.81)
	node("SL_17", -713.93, 30.00, 1225.44)
	node("SL_18", -667.11, 30.00, 1234.27)
	node("SL_19", -620.99, 30.00, 1246.27)
	node("SL_20", -559.75, 28.39, 1264.45)
	node("SL_21", -498.50, 24.39, 1282.63)
	node("SL_22", -459.28, 21.04, 1292.25)
	node("SL_23", -419.31, 17.32, 1298.06)
	node("SL_24", -378.97, 13.47, 1300.00)
	node("SL_25", -269.49, 4.13, 1300.00)
	chain("SouthLink", { "C038", "SL_02", "SL_03", "SL_04", "SL_05", "SL_06", "SL_07", "SL_08", "SL_09", "SL_10", "SL_11", "SL_12", "SL_13", "SL_14", "SL_15", "SL_16", "SL_17", "SL_18", "SL_19", "SL_20", "SL_21", "SL_22", "SL_23", "SL_24", "SL_25", "BC_1" }, { kind = "highway", traffic = false })
end
-- MT2 LOOP 1 END
-- CITY2 BEGIN (generated by [update 2 tree/city2/60_world.lua; local copy city2 only)
do
	node("BL_02", 3357.89, 0.00, 315.79)
	node("BL_03", 3425.42, 0.00, 334.21)
	node("BL_04", 3514.18, 0.00, 358.41)
	node("BL_05", 3602.94, 0.00, 382.62)
	node("BL_06", 3726.43, 0.00, 416.30)
	node("BL_07", 3849.92, 0.00, 449.98)
	node("BL_08", 3973.41, 0.00, 483.66)
	node("BL_09", 4096.90, 0.00, 517.33)
	node("BL_10", 4116.19, 0.00, 522.60)
	node("BL_11", 4135.49, 0.02, 527.86)
	node("BL_12", 4154.78, 0.45, 533.12)
	node("BL_13", 4174.08, 1.41, 538.38)
	node("BL_14", 4193.37, 2.81, 543.65)
	node("BL_15", 4212.67, 4.58, 548.91)
	node("BL_16", 4234.48, 6.85, 554.86)
	node("BL_17", 4260.31, 9.66, 561.29)
	node("BL_18", 4286.41, 12.29, 566.57)
	node("BL_19", 4312.71, 14.39, 570.69)
	node("BL_20", 4339.17, 15.68, 573.64)
	node("BL_21", 4365.73, 16.00, 575.41)
	node("BL_22", 4392.35, 16.00, 576.00)
	node("BL_23", 4420.00, 16.00, 576.00)
	node("BL_24", 4445.00, 16.00, 576.00)
	node("BL_25", 4470.00, 16.00, 576.00)
	node("BL_26", 4500.00, 16.00, 576.00)
	node("BL_27", 4530.00, 16.00, 576.00)
	node("BL_28", 4555.56, 15.52, 576.00)
	node("BL_29", 4581.11, 14.13, 576.00)
	node("BL_30", 4606.67, 12.00, 576.00)
	node("BL_31", 4632.22, 9.39, 576.00)
	node("BL_32", 4657.78, 6.61, 576.00)
	node("BL_33", 4683.33, 4.00, 576.00)
	node("BL_34", 4708.89, 1.87, 576.00)
	node("BL_35", 4734.44, 0.48, 576.00)
	node("BL_36", 4760.00, 0.00, 576.00)
	node("BL_37", 4800.00, 0.00, 576.00)
	node("C2P0", 8800.00, 32.00, 576.00)
	node("C2S0_140", 8760.00, 32.00, 576.00)
	node("C2S0_165", 8735.00, 30.44, 576.00)
	node("C2S0_190", 8710.00, 27.00, 576.00)
	node("C2S0_215", 8685.00, 23.56, 576.00)
	node("C2S0_240", 8660.00, 22.00, 576.00)
	node("C2O0", 8600.00, 22.00, 576.00)
	node("C2S0_360", 8540.00, 22.00, 576.00)
	node("C2S0_384", 8516.00, 21.38, 576.00)
	node("C2S0_408", 8492.00, 19.71, 576.00)
	node("C2S0_432", 8468.00, 17.25, 576.00)
	node("C2S0_456", 8444.00, 14.26, 576.00)
	node("C2S0_480", 8420.00, 11.00, 576.00)
	node("C2S0_504", 8396.00, 7.74, 576.00)
	node("C2S0_528", 8372.00, 4.75, 576.00)
	node("C2S0_552", 8348.00, 2.29, 576.00)
	node("C2S0_576", 8324.00, 0.62, 576.00)
	node("C2S0_600", 8300.00, 0.00, 576.00)
	node("C2H0", 8280.00, 0.00, 576.00)
	node("C2P1", 8850.00, 32.00, 489.40)
	node("C2S1_140", 8830.00, 32.00, 454.76)
	node("C2S1_165", 8817.50, 30.44, 433.11)
	node("C2S1_190", 8805.00, 27.00, 411.46)
	node("C2S1_215", 8792.50, 23.56, 389.80)
	node("C2S1_240", 8780.00, 22.00, 368.15)
	node("C2O1", 8750.00, 22.00, 316.19)
	node("C2S1_360", 8720.00, 22.00, 264.23)
	node("C2S1_384", 8708.00, 21.38, 243.45)
	node("C2S1_408", 8696.00, 19.71, 222.66)
	node("C2S1_432", 8684.00, 17.25, 201.88)
	node("C2S1_456", 8672.00, 14.26, 181.09)
	node("C2S1_480", 8660.00, 11.00, 160.31)
	node("C2S1_504", 8648.00, 7.74, 139.52)
	node("C2S1_528", 8636.00, 4.75, 118.74)
	node("C2S1_552", 8624.00, 2.29, 97.95)
	node("C2S1_576", 8612.00, 0.62, 77.17)
	node("C2S1_600", 8600.00, 0.00, 56.38)
	node("C2H1", 8590.00, 0.00, 39.06)
	node("C2P2", 8950.00, 32.00, 489.40)
	node("C2S2_140", 8970.00, 32.00, 454.76)
	node("C2S2_165", 8982.50, 30.44, 433.11)
	node("C2S2_190", 8995.00, 27.00, 411.46)
	node("C2S2_215", 9007.50, 23.56, 389.80)
	node("C2S2_240", 9020.00, 22.00, 368.15)
	node("C2O2", 9050.00, 22.00, 316.19)
	node("C2S2_360", 9080.00, 22.00, 264.23)
	node("C2S2_384", 9092.00, 21.38, 243.45)
	node("C2S2_408", 9104.00, 19.71, 222.66)
	node("C2S2_432", 9116.00, 17.25, 201.88)
	node("C2S2_456", 9128.00, 14.26, 181.09)
	node("C2S2_480", 9140.00, 11.00, 160.31)
	node("C2S2_504", 9152.00, 7.74, 139.52)
	node("C2S2_528", 9164.00, 4.75, 118.74)
	node("C2S2_552", 9176.00, 2.29, 97.95)
	node("C2S2_576", 9188.00, 0.62, 77.17)
	node("C2S2_600", 9200.00, 0.00, 56.38)
	node("C2H2", 9210.00, 0.00, 39.06)
	node("C2P3", 9000.00, 32.00, 576.00)
	node("C2S3_140", 9040.00, 32.00, 576.00)
	node("C2S3_165", 9065.00, 30.44, 576.00)
	node("C2S3_190", 9090.00, 27.00, 576.00)
	node("C2S3_215", 9115.00, 23.56, 576.00)
	node("C2S3_240", 9140.00, 22.00, 576.00)
	node("C2O3", 9200.00, 22.00, 576.00)
	node("C2S3_360", 9260.00, 22.00, 576.00)
	node("C2S3_384", 9284.00, 21.38, 576.00)
	node("C2S3_408", 9308.00, 19.71, 576.00)
	node("C2S3_432", 9332.00, 17.25, 576.00)
	node("C2S3_456", 9356.00, 14.26, 576.00)
	node("C2S3_480", 9380.00, 11.00, 576.00)
	node("C2S3_504", 9404.00, 7.74, 576.00)
	node("C2S3_528", 9428.00, 4.75, 576.00)
	node("C2S3_552", 9452.00, 2.29, 576.00)
	node("C2S3_576", 9476.00, 0.62, 576.00)
	node("C2S3_600", 9500.00, 0.00, 576.00)
	node("C2H3", 9520.00, 0.00, 576.00)
	node("C2P4", 8950.00, 32.00, 662.60)
	node("C2S4_140", 8970.00, 32.00, 697.24)
	node("C2S4_165", 8982.50, 30.44, 718.89)
	node("C2S4_190", 8995.00, 27.00, 740.54)
	node("C2S4_215", 9007.50, 23.56, 762.20)
	node("C2S4_240", 9020.00, 22.00, 783.85)
	node("C2O4", 9050.00, 22.00, 835.81)
	node("C2S4_360", 9080.00, 22.00, 887.77)
	node("C2S4_384", 9092.00, 21.38, 908.55)
	node("C2S4_408", 9104.00, 19.71, 929.34)
	node("C2S4_432", 9116.00, 17.25, 950.12)
	node("C2S4_456", 9128.00, 14.26, 970.91)
	node("C2S4_480", 9140.00, 11.00, 991.69)
	node("C2S4_504", 9152.00, 7.74, 1012.48)
	node("C2S4_528", 9164.00, 4.75, 1033.26)
	node("C2S4_552", 9176.00, 2.29, 1054.05)
	node("C2S4_576", 9188.00, 0.62, 1074.83)
	node("C2S4_600", 9200.00, 0.00, 1095.62)
	node("C2H4", 9210.00, 0.00, 1112.94)
	node("C2P5", 8850.00, 32.00, 662.60)
	node("C2S5_140", 8830.00, 32.00, 697.24)
	node("C2S5_165", 8817.50, 30.44, 718.89)
	node("C2S5_190", 8805.00, 27.00, 740.54)
	node("C2S5_215", 8792.50, 23.56, 762.20)
	node("C2S5_240", 8780.00, 22.00, 783.85)
	node("C2O5", 8750.00, 22.00, 835.81)
	node("C2S5_360", 8720.00, 22.00, 887.77)
	node("C2S5_384", 8708.00, 21.38, 908.55)
	node("C2S5_408", 8696.00, 19.71, 929.34)
	node("C2S5_432", 8684.00, 17.25, 950.12)
	node("C2S5_456", 8672.00, 14.26, 970.91)
	node("C2S5_480", 8660.00, 11.00, 991.69)
	node("C2S5_504", 8648.00, 7.74, 1012.48)
	node("C2S5_528", 8636.00, 4.75, 1033.26)
	node("C2S5_552", 8624.00, 2.29, 1054.05)
	node("C2S5_576", 8612.00, 0.62, 1074.83)
	node("C2S5_600", 8600.00, 0.00, 1095.62)
	node("C2H5", 8590.00, 0.00, 1112.94)
	node("C2A0_02", 8800.00, 32.00, 535.59)
	node("C2A0_03", 8801.02, 32.00, 527.82)
	node("C2Q0", 8804.02, 32.00, 520.59)
	node("C2A0_05", 8808.79, 32.00, 514.37)
	node("C2A0_06", 8815.00, 32.00, 509.60)
	node("C2A1_02", 8885.00, 32.00, 469.19)
	node("C2A1_03", 8892.24, 32.00, 466.19)
	node("C2Q1", 8900.00, 32.00, 465.17)
	node("C2A1_05", 8907.76, 32.00, 466.19)
	node("C2A1_06", 8915.00, 32.00, 469.19)
	node("C2A2_02", 8985.00, 32.00, 509.60)
	node("C2A2_03", 8991.21, 32.00, 514.37)
	node("C2Q2", 8995.98, 32.00, 520.59)
	node("C2A2_05", 8998.98, 32.00, 527.82)
	node("C2A2_06", 9000.00, 32.00, 535.59)
	node("C2A3_02", 9000.00, 32.00, 616.41)
	node("C2A3_03", 8998.98, 32.00, 624.18)
	node("C2Q3", 8995.98, 32.00, 631.41)
	node("C2A3_05", 8991.21, 32.00, 637.63)
	node("C2A3_06", 8985.00, 32.00, 642.40)
	node("C2A4_02", 8915.00, 32.00, 682.81)
	node("C2A4_03", 8907.76, 32.00, 685.81)
	node("C2Q4", 8900.00, 32.00, 686.83)
	node("C2A4_05", 8892.24, 32.00, 685.81)
	node("C2A4_06", 8885.00, 32.00, 682.81)
	node("C2A5_02", 8815.00, 32.00, 642.40)
	node("C2A5_03", 8808.79, 32.00, 637.63)
	node("C2Q5", 8804.02, 32.00, 631.41)
	node("C2A5_05", 8801.02, 32.00, 624.18)
	node("C2A5_06", 8800.00, 32.00, 616.41)
	node("C2B0_02", 8600.00, 22.00, 437.44)
	node("C2B0_03", 8603.62, 22.00, 416.91)
	node("C2B0_04", 8614.04, 22.00, 398.87)
	node("C2B0_05", 8630.00, 22.00, 385.47)
	node("C2B1_02", 8870.00, 22.00, 246.91)
	node("C2B1_03", 8889.58, 22.00, 239.78)
	node("C2B1_04", 8910.42, 22.00, 239.78)
	node("C2B1_05", 8930.00, 22.00, 246.91)
	node("C2B2_02", 9170.00, 22.00, 385.47)
	node("C2B2_03", 9185.96, 22.00, 398.87)
	node("C2B2_04", 9196.38, 22.00, 416.91)
	node("C2B2_05", 9200.00, 22.00, 437.44)
	node("C2B3_02", 9200.00, 22.00, 714.56)
	node("C2B3_03", 9196.38, 22.00, 735.09)
	node("C2B3_04", 9185.96, 22.00, 753.13)
	node("C2B3_05", 9170.00, 22.00, 766.53)
	node("C2B4_02", 8930.00, 22.00, 905.09)
	node("C2B4_03", 8910.42, 22.00, 912.22)
	node("C2B4_04", 8889.58, 22.00, 912.22)
	node("C2B4_05", 8870.00, 22.00, 905.09)
	node("C2B5_02", 8630.00, 22.00, 766.53)
	node("C2B5_03", 8614.04, 22.00, 753.13)
	node("C2B5_04", 8603.62, 22.00, 735.09)
	node("C2B5_05", 8600.00, 22.00, 714.56)
	node("C2C0_02", 8280.00, 0.00, 475.93)
	node("C2C0_03", 8280.00, 0.00, 375.85)
	node("C2C0_04", 8280.00, 0.00, 275.78)
	node("C2C0_05", 8283.41, 0.00, 249.90)
	node("C2C0_06", 8293.40, 0.00, 225.78)
	node("C2C0_07", 8309.29, 0.00, 205.07)
	node("C2C0_08", 8330.00, 0.00, 189.18)
	node("C2C0_09", 8416.67, 0.00, 139.14)
	node("C2C0_10", 8503.33, 0.00, 89.10)
	node("C2C1_02", 8676.67, 0.00, -10.97)
	node("C2C1_03", 8763.33, 0.00, -61.01)
	node("C2C1_04", 8850.00, 0.00, -111.05)
	node("C2C1_05", 8874.12, 0.00, -121.04)
	node("C2C1_06", 8900.00, 0.00, -124.44)
	node("C2C1_07", 8925.88, 0.00, -121.04)
	node("C2C1_08", 8950.00, 0.00, -111.05)
	node("C2C1_09", 9036.67, 0.00, -61.01)
	node("C2C1_10", 9123.33, 0.00, -10.97)
	node("C2C2_02", 9296.67, 0.00, 89.10)
	node("C2C2_03", 9383.33, 0.00, 139.14)
	node("C2C2_04", 9470.00, 0.00, 189.18)
	node("C2C2_05", 9490.71, 0.00, 205.07)
	node("C2C2_06", 9506.60, 0.00, 225.78)
	node("C2C2_07", 9516.59, 0.00, 249.90)
	node("C2C2_08", 9520.00, 0.00, 275.78)
	node("C2C2_09", 9520.00, 0.00, 375.85)
	node("C2C2_10", 9520.00, 0.00, 475.93)
	node("C2C3_02", 9520.00, 0.00, 676.07)
	node("C2C3_03", 9520.00, 0.00, 776.15)
	node("C2C3_04", 9520.00, 0.00, 876.22)
	node("C2C3_05", 9516.59, 0.00, 902.10)
	node("C2C3_06", 9506.60, 0.00, 926.22)
	node("C2C3_07", 9490.71, 0.00, 946.93)
	node("C2C3_08", 9470.00, 0.00, 962.82)
	node("C2C3_09", 9383.33, 0.00, 1012.86)
	node("C2C3_10", 9296.67, 0.00, 1062.90)
	node("C2C4_02", 9123.33, 0.00, 1162.97)
	node("C2C4_03", 9036.67, 0.00, 1213.01)
	node("C2C4_04", 8950.00, 0.00, 1263.05)
	node("C2C4_05", 8925.88, 0.00, 1273.04)
	node("C2C4_06", 8900.00, 0.00, 1276.44)
	node("C2C4_07", 8874.12, 0.00, 1273.04)
	node("C2C4_08", 8850.00, 0.00, 1263.05)
	node("C2C4_09", 8763.33, 0.00, 1213.01)
	node("C2C4_10", 8676.67, 0.00, 1162.97)
	node("C2C5_02", 8503.33, 0.00, 1062.90)
	node("C2C5_03", 8416.67, 0.00, 1012.86)
	node("C2C5_04", 8330.00, 0.00, 962.82)
	node("C2C5_05", 8309.29, 0.00, 946.93)
	node("C2C5_06", 8293.40, 0.00, 926.22)
	node("C2C5_07", 8283.41, 0.00, 902.10)
	node("C2C5_08", 8280.00, 0.00, 876.22)
	node("C2C5_09", 8280.00, 0.00, 776.15)
	node("C2C5_10", 8280.00, 0.00, 676.07)
	node("C2X5", 8486.08, 40.00, 814.98)
	node("C2D5_4", 8477.24, 40.00, 796.02)
	node("C2D5_5", 8471.82, 40.00, 775.82)
	node("C2D5_6", 8470.00, 40.00, 754.98)
	node("C2XF", 8470.00, 40.00, 670.00)
	node("C2XM0", 8470.00, 40.00, 576.00)
	node("C2D0_0", 8470.00, 40.00, 397.02)
	node("C2D0_1", 8471.82, 40.00, 376.18)
	node("C2D0_2", 8477.24, 40.00, 355.98)
	node("C2X0", 8486.08, 40.00, 337.02)
	node("C2D0_4", 8498.07, 40.00, 319.89)
	node("C2D0_5", 8512.87, 40.00, 305.10)
	node("C2D0_6", 8530.00, 40.00, 293.10)
	node("C2XM1", 8685.00, 40.00, 203.61)
	node("C2D1_0", 8840.00, 40.00, 114.12)
	node("C2D1_1", 8858.96, 40.00, 105.28)
	node("C2D1_2", 8879.16, 40.00, 99.87)
	node("C2X1", 8900.00, 40.00, 98.04)
	node("C2D1_4", 8920.84, 40.00, 99.87)
	node("C2D1_5", 8941.04, 40.00, 105.28)
	node("C2D1_6", 8960.00, 40.00, 114.12)
	node("C2XM2", 9115.00, 40.00, 203.61)
	node("C2D2_0", 9270.00, 40.00, 293.10)
	node("C2D2_1", 9287.13, 40.00, 305.10)
	node("C2D2_2", 9301.93, 40.00, 319.89)
	node("C2X2", 9313.92, 40.00, 337.02)
	node("C2D2_4", 9322.76, 40.00, 355.98)
	node("C2D2_5", 9328.18, 40.00, 376.18)
	node("C2D2_6", 9330.00, 40.00, 397.02)
	node("C2XM3", 9330.00, 40.00, 576.00)
	node("C2D3_0", 9330.00, 40.00, 754.98)
	node("C2D3_1", 9328.18, 40.00, 775.82)
	node("C2D3_2", 9322.76, 40.00, 796.02)
	node("C2X3", 9313.92, 40.00, 814.98)
	node("C2D3_4", 9301.93, 40.00, 832.11)
	node("C2D3_5", 9287.13, 40.00, 846.90)
	node("C2D3_6", 9270.00, 40.00, 858.90)
	node("C2XM4", 9115.00, 40.00, 948.39)
	node("C2D4_0", 8960.00, 40.00, 1037.88)
	node("C2D4_1", 8941.04, 40.00, 1046.72)
	node("C2D4_2", 8920.84, 40.00, 1052.13)
	node("C2X4", 8900.00, 40.00, 1053.96)
	node("C2D4_4", 8879.16, 40.00, 1052.13)
	node("C2D4_5", 8858.96, 40.00, 1046.72)
	node("C2D4_6", 8840.00, 40.00, 1037.88)
	node("C2XM5", 8685.00, 40.00, 948.39)
	node("C2D5_0", 8530.00, 40.00, 858.90)
	node("C2D5_1", 8512.87, 40.00, 846.90)
	node("C2D5_2", 8498.07, 40.00, 832.11)
	node("C2K0_2", 8778.76, 32.00, 506.00)
	node("C2K0_3", 8748.45, 32.59, 488.50)
	node("C2K0_4", 8718.13, 34.82, 471.00)
	node("C2K0_5", 8687.82, 37.56, 453.50)
	node("C2K0_6", 8657.51, 39.61, 436.00)
	node("C2K0_7", 8622.87, 40.00, 416.00)
	node("C2K0_8", 8588.23, 40.00, 396.00)
	node("C2K0_9", 8553.59, 40.00, 376.00)
	node("C2K0_10", 8518.95, 40.00, 356.00)
	node("C2K2_2", 9021.24, 32.00, 506.00)
	node("C2K2_3", 9051.55, 32.59, 488.50)
	node("C2K2_4", 9081.87, 34.82, 471.00)
	node("C2K2_5", 9112.18, 37.56, 453.50)
	node("C2K2_6", 9142.49, 39.61, 436.00)
	node("C2K2_7", 9177.13, 40.00, 416.00)
	node("C2K2_8", 9211.77, 40.00, 396.00)
	node("C2K2_9", 9246.41, 40.00, 376.00)
	node("C2K2_10", 9281.05, 40.00, 356.00)
	node("C2K4_2", 8900.00, 32.00, 716.00)
	node("C2K4_3", 8900.00, 32.59, 751.00)
	node("C2K4_4", 8900.00, 34.82, 786.00)
	node("C2K4_5", 8900.00, 37.56, 821.00)
	node("C2K4_6", 8900.00, 39.61, 856.00)
	node("C2K4_7", 8900.00, 40.00, 896.00)
	node("C2K4_8", 8900.00, 40.00, 936.00)
	node("C2K4_9", 8900.00, 40.00, 976.00)
	node("C2K4_10", 8900.00, 40.00, 1016.00)
	node("C2M_02", 4445.00, 16.00, 548.00)
	node("C2M_03", 4445.00, 16.00, 520.00)
	node("C2M_04", 4449.82, 16.00, 502.00)
	node("C2M_05", 4463.00, 16.00, 488.82)
	node("C2M_06", 4481.00, 16.00, 484.00)
	node("C2M_07", 4528.25, 16.00, 484.00)
	node("C2M_08", 4575.50, 14.50, 484.00)
	node("C2M_09", 4622.75, 10.39, 484.00)
	node("C2M_10", 4670.00, 5.32, 484.00)
	node("C2M_11", 4688.54, 3.52, 481.06)
	node("C2M_12", 4705.27, 2.13, 472.54)
	node("C2M_13", 4718.54, 1.25, 459.27)
	node("C2M_14", 4727.06, 0.80, 442.54)
	node("C2M_15", 4730.00, 0.66, 424.00)
	node("C2M_16", 4730.00, 0.66, 376.19)
	node("C2M_17", 4730.00, 0.66, 328.37)
	node("C2M_18", 4730.00, 0.66, 280.56)
	node("C2M_19", 4730.00, 0.66, 232.75)
	node("C2M_20", 4730.00, 0.66, 184.94)
	node("C2M_21", 4725.71, 0.86, 165.77)
	node("C2M_22", 4713.66, 1.24, 150.25)
	node("C2M_23", 4696.15, 2.98, 141.34)
	node("C2M_24", 4647.91, 8.95, 129.00)
	node("C2M_25", 4599.66, 14.93, 116.66)
	node("C2M_26", 4551.41, 20.91, 104.32)
	node("C2M_27", 4503.17, 26.88, 91.97)
	node("C2M_28", 4454.92, 32.86, 79.63)
	node("C2M_29", 4406.67, 38.83, 67.29)
	node("C2M_30", 4389.65, 41.26, 56.32)
	node("C2M_31", 4382.62, 43.69, 37.32)
	node("C2M_32", 4388.41, 46.12, 17.91)
	node("C2M_33", 4404.68, 48.55, 5.86)
	node("C2M_34", 4448.34, 54.07, -8.37)
	node("C2M_35", 4492.00, 59.58, -22.61)
	node("C2M_36", 4535.66, 65.09, -36.84)
	node("C2M_37", 4579.31, 70.60, -51.08)
	node("C2M_38", 4622.97, 76.11, -65.32)
	node("C2M_39", 4666.63, 81.62, -79.55)
	node("C2M_40", 4682.61, 83.99, -91.18)
	node("C2M_41", 4688.71, 86.36, -109.98)
	node("C2M_42", 4682.60, 88.73, -128.78)
	node("C2M_43", 4666.62, 91.10, -140.40)
	node("C2M_44", 4624.54, 96.41, -154.10)
	node("C2M_45", 4582.46, 101.72, -167.80)
	node("C2M_46", 4540.38, 107.03, -181.50)
	node("C2M_47", 4498.31, 112.34, -195.20)
	node("C2M_48", 4456.23, 117.65, -208.90)
	node("C2M_49", 4414.15, 122.95, -222.60)
	node("C2M_50", 4372.08, 124.94, -236.30)
	node("C2M_51", 4330.00, 124.94, -250.00)
	node("C2MW_02", 4835.58, 0.02, 576.00)
	node("C2MW_03", 4871.16, 0.31, 576.00)
	node("C2MW_04", 4907.16, 1.28, 574.70)
	node("C2MW_05", 4942.97, 3.08, 570.82)
	node("C2MW_06", 4978.40, 5.22, 564.36)
	node("C2MW_07", 5013.28, 6.99, 555.38)
	node("C2MW_08", 5047.43, 8.64, 543.90)
	node("C2MW_09", 5080.65, 10.07, 530.00)
	node("C2MW_10", 5112.79, 11.16, 513.74)
	node("C2MW_11", 5148.21, 11.87, 494.19)
	node("C2MW_12", 5183.62, 11.96, 474.64)
	node("C2MW_13", 5219.28, 11.43, 456.62)
	node("C2MW_14", 5256.15, 10.34, 441.23)
	node("C2MW_15", 5294.05, 8.80, 428.55)
	node("C2MW_16", 5332.76, 6.98, 418.67)
	node("C2MW_17", 5372.09, 5.05, 411.62)
	node("C2MW_18", 5411.83, 3.22, 407.44)
	node("C2MW_19", 5451.77, 1.68, 406.16)
	node("C2MW_20", 5491.69, 0.58, 407.78)
	node("C2MW_21", 5531.39, 0.05, 412.30)
	node("C2MW_22", 5570.66, 0.12, 419.69)
	node("C2MW_23", 5609.29, 0.80, 429.90)
	node("C2MW_24", 5647.07, 2.01, 442.90)
	node("C2MW_25", 5683.81, 3.64, 458.60)
	node("C2MW_26", 5719.32, 5.51, 476.94)
	node("C2MW_27", 5753.40, 7.42, 497.80)
	node("C2MW_28", 5785.87, 9.20, 521.08)
	node("C2MW_29", 5819.48, 10.72, 547.07)
	node("C2MW_30", 5853.09, 11.69, 573.06)
	node("C2MW_31", 5886.70, 12.00, 599.05)
	node("C2MW_32", 5920.31, 11.61, 625.04)
	node("C2MW_33", 5953.91, 10.57, 651.03)
	node("C2MW_34", 5987.52, 9.00, 677.02)
	node("C2MW_35", 6021.13, 7.08, 703.01)
	node("C2MW_36", 6052.70, 5.22, 725.08)
	node("C2MW_37", 6086.25, 3.44, 744.01)
	node("C2MW_38", 6121.46, 1.91, 759.62)
	node("C2MW_39", 6158.01, 0.76, 771.78)
	node("C2MW_40", 6195.56, 0.12, 780.37)
	node("C2MW_41", 6233.77, 0.04, 785.30)
	node("C2MW_42", 6272.27, 0.53, 786.53)
	node("C2MW_43", 6310.71, 1.54, 784.06)
	node("C2MW_44", 6348.73, 2.98, 777.90)
	node("C2MW_45", 6385.99, 4.71, 768.11)
	node("C2MW_46", 6422.13, 6.57, 754.78)
	node("C2MW_47", 6456.82, 8.37, 738.04)
	node("C2MW_48", 6489.74, 9.94, 718.04)
	node("C2MW_49", 6521.78, 11.14, 696.40)
	node("C2MW_50", 6553.81, 11.84, 674.76)
	node("C2MW_51", 6585.85, 11.98, 653.11)
	node("C2MW_52", 6618.37, 11.55, 633.10)
	node("C2MW_53", 6652.47, 10.60, 615.92)
	node("C2MW_54", 6687.90, 9.22, 601.69)
	node("C2MW_55", 6724.41, 7.51, 590.51)
	node("C2MW_56", 6761.73, 5.15, 582.47)
	node("C2MW_57", 6799.61, 2.77, 577.62)
	node("C2MW_58", 6837.76, 1.08, 576.00)
	node("C2MW_59", 6875.17, 0.26, 576.00)
	node("C2MW_60", 6912.59, 0.02, 576.00)
	node("C2JW", 6950.00, 0.00, 576.00)
	node("C2BN_02", 6950.00, 0.00, 436.28)
	node("C2BN_03", 6950.00, 0.00, 296.56)
	node("C2BN_04", 6950.00, 0.00, 156.83)
	node("C2BN_05", 6950.00, 0.00, 17.11)
	node("C2BN_06", 6950.00, 0.00, -122.61)
	node("C2BN_07", 6952.43, 0.00, -169.32)
	node("C2BN_08", 6959.69, 0.00, -215.52)
	node("C2BN_09", 6971.71, 0.00, -260.71)
	node("C2BN_10", 6988.36, 0.00, -304.42)
	node("C2BN_11", 7009.45, 0.00, -346.16)
	node("C2BN_12", 7034.76, 0.00, -385.48)
	node("C2BN_13", 7064.02, 0.00, -421.97)
	node("C2BN_14", 7096.90, 0.00, -455.23)
	node("C2BN_15", 7133.06, 0.00, -484.89)
	node("C2BN_16", 7241.04, 0.00, -564.45)
	node("C2BN_17", 7349.02, 0.00, -644.02)
	node("C2BN_18", 7457.00, 0.00, -723.58)
	node("C2BN_19", 7564.98, 0.00, -803.15)
	node("C2BN_20", 7672.96, 0.00, -882.71)
	node("C2BN_21", 7780.94, 0.00, -962.28)
	node("C2BN_22", 7820.71, 0.00, -988.45)
	node("C2BN_23", 7863.02, 0.00, -1010.27)
	node("C2BN_24", 7907.39, 0.00, -1027.51)
	node("C2BN_25", 7953.34, 0.00, -1039.96)
	node("C2BN_26", 8000.35, 0.00, -1047.48)
	node("C2BN_27", 8047.88, 0.00, -1050.00)
	node("C2BN_28", 8155.26, 0.00, -1050.00)
	node("C2BN_29", 8262.63, 0.00, -1050.00)
	node("C2G8370_m1050", 8370.00, 0.00, -1050.00)
	node("C2BN_31", 8502.50, 0.00, -1050.00)
	node("C2BN_32", 8635.00, 0.00, -1050.00)
	node("C2BN_33", 8767.50, 0.00, -1050.00)
	node("C2BN_34", 8900.00, 0.00, -1050.00)
	node("C2BN_35", 9032.50, 0.00, -1050.00)
	node("C2BN_36", 9165.00, 0.00, -1050.00)
	node("C2BN_37", 9297.50, 0.00, -1050.00)
	node("C2G9430_m1050", 9430.00, 0.00, -1050.00)
	node("C2BN_39", 9571.87, 0.00, -1050.00)
	node("C2BN_40", 9713.73, 0.00, -1050.00)
	node("C2BN_41", 9855.60, 0.00, -1050.00)
	node("C2BN_42", 9997.46, 0.00, -1050.00)
	node("C2BN_43", 10046.85, 0.00, -1047.55)
	node("C2BN_44", 10095.75, 0.00, -1040.24)
	node("C2BN_45", 10143.70, 0.00, -1028.14)
	node("C2BN_46", 10190.21, 0.00, -1011.36)
	node("C2BN_47", 10234.84, 0.00, -990.06)
	node("C2BN_48", 10277.14, 0.00, -964.46)
	node("C2BN_49", 10316.71, 0.00, -934.81)
	node("C2BN_50", 10353.16, 0.00, -901.40)
	node("C2BN_51", 10386.13, 0.00, -864.55)
	node("C2BN_52", 10415.30, 0.00, -824.62)
	node("C2BN_53", 10440.38, 0.00, -782.00)
	node("C2BN_54", 10500.09, 0.00, -668.02)
	node("C2BN_55", 10559.79, 0.00, -554.03)
	node("C2BN_56", 10619.50, 0.00, -440.04)
	node("C2BN_57", 10679.21, 0.00, -326.06)
	node("C2BN_58", 10738.92, 0.00, -212.07)
	node("C2BN_59", 10798.62, 0.00, -98.08)
	node("C2BN_60", 10816.89, 0.00, -58.70)
	node("C2BN_61", 10831.27, 0.00, -17.74)
	node("C2BN_62", 10841.64, 0.00, 24.41)
	node("C2BN_63", 10847.91, 0.00, 67.36)
	node("C2BN_64", 10850.00, 0.00, 110.72)
	node("C2BN_65", 10850.00, 0.00, 227.04)
	node("C2BN_66", 10850.00, 0.00, 343.36)
	node("C2BN_67", 10850.00, 0.00, 459.68)
	node("C2JE", 10850.00, 0.00, 576.00)
	node("C2BS_02", 10850.00, 0.00, 706.34)
	node("C2BS_03", 10850.00, 0.00, 836.69)
	node("C2BS_04", 10850.00, 0.00, 967.03)
	node("C2BS_05", 10850.00, 0.00, 1097.37)
	node("C2BS_06", 10850.00, 0.00, 1227.72)
	node("C2BS_07", 10847.34, 0.00, 1276.59)
	node("C2BS_08", 10839.38, 0.00, 1324.89)
	node("C2BS_09", 10826.23, 0.00, 1372.04)
	node("C2BS_10", 10808.03, 0.00, 1417.48)
	node("C2BS_11", 10785.01, 0.00, 1460.67)
	node("C2BS_12", 10757.43, 0.00, 1501.11)
	node("C2BS_13", 10725.62, 0.00, 1538.32)
	node("C2BS_14", 10689.96, 0.00, 1571.85)
	node("C2BS_15", 10650.86, 0.00, 1601.30)
	node("C2BS_16", 10608.80, 0.00, 1626.34)
	node("C2BS_17", 10492.17, 0.00, 1687.44)
	node("C2BS_18", 10375.53, 0.00, 1748.53)
	node("C2BS_19", 10258.89, 0.00, 1809.63)
	node("C2BS_20", 10142.25, 0.00, 1870.72)
	node("C2BS_21", 10025.62, 0.00, 1931.82)
	node("C2BS_22", 9908.98, 0.00, 1992.92)
	node("C2BS_23", 9865.22, 0.00, 2013.21)
	node("C2BS_24", 9819.72, 0.00, 2029.19)
	node("C2BS_25", 9772.88, 0.00, 2040.72)
	node("C2BS_26", 9725.15, 0.00, 2047.67)
	node("C2BS_27", 9676.98, 0.00, 2050.00)
	node("C2BS_28", 9553.49, 0.00, 2050.00)
	node("C2G9430_2050", 9430.00, 0.00, 2050.00)
	node("C2BS_30", 9297.50, 0.00, 2050.00)
	node("C2BS_31", 9165.00, 0.00, 2050.00)
	node("C2BS_32", 9032.50, 0.00, 2050.00)
	node("C2BS_33", 8900.00, 0.00, 2050.00)
	node("C2BS_34", 8767.50, 0.00, 2050.00)
	node("C2BS_35", 8635.00, 0.00, 2050.00)
	node("C2BS_36", 8502.50, 0.00, 2050.00)
	node("C2G8370_2050", 8370.00, 0.00, 2050.00)
	node("C2BS_38", 8243.42, 0.00, 2050.00)
	node("C2BS_39", 8116.84, 0.00, 2050.00)
	node("C2BS_40", 7990.26, 0.00, 2050.00)
	node("C2BS_41", 7863.69, 0.00, 2050.00)
	node("C2BS_42", 7818.55, 0.00, 2047.96)
	node("C2BS_43", 7773.78, 0.00, 2041.85)
	node("C2BS_44", 7729.75, 0.00, 2031.73)
	node("C2BS_45", 7686.81, 0.00, 2017.67)
	node("C2BS_46", 7645.32, 0.00, 1999.80)
	node("C2BS_47", 7605.61, 0.00, 1978.25)
	node("C2BS_48", 7568.00, 0.00, 1953.20)
	node("C2BS_49", 7459.47, 0.00, 1873.61)
	node("C2BS_50", 7350.94, 0.00, 1794.03)
	node("C2BS_51", 7242.42, 0.00, 1714.44)
	node("C2BS_52", 7133.89, 0.00, 1634.85)
	node("C2BS_53", 7097.58, 0.00, 1605.19)
	node("C2BS_54", 7064.55, 0.00, 1571.92)
	node("C2BS_55", 7035.16, 0.00, 1535.39)
	node("C2BS_56", 7009.74, 0.00, 1496.01)
	node("C2BS_57", 6988.54, 0.00, 1454.19)
	node("C2BS_58", 6971.82, 0.00, 1410.39)
	node("C2BS_59", 6959.74, 0.00, 1365.09)
	node("C2BS_60", 6952.44, 0.00, 1318.79)
	node("C2BS_61", 6950.00, 0.00, 1271.97)
	node("C2BS_62", 6950.00, 0.00, 1132.77)
	node("C2BS_63", 6950.00, 0.00, 993.58)
	node("C2BS_64", 6950.00, 0.00, 854.39)
	node("C2BS_65", 6950.00, 0.00, 715.19)
	node("C2AW_02", 8140.00, 0.00, 576.00)
	node("C2G8000_576", 8000.00, 0.00, 576.00)
	node("C2AW_04", 7875.00, 0.00, 576.00)
	node("C2AW_05", 7750.00, 0.00, 576.00)
	node("C2AW_06", 7625.00, 0.00, 576.00)
	node("C2G7500_576", 7500.00, 0.00, 576.00)
	node("C2AW_08", 7362.50, 0.00, 576.00)
	node("C2AW_09", 7225.00, 0.00, 576.00)
	node("C2AW_10", 7087.50, 0.00, 576.00)
	node("C2AE_02", 9660.00, 0.00, 576.00)
	node("C2G9800_576", 9800.00, 0.00, 576.00)
	node("C2AE_04", 9950.00, 0.00, 576.00)
	node("C2AE_05", 10100.00, 0.00, 576.00)
	node("C2G10250_576", 10250.00, 0.00, 576.00)
	node("C2AE_07", 10400.00, 0.00, 576.00)
	node("C2AE_08", 10550.00, 0.00, 576.00)
	node("C2AE_09", 10700.00, 0.00, 576.00)
	node("C2ON_02", 7500.00, 0.00, 432.00)
	node("C2ON_03", 7500.00, 0.00, 288.00)
	node("C2ON_04", 7500.00, 0.00, 144.00)
	node("C2G7500_0", 7500.00, 0.00, 0.00)
	node("C2ON_06", 7500.00, 0.00, -143.33)
	node("C2ON_07", 7500.00, 0.00, -286.67)
	node("C2ON_08", 7500.00, 0.00, -430.00)
	node("C2ON_09", 7509.13, 0.00, -475.92)
	node("C2ON_10", 7535.15, 0.00, -514.85)
	node("C2ON_11", 7574.08, 0.00, -540.87)
	node("C2ON_12", 7620.00, 0.00, -550.00)
	node("C2ON_13", 7746.67, 0.00, -550.00)
	node("C2ON_14", 7873.33, 0.00, -550.00)
	node("C2G8000_m550", 8000.00, 0.00, -550.00)
	node("C2ON_16", 8123.33, 0.00, -550.00)
	node("C2ON_17", 8246.67, 0.00, -550.00)
	node("C2G8370_m550", 8370.00, 0.00, -550.00)
	node("C2ON_19", 8502.50, 0.00, -550.00)
	node("C2ON_20", 8635.00, 0.00, -550.00)
	node("C2ON_21", 8767.50, 0.00, -550.00)
	node("C2ON_22", 8900.00, 0.00, -550.00)
	node("C2ON_23", 9032.50, 0.00, -550.00)
	node("C2ON_24", 9165.00, 0.00, -550.00)
	node("C2ON_25", 9297.50, 0.00, -550.00)
	node("C2G9430_m550", 9430.00, 0.00, -550.00)
	node("C2ON_27", 9553.33, 0.00, -550.00)
	node("C2ON_28", 9676.67, 0.00, -550.00)
	node("C2G9800_m550", 9800.00, 0.00, -550.00)
	node("C2ON_30", 9910.00, 0.00, -550.00)
	node("C2ON_31", 10020.00, 0.00, -550.00)
	node("C2ON_32", 10130.00, 0.00, -550.00)
	node("C2ON_33", 10175.92, 0.00, -540.87)
	node("C2ON_34", 10214.85, 0.00, -514.85)
	node("C2ON_35", 10240.87, 0.00, -475.92)
	node("C2ON_36", 10250.00, 0.00, -430.00)
	node("C2ON_37", 10250.00, 0.00, -286.67)
	node("C2ON_38", 10250.00, 0.00, -143.33)
	node("C2G10250_0", 10250.00, 0.00, 0.00)
	node("C2ON_40", 10250.00, 0.00, 144.00)
	node("C2ON_41", 10250.00, 0.00, 288.00)
	node("C2ON_42", 10250.00, 0.00, 432.00)
	node("C2OS_02", 10250.00, 0.00, 720.00)
	node("C2OS_03", 10250.00, 0.00, 864.00)
	node("C2OS_04", 10250.00, 0.00, 1008.00)
	node("C2G10250_1152", 10250.00, 0.00, 1152.00)
	node("C2OS_06", 10250.00, 0.00, 1295.33)
	node("C2OS_07", 10250.00, 0.00, 1438.67)
	node("C2OS_08", 10250.00, 0.00, 1582.00)
	node("C2OS_09", 10240.87, 0.00, 1627.92)
	node("C2OS_10", 10214.85, 0.00, 1666.85)
	node("C2OS_11", 10175.92, 0.00, 1692.87)
	node("C2OS_12", 10130.00, 0.00, 1702.00)
	node("C2OS_13", 10020.00, 0.00, 1702.00)
	node("C2OS_14", 9910.00, 0.00, 1702.00)
	node("C2G9800_1702", 9800.00, 0.00, 1702.00)
	node("C2OS_16", 9676.67, 0.00, 1702.00)
	node("C2OS_17", 9553.33, 0.00, 1702.00)
	node("C2G9430_1702", 9430.00, 0.00, 1702.00)
	node("C2OS_19", 9297.50, 0.00, 1702.00)
	node("C2OS_20", 9165.00, 0.00, 1702.00)
	node("C2OS_21", 9032.50, 0.00, 1702.00)
	node("C2OS_22", 8900.00, 0.00, 1702.00)
	node("C2OS_23", 8767.50, 0.00, 1702.00)
	node("C2OS_24", 8635.00, 0.00, 1702.00)
	node("C2OS_25", 8502.50, 0.00, 1702.00)
	node("C2G8370_1702", 8370.00, 0.00, 1702.00)
	node("C2OS_27", 8246.67, 0.00, 1702.00)
	node("C2OS_28", 8123.33, 0.00, 1702.00)
	node("C2G8000_1702", 8000.00, 0.00, 1702.00)
	node("C2OS_30", 7873.33, 0.00, 1702.00)
	node("C2OS_31", 7746.67, 0.00, 1702.00)
	node("C2OS_32", 7620.00, 0.00, 1702.00)
	node("C2OS_33", 7574.08, 0.00, 1692.87)
	node("C2OS_34", 7535.15, 0.00, 1666.85)
	node("C2OS_35", 7509.13, 0.00, 1627.92)
	node("C2OS_36", 7500.00, 0.00, 1582.00)
	node("C2OS_37", 7500.00, 0.00, 1438.67)
	node("C2OS_38", 7500.00, 0.00, 1295.33)
	node("C2G7500_1152", 7500.00, 0.00, 1152.00)
	node("C2OS_40", 7500.00, 0.00, 1008.00)
	node("C2OS_41", 7500.00, 0.00, 864.00)
	node("C2OS_42", 7500.00, 0.00, 720.00)
	node("C2V8000N_02", 8000.00, 0.00, 432.00)
	node("C2V8000N_03", 8000.00, 0.00, 288.00)
	node("C2V8000N_04", 8000.00, 0.00, 144.00)
	node("C2G8000_0", 8000.00, 0.00, 0.00)
	node("C2V8000N_06", 8000.00, 0.00, -137.50)
	node("C2V8000N_07", 8000.00, 0.00, -275.00)
	node("C2V8000N_08", 8000.00, 0.00, -412.50)
	node("C2V8000S_02", 8000.00, 0.00, 720.00)
	node("C2V8000S_03", 8000.00, 0.00, 864.00)
	node("C2V8000S_04", 8000.00, 0.00, 1008.00)
	node("C2G8000_1152", 8000.00, 0.00, 1152.00)
	node("C2V8000S_06", 8000.00, 0.00, 1289.50)
	node("C2V8000S_07", 8000.00, 0.00, 1427.00)
	node("C2V8000S_08", 8000.00, 0.00, 1564.50)
	node("C2V9800N_02", 9800.00, 0.00, 432.00)
	node("C2V9800N_03", 9800.00, 0.00, 288.00)
	node("C2V9800N_04", 9800.00, 0.00, 144.00)
	node("C2G9800_0", 9800.00, 0.00, 0.00)
	node("C2V9800N_06", 9800.00, 0.00, -137.50)
	node("C2V9800N_07", 9800.00, 0.00, -275.00)
	node("C2V9800N_08", 9800.00, 0.00, -412.50)
	node("C2V9800S_02", 9800.00, 0.00, 720.00)
	node("C2V9800S_03", 9800.00, 0.00, 864.00)
	node("C2V9800S_04", 9800.00, 0.00, 1008.00)
	node("C2G9800_1152", 9800.00, 0.00, 1152.00)
	node("C2V9800S_06", 9800.00, 0.00, 1289.50)
	node("C2V9800S_07", 9800.00, 0.00, 1427.00)
	node("C2V9800S_08", 9800.00, 0.00, 1564.50)
	node("C2T0W_02", 7625.00, 0.00, 0.00)
	node("C2T0W_03", 7750.00, 0.00, 0.00)
	node("C2T0W_04", 7875.00, 0.00, 0.00)
	node("C2T0E_02", 9950.00, 0.00, 0.00)
	node("C2T0E_03", 10100.00, 0.00, 0.00)
	node("C2T1152W_02", 7625.00, 0.00, 1152.00)
	node("C2T1152W_03", 7750.00, 0.00, 1152.00)
	node("C2T1152W_04", 7875.00, 0.00, 1152.00)
	node("C2T1152E_02", 9950.00, 0.00, 1152.00)
	node("C2T1152E_03", 10100.00, 0.00, 1152.00)
	node("C2R1_02", 8525.60, 0.00, -72.48)
	node("C2R1_03", 8461.20, 0.00, -184.03)
	node("C2R1_04", 8396.79, 0.00, -295.58)
	node("C2R1_05", 8382.06, 0.00, -327.17)
	node("C2R1_06", 8373.04, 0.00, -360.85)
	node("C2R1_07", 8370.00, 0.00, -395.58)
	node("C2R1_08", 8370.00, 0.00, -472.79)
	node("C2L1_02", 8370.00, 0.00, -675.00)
	node("C2L1_03", 8370.00, 0.00, -800.00)
	node("C2L1_04", 8370.00, 0.00, -925.00)
	node("C2R2_02", 9274.40, 0.00, -72.48)
	node("C2R2_03", 9338.80, 0.00, -184.03)
	node("C2R2_04", 9403.21, 0.00, -295.58)
	node("C2R2_05", 9417.94, 0.00, -327.17)
	node("C2R2_06", 9426.96, 0.00, -360.85)
	node("C2R2_07", 9430.00, 0.00, -395.58)
	node("C2R2_08", 9430.00, 0.00, -472.79)
	node("C2L2_02", 9430.00, 0.00, -675.00)
	node("C2L2_03", 9430.00, 0.00, -800.00)
	node("C2L2_04", 9430.00, 0.00, -925.00)
	node("C2R4_02", 9274.40, 0.00, 1224.48)
	node("C2R4_03", 9338.80, 0.00, 1336.03)
	node("C2R4_04", 9403.21, 0.00, 1447.58)
	node("C2R4_05", 9417.94, 0.00, 1479.17)
	node("C2R4_06", 9426.96, 0.00, 1512.85)
	node("C2R4_07", 9430.00, 0.00, 1547.58)
	node("C2R4_08", 9430.00, 0.00, 1624.79)
	node("C2L4_02", 9430.00, 0.00, 1818.00)
	node("C2L4_03", 9430.00, 0.00, 1934.00)
	node("C2R5_02", 8525.60, 0.00, 1224.48)
	node("C2R5_03", 8461.20, 0.00, 1336.03)
	node("C2R5_04", 8396.79, 0.00, 1447.58)
	node("C2R5_05", 8382.06, 0.00, 1479.17)
	node("C2R5_06", 8373.04, 0.00, 1512.85)
	node("C2R5_07", 8370.00, 0.00, 1547.58)
	node("C2R5_08", 8370.00, 0.00, 1624.79)
	node("C2L5_02", 8370.00, 0.00, 1818.00)
	node("C2L5_03", 8370.00, 0.00, 1934.00)
	chain("Bayline", { "CO_HS", "BL_02", "BL_03", "BL_04", "BL_05", "BL_06", "BL_07", "BL_08", "BL_09", "BL_10", "BL_11", "BL_12", "BL_13", "BL_14", "BL_15", "BL_16", "BL_17", "BL_18", "BL_19", "BL_20", "BL_21", "BL_22", "BL_23", "BL_24", "BL_25", "BL_26", "BL_27", "BL_28", "BL_29", "BL_30", "BL_31", "BL_32", "BL_33", "BL_34", "BL_35", "BL_36", "BL_37" }, { kind = "highway", traffic = false })
	chain("Spoke0", { "C2P0", "C2S0_140", "C2S0_165", "C2S0_190", "C2S0_215", "C2S0_240", "C2O0", "C2S0_360", "C2S0_384", "C2S0_408", "C2S0_432", "C2S0_456", "C2S0_480", "C2S0_504", "C2S0_528", "C2S0_552", "C2S0_576", "C2S0_600", "C2H0" }, { kind = "road", lanes = 4, width = 52, speed = 70 })
	chain("Spoke1", { "C2P1", "C2S1_140", "C2S1_165", "C2S1_190", "C2S1_215", "C2S1_240", "C2O1", "C2S1_360", "C2S1_384", "C2S1_408", "C2S1_432", "C2S1_456", "C2S1_480", "C2S1_504", "C2S1_528", "C2S1_552", "C2S1_576", "C2S1_600", "C2H1" }, { kind = "road", lanes = 4, width = 52, speed = 70 })
	chain("Spoke2", { "C2P2", "C2S2_140", "C2S2_165", "C2S2_190", "C2S2_215", "C2S2_240", "C2O2", "C2S2_360", "C2S2_384", "C2S2_408", "C2S2_432", "C2S2_456", "C2S2_480", "C2S2_504", "C2S2_528", "C2S2_552", "C2S2_576", "C2S2_600", "C2H2" }, { kind = "road", lanes = 4, width = 52, speed = 70 })
	chain("Spoke3", { "C2P3", "C2S3_140", "C2S3_165", "C2S3_190", "C2S3_215", "C2S3_240", "C2O3", "C2S3_360", "C2S3_384", "C2S3_408", "C2S3_432", "C2S3_456", "C2S3_480", "C2S3_504", "C2S3_528", "C2S3_552", "C2S3_576", "C2S3_600", "C2H3" }, { kind = "road", lanes = 4, width = 52, speed = 70 })
	chain("Spoke4", { "C2P4", "C2S4_140", "C2S4_165", "C2S4_190", "C2S4_215", "C2S4_240", "C2O4", "C2S4_360", "C2S4_384", "C2S4_408", "C2S4_432", "C2S4_456", "C2S4_480", "C2S4_504", "C2S4_528", "C2S4_552", "C2S4_576", "C2S4_600", "C2H4" }, { kind = "road", lanes = 4, width = 52, speed = 70 })
	chain("Spoke5", { "C2P5", "C2S5_140", "C2S5_165", "C2S5_190", "C2S5_215", "C2S5_240", "C2O5", "C2S5_360", "C2S5_384", "C2S5_408", "C2S5_432", "C2S5_456", "C2S5_480", "C2S5_504", "C2S5_528", "C2S5_552", "C2S5_576", "C2S5_600", "C2H5" }, { kind = "road", lanes = 4, width = 52, speed = 70 })
	chain("SpireRing0", { "C2P0", "C2A0_02", "C2A0_03", "C2Q0", "C2A0_05", "C2A0_06", "C2P1" }, { kind = "road", lanes = 2, width = 36, speed = 40 })
	chain("SpireRing1", { "C2P1", "C2A1_02", "C2A1_03", "C2Q1", "C2A1_05", "C2A1_06", "C2P2" }, { kind = "road", lanes = 2, width = 36, speed = 40 })
	chain("SpireRing2", { "C2P2", "C2A2_02", "C2A2_03", "C2Q2", "C2A2_05", "C2A2_06", "C2P3" }, { kind = "road", lanes = 2, width = 36, speed = 40 })
	chain("SpireRing3", { "C2P3", "C2A3_02", "C2A3_03", "C2Q3", "C2A3_05", "C2A3_06", "C2P4" }, { kind = "road", lanes = 2, width = 36, speed = 40 })
	chain("SpireRing4", { "C2P4", "C2A4_02", "C2A4_03", "C2Q4", "C2A4_05", "C2A4_06", "C2P5" }, { kind = "road", lanes = 2, width = 36, speed = 40 })
	chain("SpireRing5", { "C2P5", "C2A5_02", "C2A5_03", "C2Q5", "C2A5_05", "C2A5_06", "C2P0" }, { kind = "road", lanes = 2, width = 36, speed = 40 })
	chain("Orbit0", { "C2O0", "C2B0_02", "C2B0_03", "C2B0_04", "C2B0_05", "C2O1" }, { kind = "road", lanes = 2, width = 36, speed = 55 })
	chain("Orbit1", { "C2O1", "C2B1_02", "C2B1_03", "C2B1_04", "C2B1_05", "C2O2" }, { kind = "road", lanes = 2, width = 36, speed = 55 })
	chain("Orbit2", { "C2O2", "C2B2_02", "C2B2_03", "C2B2_04", "C2B2_05", "C2O3" }, { kind = "road", lanes = 2, width = 36, speed = 55 })
	chain("Orbit3", { "C2O3", "C2B3_02", "C2B3_03", "C2B3_04", "C2B3_05", "C2O4" }, { kind = "road", lanes = 2, width = 36, speed = 55 })
	chain("Orbit4", { "C2O4", "C2B4_02", "C2B4_03", "C2B4_04", "C2B4_05", "C2O5" }, { kind = "road", lanes = 2, width = 36, speed = 55 })
	chain("Orbit5", { "C2O5", "C2B5_02", "C2B5_03", "C2B5_04", "C2B5_05", "C2O0" }, { kind = "road", lanes = 2, width = 36, speed = 55 })
	chain("ShoreDrive0", { "C2H0", "C2C0_02", "C2C0_03", "C2C0_04", "C2C0_05", "C2C0_06", "C2C0_07", "C2C0_08", "C2C0_09", "C2C0_10", "C2H1" }, { kind = "road", lanes = 2, width = 36, speed = 60 })
	chain("ShoreDrive1", { "C2H1", "C2C1_02", "C2C1_03", "C2C1_04", "C2C1_05", "C2C1_06", "C2C1_07", "C2C1_08", "C2C1_09", "C2C1_10", "C2H2" }, { kind = "road", lanes = 2, width = 36, speed = 60 })
	chain("ShoreDrive2", { "C2H2", "C2C2_02", "C2C2_03", "C2C2_04", "C2C2_05", "C2C2_06", "C2C2_07", "C2C2_08", "C2C2_09", "C2C2_10", "C2H3" }, { kind = "road", lanes = 2, width = 36, speed = 60 })
	chain("ShoreDrive3", { "C2H3", "C2C3_02", "C2C3_03", "C2C3_04", "C2C3_05", "C2C3_06", "C2C3_07", "C2C3_08", "C2C3_09", "C2C3_10", "C2H4" }, { kind = "road", lanes = 2, width = 36, speed = 60 })
	chain("ShoreDrive4", { "C2H4", "C2C4_02", "C2C4_03", "C2C4_04", "C2C4_05", "C2C4_06", "C2C4_07", "C2C4_08", "C2C4_09", "C2C4_10", "C2H5" }, { kind = "road", lanes = 2, width = 36, speed = 60 })
	chain("ShoreDrive5", { "C2H5", "C2C5_02", "C2C5_03", "C2C5_04", "C2C5_05", "C2C5_06", "C2C5_07", "C2C5_08", "C2C5_09", "C2C5_10", "C2H0" }, { kind = "road", lanes = 2, width = 36, speed = 60 })
	chain("Halo0", { "C2X5", "C2D5_4", "C2D5_5", "C2D5_6", "C2XF", "C2XM0", "C2D0_0", "C2D0_1", "C2D0_2", "C2X0" }, { kind = "highway", traffic = false })
	chain("Halo1", { "C2X0", "C2D0_4", "C2D0_5", "C2D0_6", "C2XM1", "C2D1_0", "C2D1_1", "C2D1_2", "C2X1" }, { kind = "highway", traffic = false })
	chain("Halo2", { "C2X1", "C2D1_4", "C2D1_5", "C2D1_6", "C2XM2", "C2D2_0", "C2D2_1", "C2D2_2", "C2X2" }, { kind = "highway", traffic = false })
	chain("Halo3", { "C2X2", "C2D2_4", "C2D2_5", "C2D2_6", "C2XM3", "C2D3_0", "C2D3_1", "C2D3_2", "C2X3" }, { kind = "highway", traffic = false })
	chain("Halo4", { "C2X3", "C2D3_4", "C2D3_5", "C2D3_6", "C2XM4", "C2D4_0", "C2D4_1", "C2D4_2", "C2X4" }, { kind = "highway", traffic = false })
	chain("Halo5", { "C2X4", "C2D4_4", "C2D4_5", "C2D4_6", "C2XM5", "C2D5_0", "C2D5_1", "C2D5_2", "C2X5" }, { kind = "highway", traffic = false })
	chain("Skyway0", { "C2Q0", "C2K0_2", "C2K0_3", "C2K0_4", "C2K0_5", "C2K0_6", "C2K0_7", "C2K0_8", "C2K0_9", "C2K0_10", "C2X0" }, { kind = "road", lanes = 2, width = 36, speed = 55, traffic = false })
	chain("Skyway2", { "C2Q2", "C2K2_2", "C2K2_3", "C2K2_4", "C2K2_5", "C2K2_6", "C2K2_7", "C2K2_8", "C2K2_9", "C2K2_10", "C2X2" }, { kind = "road", lanes = 2, width = 36, speed = 55, traffic = false })
	chain("Skyway4", { "C2Q4", "C2K4_2", "C2K4_3", "C2K4_4", "C2K4_5", "C2K4_6", "C2K4_7", "C2K4_8", "C2K4_9", "C2K4_10", "C2X4" }, { kind = "road", lanes = 2, width = 36, speed = 55, traffic = false })
	chain("SummitRoad", { "BL_24", "C2M_02", "C2M_03", "C2M_04", "C2M_05", "C2M_06", "C2M_07", "C2M_08", "C2M_09", "C2M_10", "C2M_11", "C2M_12", "C2M_13", "C2M_14", "C2M_15", "C2M_16", "C2M_17", "C2M_18", "C2M_19", "C2M_20", "C2M_21", "C2M_22", "C2M_23", "C2M_24", "C2M_25", "C2M_26", "C2M_27", "C2M_28", "C2M_29", "C2M_30", "C2M_31", "C2M_32", "C2M_33", "C2M_34", "C2M_35", "C2M_36", "C2M_37", "C2M_38", "C2M_39", "C2M_40", "C2M_41", "C2M_42", "C2M_43", "C2M_44", "C2M_45", "C2M_46", "C2M_47", "C2M_48", "C2M_49", "C2M_50", "C2M_51" }, { kind = "road", lanes = 2, width = 36, speed = 45, traffic = false })
	chain("Midway", { "BL_37", "C2MW_02", "C2MW_03", "C2MW_04", "C2MW_05", "C2MW_06", "C2MW_07", "C2MW_08", "C2MW_09", "C2MW_10", "C2MW_11", "C2MW_12", "C2MW_13", "C2MW_14", "C2MW_15", "C2MW_16", "C2MW_17", "C2MW_18", "C2MW_19", "C2MW_20", "C2MW_21", "C2MW_22", "C2MW_23", "C2MW_24", "C2MW_25", "C2MW_26", "C2MW_27", "C2MW_28", "C2MW_29", "C2MW_30", "C2MW_31", "C2MW_32", "C2MW_33", "C2MW_34", "C2MW_35", "C2MW_36", "C2MW_37", "C2MW_38", "C2MW_39", "C2MW_40", "C2MW_41", "C2MW_42", "C2MW_43", "C2MW_44", "C2MW_45", "C2MW_46", "C2MW_47", "C2MW_48", "C2MW_49", "C2MW_50", "C2MW_51", "C2MW_52", "C2MW_53", "C2MW_54", "C2MW_55", "C2MW_56", "C2MW_57", "C2MW_58", "C2MW_59", "C2MW_60", "C2JW" }, { kind = "highway", traffic = false })
	chain("BeltN", { "C2JW", "C2BN_02", "C2BN_03", "C2BN_04", "C2BN_05", "C2BN_06", "C2BN_07", "C2BN_08", "C2BN_09", "C2BN_10", "C2BN_11", "C2BN_12", "C2BN_13", "C2BN_14", "C2BN_15", "C2BN_16", "C2BN_17", "C2BN_18", "C2BN_19", "C2BN_20", "C2BN_21", "C2BN_22", "C2BN_23", "C2BN_24", "C2BN_25", "C2BN_26", "C2BN_27", "C2BN_28", "C2BN_29", "C2G8370_m1050", "C2BN_31", "C2BN_32", "C2BN_33", "C2BN_34", "C2BN_35", "C2BN_36", "C2BN_37", "C2G9430_m1050", "C2BN_39", "C2BN_40", "C2BN_41", "C2BN_42", "C2BN_43", "C2BN_44", "C2BN_45", "C2BN_46", "C2BN_47", "C2BN_48", "C2BN_49", "C2BN_50", "C2BN_51", "C2BN_52", "C2BN_53", "C2BN_54", "C2BN_55", "C2BN_56", "C2BN_57", "C2BN_58", "C2BN_59", "C2BN_60", "C2BN_61", "C2BN_62", "C2BN_63", "C2BN_64", "C2BN_65", "C2BN_66", "C2BN_67", "C2JE" }, { kind = "highway", lanes = 6, width = 66, speed = 95 })
	chain("BeltS", { "C2JE", "C2BS_02", "C2BS_03", "C2BS_04", "C2BS_05", "C2BS_06", "C2BS_07", "C2BS_08", "C2BS_09", "C2BS_10", "C2BS_11", "C2BS_12", "C2BS_13", "C2BS_14", "C2BS_15", "C2BS_16", "C2BS_17", "C2BS_18", "C2BS_19", "C2BS_20", "C2BS_21", "C2BS_22", "C2BS_23", "C2BS_24", "C2BS_25", "C2BS_26", "C2BS_27", "C2BS_28", "C2G9430_2050", "C2BS_30", "C2BS_31", "C2BS_32", "C2BS_33", "C2BS_34", "C2BS_35", "C2BS_36", "C2G8370_2050", "C2BS_38", "C2BS_39", "C2BS_40", "C2BS_41", "C2BS_42", "C2BS_43", "C2BS_44", "C2BS_45", "C2BS_46", "C2BS_47", "C2BS_48", "C2BS_49", "C2BS_50", "C2BS_51", "C2BS_52", "C2BS_53", "C2BS_54", "C2BS_55", "C2BS_56", "C2BS_57", "C2BS_58", "C2BS_59", "C2BS_60", "C2BS_61", "C2BS_62", "C2BS_63", "C2BS_64", "C2BS_65", "C2JW" }, { kind = "highway", lanes = 6, width = 66, speed = 95 })
	chain("AeroWest", { "C2H0", "C2AW_02", "C2G8000_576", "C2AW_04", "C2AW_05", "C2AW_06", "C2G7500_576", "C2AW_08", "C2AW_09", "C2AW_10", "C2JW" }, { kind = "road", lanes = 4, width = 52, speed = 70 })
	chain("AeroEast", { "C2H3", "C2AE_02", "C2G9800_576", "C2AE_04", "C2AE_05", "C2G10250_576", "C2AE_07", "C2AE_08", "C2AE_09", "C2JE" }, { kind = "road", lanes = 4, width = 52, speed = 70 })
	chain("OuterN", { "C2G7500_576", "C2ON_02", "C2ON_03", "C2ON_04", "C2G7500_0", "C2ON_06", "C2ON_07", "C2ON_08", "C2ON_09", "C2ON_10", "C2ON_11", "C2ON_12", "C2ON_13", "C2ON_14", "C2G8000_m550", "C2ON_16", "C2ON_17", "C2G8370_m550", "C2ON_19", "C2ON_20", "C2ON_21", "C2ON_22", "C2ON_23", "C2ON_24", "C2ON_25", "C2G9430_m550", "C2ON_27", "C2ON_28", "C2G9800_m550", "C2ON_30", "C2ON_31", "C2ON_32", "C2ON_33", "C2ON_34", "C2ON_35", "C2ON_36", "C2ON_37", "C2ON_38", "C2G10250_0", "C2ON_40", "C2ON_41", "C2ON_42", "C2G10250_576" }, { kind = "road", lanes = 2, width = 40, speed = 60 })
	chain("OuterS", { "C2G10250_576", "C2OS_02", "C2OS_03", "C2OS_04", "C2G10250_1152", "C2OS_06", "C2OS_07", "C2OS_08", "C2OS_09", "C2OS_10", "C2OS_11", "C2OS_12", "C2OS_13", "C2OS_14", "C2G9800_1702", "C2OS_16", "C2OS_17", "C2G9430_1702", "C2OS_19", "C2OS_20", "C2OS_21", "C2OS_22", "C2OS_23", "C2OS_24", "C2OS_25", "C2G8370_1702", "C2OS_27", "C2OS_28", "C2G8000_1702", "C2OS_30", "C2OS_31", "C2OS_32", "C2OS_33", "C2OS_34", "C2OS_35", "C2OS_36", "C2OS_37", "C2OS_38", "C2G7500_1152", "C2OS_40", "C2OS_41", "C2OS_42", "C2G7500_576" }, { kind = "road", lanes = 2, width = 40, speed = 60 })
	chain("Av8000N", { "C2G8000_576", "C2V8000N_02", "C2V8000N_03", "C2V8000N_04", "C2G8000_0", "C2V8000N_06", "C2V8000N_07", "C2V8000N_08", "C2G8000_m550" }, { kind = "road", lanes = 2, width = 40, speed = 60 })
	chain("Av8000S", { "C2G8000_576", "C2V8000S_02", "C2V8000S_03", "C2V8000S_04", "C2G8000_1152", "C2V8000S_06", "C2V8000S_07", "C2V8000S_08", "C2G8000_1702" }, { kind = "road", lanes = 2, width = 40, speed = 60 })
	chain("Av9800N", { "C2G9800_576", "C2V9800N_02", "C2V9800N_03", "C2V9800N_04", "C2G9800_0", "C2V9800N_06", "C2V9800N_07", "C2V9800N_08", "C2G9800_m550" }, { kind = "road", lanes = 2, width = 40, speed = 60 })
	chain("Av9800S", { "C2G9800_576", "C2V9800S_02", "C2V9800S_03", "C2V9800S_04", "C2G9800_1152", "C2V9800S_06", "C2V9800S_07", "C2V9800S_08", "C2G9800_1702" }, { kind = "road", lanes = 2, width = 40, speed = 60 })
	chain("St0W", { "C2G7500_0", "C2T0W_02", "C2T0W_03", "C2T0W_04", "C2G8000_0" }, { kind = "road", lanes = 2, width = 40, speed = 60 })
	chain("St0E", { "C2G9800_0", "C2T0E_02", "C2T0E_03", "C2G10250_0" }, { kind = "road", lanes = 2, width = 40, speed = 60 })
	chain("St1152W", { "C2G7500_1152", "C2T1152W_02", "C2T1152W_03", "C2T1152W_04", "C2G8000_1152" }, { kind = "road", lanes = 2, width = 40, speed = 60 })
	chain("St1152E", { "C2G9800_1152", "C2T1152E_02", "C2T1152E_03", "C2G10250_1152" }, { kind = "road", lanes = 2, width = 40, speed = 60 })
	chain("Radial1", { "C2H1", "C2R1_02", "C2R1_03", "C2R1_04", "C2R1_05", "C2R1_06", "C2R1_07", "C2R1_08", "C2G8370_m550" }, { kind = "road", lanes = 4, width = 52, speed = 70 })
	chain("Link1", { "C2G8370_m550", "C2L1_02", "C2L1_03", "C2L1_04", "C2G8370_m1050" }, { kind = "road", lanes = 2, width = 40, speed = 60 })
	chain("Radial2", { "C2H2", "C2R2_02", "C2R2_03", "C2R2_04", "C2R2_05", "C2R2_06", "C2R2_07", "C2R2_08", "C2G9430_m550" }, { kind = "road", lanes = 4, width = 52, speed = 70 })
	chain("Link2", { "C2G9430_m550", "C2L2_02", "C2L2_03", "C2L2_04", "C2G9430_m1050" }, { kind = "road", lanes = 2, width = 40, speed = 60 })
	chain("Radial4", { "C2H4", "C2R4_02", "C2R4_03", "C2R4_04", "C2R4_05", "C2R4_06", "C2R4_07", "C2R4_08", "C2G9430_1702" }, { kind = "road", lanes = 4, width = 52, speed = 70 })
	chain("Link4", { "C2G9430_1702", "C2L4_02", "C2L4_03", "C2G9430_2050" }, { kind = "road", lanes = 2, width = 40, speed = 60 })
	chain("Radial5", { "C2H5", "C2R5_02", "C2R5_03", "C2R5_04", "C2R5_05", "C2R5_06", "C2R5_07", "C2R5_08", "C2G8370_1702" }, { kind = "road", lanes = 4, width = 52, speed = 70 })
	chain("Link5", { "C2G8370_1702", "C2L5_02", "C2L5_03", "C2G8370_2050" }, { kind = "road", lanes = 2, width = 40, speed = 60 })
end
-- CITY2 END
-- MX SOUTH BEGIN (generated by [update 2 tree/map-expansion/60_world.lua)
do
	node("MXCR_01", 6100.00, 0.00, 6400.00)
	node("MXCR_02", 6306.00, 0.00, 6400.00)
	node("MXCR_03", 6500.00, 0.00, 6400.00)
	node("MXCR_04", 6759.33, 0.00, 6400.00)
	node("MXCR_05", 7018.67, 0.00, 6400.00)
	node("MXCR_06", 7278.00, 0.00, 6400.00)
	node("MXCR_07", 7521.00, 0.00, 6400.00)
	node("MXCR_08", 7764.00, 0.00, 6400.00)
	node("MXCR_09", 8007.00, 0.00, 6400.00)
	node("MXCR_10", 8250.00, 0.00, 6400.00)
	node("MXCR_11", 8493.00, 0.00, 6400.00)
	node("MXCR_12", 8736.00, 0.00, 6400.00)
	node("MXCR_13", 8979.00, 0.00, 6400.00)
	node("MXCR_14", 9222.00, 0.00, 6400.00)
	node("MXCR_15", 9465.00, 0.00, 6400.00)
	node("MXCR_16", 9708.00, 0.00, 6400.00)
	node("MXCR_17", 9951.00, 0.00, 6400.00)
	node("MXCR_18", 10194.00, 0.00, 6400.00)
	node("MXCR_19", 10400.00, 0.00, 6400.00)
	node("MXCR_20", 10555.29, 0.00, 6420.44)
	node("MXCR_21", 10700.00, 0.00, 6480.38)
	node("MXCR_22", 10824.26, 0.00, 6575.74)
	node("MXCR_23", 10919.62, 0.00, 6700.00)
	node("MXCR_24", 10979.56, 0.00, 6844.71)
	node("MXCR_25", 11000.00, 0.00, 7185.00)
	node("MXCR_26", 11000.00, 0.00, 7417.50)
	node("MXCR_27", 11000.00, 0.00, 7650.00)
	node("MXCR_28", 11000.00, 0.00, 7882.50)
	node("MXCR_29", 11000.00, 0.00, 8115.00)
	node("MXCR_30", 11000.00, 0.00, 8300.00)
	node("MXCR_31", 10979.56, 0.00, 8455.29)
	node("MXCR_32", 10919.62, 0.00, 8600.00)
	node("MXCR_33", 10824.26, 0.00, 8724.26)
	node("MXCR_34", 10700.00, 0.00, 8819.62)
	node("MXCR_35", 10555.29, 0.00, 8879.56)
	node("MXCR_36", 10194.00, 0.00, 8900.00)
	node("MXCR_37", 9951.00, 0.00, 8900.00)
	node("MXCR_38", 9708.00, 0.00, 8900.00)
	node("MXCR_39", 9465.00, 0.00, 8900.00)
	node("MXCR_40", 9222.00, 0.00, 8900.00)
	node("MXCR_41", 8979.00, 0.00, 8900.00)
	node("MXCR_42", 8736.00, 0.00, 8900.00)
	node("MXCR_43", 8493.00, 0.00, 8900.00)
	node("MXCR_44", 8250.00, 0.00, 8900.00)
	node("MXCR_45", 8007.00, 0.00, 8900.00)
	node("MXCR_46", 7764.00, 0.00, 8900.00)
	node("MXCR_47", 7521.00, 0.00, 8900.00)
	node("MXCR_48", 7278.00, 0.00, 8900.00)
	node("MXCR_49", 7035.00, 0.00, 8900.00)
	node("MXCR_50", 6792.00, 0.00, 8900.00)
	node("MXCR_51", 6549.00, 0.00, 8900.00)
	node("MXCR_52", 6306.00, 0.00, 8900.00)
	node("MXCR_53", 6100.00, 0.00, 8900.00)
	node("MXCR_54", 5944.71, 0.00, 8879.56)
	node("MXCR_55", 5800.00, 0.00, 8819.62)
	node("MXCR_56", 5675.74, 0.00, 8724.26)
	node("MXCR_57", 5580.38, 0.00, 8600.00)
	node("MXCR_58", 5520.44, 0.00, 8455.29)
	node("MXCR_59", 5500.00, 0.00, 8115.00)
	node("MXCR_60", 5500.00, 0.00, 7882.50)
	node("MXCR_61", 5500.00, 0.00, 7650.00)
	node("MXCR_62", 5500.00, 0.00, 7417.50)
	node("MXCR_63", 5500.00, 0.00, 7185.00)
	node("MXCR_64", 5500.00, 0.00, 7000.00)
	node("MXCR_65", 5520.44, 0.00, 6844.71)
	node("MXCR_66", 5580.38, 0.00, 6700.00)
	node("MXCR_67", 5675.74, 0.00, 6575.74)
	node("MXCR_68", 5800.00, 0.00, 6480.38)
	node("MXCR_69", 5944.71, 0.00, 6420.44)
	node("MXC_5820_6720", 5820.00, 0.00, 6720.00)
	node("MXC_5820_7185", 5820.00, 0.00, 7185.00)
	node("MXC_5820_7650", 5820.00, 0.00, 7650.00)
	node("MXC_5820_8115", 5820.00, 0.00, 8115.00)
	node("MXC_5820_8580", 5820.00, 0.00, 8580.00)
	node("MXC_6306_6720", 6306.00, 0.00, 6720.00)
	node("MXC_6306_7185", 6306.00, 0.00, 7185.00)
	node("MXC_6306_7650", 6306.00, 0.00, 7650.00)
	node("MXC_6306_8115", 6306.00, 0.00, 8115.00)
	node("MXC_6306_8580", 6306.00, 0.00, 8580.00)
	node("MXC_6792_6720", 6792.00, 0.00, 6720.00)
	node("MXC_6792_7185", 6792.00, 0.00, 7185.00)
	node("MXC_6792_7650", 6792.00, 0.00, 7650.00)
	node("MXC_6792_8115", 6792.00, 0.00, 8115.00)
	node("MXC_6792_8580", 6792.00, 0.00, 8580.00)
	node("MXC_7278_6720", 7278.00, 0.00, 6720.00)
	node("MXC_7278_7185", 7278.00, 0.00, 7185.00)
	node("MXC_7278_7650", 7278.00, 0.00, 7650.00)
	node("MXC_7278_8115", 7278.00, 0.00, 8115.00)
	node("MXC_7278_8580", 7278.00, 0.00, 8580.00)
	node("MXC_7764_6720", 7764.00, 0.00, 6720.00)
	node("MXC_7764_7185", 7764.00, 0.00, 7185.00)
	node("MXC_7764_7650", 7764.00, 0.00, 7650.00)
	node("MXC_7764_8115", 7764.00, 0.00, 8115.00)
	node("MXC_7764_8580", 7764.00, 0.00, 8580.00)
	node("MXC_8250_6720", 8250.00, 0.00, 6720.00)
	node("MXC_8250_7185", 8250.00, 0.00, 7185.00)
	node("MXC_8250_7650", 8250.00, 0.00, 7650.00)
	node("MXC_8250_8115", 8250.00, 0.00, 8115.00)
	node("MXC_8250_8580", 8250.00, 0.00, 8580.00)
	node("MXC_8736_6720", 8736.00, 0.00, 6720.00)
	node("MXC_8736_7185", 8736.00, 0.00, 7185.00)
	node("MXC_8736_7650", 8736.00, 0.00, 7650.00)
	node("MXC_8736_8115", 8736.00, 0.00, 8115.00)
	node("MXC_8736_8580", 8736.00, 0.00, 8580.00)
	node("MXC_9222_6720", 9222.00, 0.00, 6720.00)
	node("MXC_9222_7185", 9222.00, 0.00, 7185.00)
	node("MXC_9222_7650", 9222.00, 0.00, 7650.00)
	node("MXC_9222_8115", 9222.00, 0.00, 8115.00)
	node("MXC_9222_8580", 9222.00, 0.00, 8580.00)
	node("MXC_9708_6720", 9708.00, 0.00, 6720.00)
	node("MXC_9708_7185", 9708.00, 0.00, 7185.00)
	node("MXC_9708_7650", 9708.00, 0.00, 7650.00)
	node("MXC_9708_8115", 9708.00, 0.00, 8115.00)
	node("MXC_9708_8580", 9708.00, 0.00, 8580.00)
	node("MXC_10194_6720", 10194.00, 0.00, 6720.00)
	node("MXC_10194_7185", 10194.00, 0.00, 7185.00)
	node("MXC_10194_7650", 10194.00, 0.00, 7650.00)
	node("MXC_10194_8115", 10194.00, 0.00, 8115.00)
	node("MXC_10194_8580", 10194.00, 0.00, 8580.00)
	node("MXC_10680_6720", 10680.00, 0.00, 6720.00)
	node("MXC_10680_7185", 10680.00, 0.00, 7185.00)
	node("MXC_10680_7650", 10680.00, 0.00, 7650.00)
	node("MXC_10680_8115", 10680.00, 0.00, 8115.00)
	node("MXC_10680_8580", 10680.00, 0.00, 8580.00)
	node("MXCB_02", 3289.94, 0.00, 2150.00)
	node("MXCB_03", 3374.94, 0.00, 2150.00)
	node("MXCB_04", 3434.94, 1.20, 2150.00)
	node("MXCB_05", 3450.00, 1.80, 2150.00)
	node("MXCB_65", 6500.00, 0.00, 6250.00)
	node("MXCB_06", 3536.53, 5.26, 2150.00)
	node("MXCB_07", 3623.05, 8.72, 2150.00)
	node("MXCB_08", 3697.00, 11.69, 2154.57)
	node("MXCB_09", 3769.81, 14.65, 2168.23)
	node("MXCB_10", 3840.39, 17.61, 2190.75)
	node("MXCB_11", 3907.66, 20.58, 2221.80)
	node("MXCB_12", 3970.59, 23.54, 2260.90)
	node("MXCB_13", 4028.21, 26.51, 2307.45)
	node("MXCB_14", 4079.66, 29.47, 2360.76)
	node("MXCB_15", 4164.00, 34.67, 2459.69)
	node("MXCB_16", 4248.33, 39.87, 2558.61)
	node("MXCB_17", 4332.66, 45.07, 2657.54)
	node("MXCB_18", 4419.69, 50.43, 2759.63)
	node("MXCB_19", 4506.72, 55.80, 2861.73)
	node("MXCB_20", 4545.64, 57.00, 2907.39)
	node("MXCB_21", 4585.65, 57.00, 2954.32)
	node("MXCB_22", 4669.98, 57.00, 3053.25)
	node("MXCB_23", 4754.31, 57.00, 3152.18)
	node("MXCB_24", 4838.65, 57.00, 3251.10)
	node("MXCB_25", 4916.80, 57.00, 3342.79)
	node("MXCB_26", 4994.96, 57.00, 3434.47)
	node("MXCB_27", 5073.12, 57.00, 3526.16)
	node("MXCB_28", 5091.64, 56.73, 3547.88)
	node("MXCB_29", 5112.04, 55.80, 3571.82)
	node("MXCB_30", 5189.57, 51.02, 3662.77)
	node("MXCB_31", 5267.10, 46.24, 3753.72)
	node("MXCB_32", 5344.63, 41.46, 3844.67)
	node("MXCB_33", 5348.83, 41.20, 3849.59)
	node("MXCB_34", 5387.75, 41.20, 3895.25)
	node("MXCB_35", 5457.71, 45.51, 3977.31)
	node("MXCB_36", 5527.67, 49.83, 4059.38)
	node("MXCB_37", 5597.63, 54.14, 4141.45)
	node("MXCB_38", 5624.54, 55.80, 4173.02)
	node("MXCB_39", 5663.46, 57.00, 4218.68)
	node("MXCB_40", 5681.78, 57.00, 4240.16)
	node("MXCB_41", 5720.70, 55.80, 4285.83)
	node("MXCB_42", 5785.66, 51.79, 4362.03)
	node("MXCB_43", 5850.62, 47.79, 4438.23)
	node("MXCB_44", 5934.95, 42.59, 4537.16)
	node("MXCB_45", 6019.28, 37.39, 4636.08)
	node("MXCB_46", 6103.62, 32.19, 4735.01)
	node("MXCB_47", 6187.95, 26.99, 4833.94)
	node("MXCB_48", 6272.28, 21.79, 4932.86)
	node("MXCB_49", 6356.61, 16.59, 5031.79)
	node("MXCB_50", 6399.14, 13.77, 5088.08)
	node("MXCB_51", 6434.77, 10.95, 5148.97)
	node("MXCB_52", 6463.01, 8.12, 5213.63)
	node("MXCB_53", 6483.47, 5.30, 5281.15)
	node("MXCB_54", 6495.85, 2.48, 5350.60)
	node("MXCB_55", 6497.73, 1.20, 5382.57)
	node("MXCB_56", 6500.00, 0.15, 5421.03)
	node("MXCB_57", 6500.00, 0.00, 5442.50)
	node("MXCB_58", 6500.00, 0.00, 5544.12)
	node("MXCB_59", 6500.00, 0.00, 5645.74)
	node("MXCB_60", 6500.00, 0.00, 5747.35)
	node("MXCB_61", 6500.00, 0.00, 5856.13)
	node("MXCB_62", 6500.00, 0.00, 5964.90)
	node("MXCB_63", 6500.00, 0.00, 6073.68)
	node("MXCB_64", 6500.00, 0.00, 6161.84)
	node("MXHB_02", 8900.00, 0.00, 2170.00)
	node("MXHB_03", 8900.00, 0.30, 2200.00)
	node("MXHB_45", 8250.00, 0.00, 6250.00)
	node("MXHB_04", 8900.00, 1.20, 2230.00)
	node("MXHB_05", 8900.00, 5.58, 2339.40)
	node("MXHB_06", 8900.00, 11.36, 2484.10)
	node("MXHB_07", 8900.00, 17.15, 2628.79)
	node("MXHB_08", 8895.82, 19.99, 2699.50)
	node("MXHB_09", 8883.33, 22.82, 2769.23)
	node("MXHB_10", 8853.97, 27.84, 2891.21)
	node("MXHB_11", 8824.60, 32.86, 3013.18)
	node("MXHB_12", 8795.24, 37.87, 3135.16)
	node("MXHB_13", 8765.87, 42.89, 3257.14)
	node("MXHB_14", 8736.51, 47.91, 3379.12)
	node("MXHB_15", 8707.14, 52.93, 3501.10)
	node("MXHB_16", 8690.35, 55.80, 3570.86)
	node("MXHB_17", 8676.30, 55.80, 3629.20)
	node("MXHB_18", 8644.63, 50.39, 3760.76)
	node("MXHB_19", 8630.59, 50.39, 3819.10)
	node("MXHB_20", 8619.05, 52.36, 3867.03)
	node("MXHB_21", 8598.91, 55.80, 3950.66)
	node("MXHB_22", 8584.87, 55.80, 4009.00)
	node("MXHB_23", 8557.91, 51.19, 4120.98)
	node("MXHB_24", 8530.95, 46.59, 4232.97)
	node("MXHB_25", 8501.59, 41.57, 4354.95)
	node("MXHB_26", 8472.22, 36.55, 4476.92)
	node("MXHB_27", 8442.86, 31.53, 4598.90)
	node("MXHB_28", 8413.49, 26.51, 4720.88)
	node("MXHB_29", 8384.13, 21.49, 4842.86)
	node("MXHB_30", 8354.76, 16.47, 4964.84)
	node("MXHB_31", 8325.40, 11.46, 5086.82)
	node("MXHB_32", 8296.03, 6.44, 5208.79)
	node("MXHB_33", 8266.67, 1.42, 5330.77)
	node("MXHB_34", 8265.70, 1.20, 5336.15)
	node("MXHB_35", 8255.13, 0.00, 5395.21)
	node("MXHB_36", 8254.18, 0.00, 5400.50)
	node("MXHB_37", 8250.00, 0.00, 5471.20)
	node("MXHB_38", 8250.00, 0.00, 5574.40)
	node("MXHB_39", 8250.00, 0.00, 5677.60)
	node("MXHB_40", 8250.00, 0.00, 5780.80)
	node("MXHB_41", 8250.00, 0.00, 5884.00)
	node("MXHB_42", 8250.00, 0.00, 5987.20)
	node("MXHB_43", 8250.00, 0.00, 6090.40)
	node("MXHB_44", 8250.00, 0.00, 6170.20)
	chain("CRing", { "MXCR_01", "MXCR_02", "MXCR_03", "MXCR_04", "MXCR_05", "MXCR_06", "MXCR_07", "MXCR_08", "MXCR_09", "MXCR_10", "MXCR_11", "MXCR_12", "MXCR_13", "MXCR_14", "MXCR_15", "MXCR_16", "MXCR_17", "MXCR_18", "MXCR_19", "MXCR_20", "MXCR_21", "MXCR_22", "MXCR_23", "MXCR_24", "MXCR_25", "MXCR_26", "MXCR_27", "MXCR_28", "MXCR_29", "MXCR_30", "MXCR_31", "MXCR_32", "MXCR_33", "MXCR_34", "MXCR_35", "MXCR_36", "MXCR_37", "MXCR_38", "MXCR_39", "MXCR_40", "MXCR_41", "MXCR_42", "MXCR_43", "MXCR_44", "MXCR_45", "MXCR_46", "MXCR_47", "MXCR_48", "MXCR_49", "MXCR_50", "MXCR_51", "MXCR_52", "MXCR_53", "MXCR_54", "MXCR_55", "MXCR_56", "MXCR_57", "MXCR_58", "MXCR_59", "MXCR_60", "MXCR_61", "MXCR_62", "MXCR_63", "MXCR_64", "MXCR_65", "MXCR_66", "MXCR_67", "MXCR_68", "MXCR_69", "MXCR_01" }, { kind = "highway" })
	chain("CAv0", { "MXC_5820_6720", "MXC_5820_7185", "MXC_5820_7650", "MXC_5820_8115", "MXC_5820_8580" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CAv1", { "MXC_6306_6720", "MXC_6306_7185", "MXC_6306_7650", "MXC_6306_8115", "MXC_6306_8580" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CAv2", { "MXC_6792_6720", "MXC_6792_7185", "MXC_6792_7650", "MXC_6792_8115", "MXC_6792_8580" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CAv3", { "MXC_7278_6720", "MXC_7278_7185", "MXC_7278_7650", "MXC_7278_8115", "MXC_7278_8580" }, { kind = "road", lanes = 4, width = 52, speed = 70, district = "CityC" })
	chain("CAv4", { "MXC_7764_6720", "MXC_7764_7185", "MXC_7764_7650", "MXC_7764_8115", "MXC_7764_8580" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CAv5", { "MXC_8250_6720", "MXC_8250_7185", "MXC_8250_7650", "MXC_8250_8115", "MXC_8250_8580" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CAv6", { "MXC_8736_6720", "MXC_8736_7185", "MXC_8736_7650", "MXC_8736_8115", "MXC_8736_8580" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CAv7", { "MXC_9222_6720", "MXC_9222_7185", "MXC_9222_7650", "MXC_9222_8115", "MXC_9222_8580" }, { kind = "road", lanes = 4, width = 52, speed = 70, district = "CityC" })
	chain("CAv8", { "MXC_9708_6720", "MXC_9708_7185", "MXC_9708_7650", "MXC_9708_8115", "MXC_9708_8580" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CAv9", { "MXC_10194_6720", "MXC_10194_7185", "MXC_10194_7650", "MXC_10194_8115", "MXC_10194_8580" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CAv10", { "MXC_10680_6720", "MXC_10680_7185", "MXC_10680_7650", "MXC_10680_8115", "MXC_10680_8580" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt0_0", { "MXC_5820_6720", "MXC_6306_6720" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt0_1", { "MXC_6306_6720", "MXC_6792_6720" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt0_2", { "MXC_6792_6720", "MXC_7278_6720" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt0_3", { "MXC_7278_6720", "MXC_7764_6720" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt0_4", { "MXC_7764_6720", "MXC_8250_6720" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt0_5", { "MXC_8250_6720", "MXC_8736_6720" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt0_6", { "MXC_8736_6720", "MXC_9222_6720" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt0_7", { "MXC_9222_6720", "MXC_9708_6720" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt0_8", { "MXC_9708_6720", "MXC_10194_6720" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt0_9", { "MXC_10194_6720", "MXC_10680_6720" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt1_0", { "MXC_5820_7185", "MXC_6306_7185" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt1_1", { "MXC_6306_7185", "MXC_6792_7185" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt1_2", { "MXC_6792_7185", "MXC_7278_7185" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt1_3", { "MXC_7278_7185", "MXC_7764_7185" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt1_4", { "MXC_7764_7185", "MXC_8250_7185" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt1_5", { "MXC_8250_7185", "MXC_8736_7185" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt1_6", { "MXC_8736_7185", "MXC_9222_7185" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt1_7", { "MXC_9222_7185", "MXC_9708_7185" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt1_8", { "MXC_9708_7185", "MXC_10194_7185" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt1_9", { "MXC_10194_7185", "MXC_10680_7185" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt2_0", { "MXC_5820_7650", "MXC_6306_7650" }, { kind = "road", lanes = 4, width = 52, speed = 70, district = "CityC" })
	chain("CSt2_1", { "MXC_6306_7650", "MXC_6792_7650" }, { kind = "road", lanes = 4, width = 52, speed = 70, district = "CityC" })
	chain("CSt2_2", { "MXC_6792_7650", "MXC_7278_7650" }, { kind = "road", lanes = 4, width = 52, speed = 70, district = "CityC" })
	chain("CSt2_3", { "MXC_7278_7650", "MXC_7764_7650" }, { kind = "road", lanes = 4, width = 52, speed = 70, district = "CityC" })
	chain("CSt2_4", { "MXC_7764_7650", "MXC_8250_7650" }, { kind = "road", lanes = 4, width = 52, speed = 70, district = "CityC" })
	chain("CSt2_5", { "MXC_8250_7650", "MXC_8736_7650" }, { kind = "road", lanes = 4, width = 52, speed = 70, district = "CityC" })
	chain("CSt2_6", { "MXC_8736_7650", "MXC_9222_7650" }, { kind = "road", lanes = 4, width = 52, speed = 70, district = "CityC" })
	chain("CSt2_7", { "MXC_9222_7650", "MXC_9708_7650" }, { kind = "road", lanes = 4, width = 52, speed = 70, district = "CityC" })
	chain("CSt2_8", { "MXC_9708_7650", "MXC_10194_7650" }, { kind = "road", lanes = 4, width = 52, speed = 70, district = "CityC" })
	chain("CSt2_9", { "MXC_10194_7650", "MXC_10680_7650" }, { kind = "road", lanes = 4, width = 52, speed = 70, district = "CityC" })
	chain("CSt3_0", { "MXC_5820_8115", "MXC_6306_8115" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt3_1", { "MXC_6306_8115", "MXC_6792_8115" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt3_2", { "MXC_6792_8115", "MXC_7278_8115" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt3_3", { "MXC_7278_8115", "MXC_7764_8115" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt3_4", { "MXC_7764_8115", "MXC_8250_8115" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt3_5", { "MXC_8250_8115", "MXC_8736_8115" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt3_6", { "MXC_8736_8115", "MXC_9222_8115" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt3_7", { "MXC_9222_8115", "MXC_9708_8115" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt3_8", { "MXC_9708_8115", "MXC_10194_8115" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt3_9", { "MXC_10194_8115", "MXC_10680_8115" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt4_0", { "MXC_5820_8580", "MXC_6306_8580" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt4_1", { "MXC_6306_8580", "MXC_6792_8580" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt4_2", { "MXC_6792_8580", "MXC_7278_8580" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt4_3", { "MXC_7278_8580", "MXC_7764_8580" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt4_4", { "MXC_7764_8580", "MXC_8250_8580" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt4_5", { "MXC_8250_8580", "MXC_8736_8580" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt4_6", { "MXC_8736_8580", "MXC_9222_8580" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt4_7", { "MXC_9222_8580", "MXC_9708_8580" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt4_8", { "MXC_9708_8580", "MXC_10194_8580" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CSt4_9", { "MXC_10194_8580", "MXC_10680_8580" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CLink0", { "MXC_6306_6720", "MXCR_02" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CLink1", { "MXC_6306_8580", "MXCR_52" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CLink2", { "MXC_7278_6720", "MXCR_06" }, { kind = "road", lanes = 4, width = 52, speed = 70, district = "CityC" })
	chain("CLink3", { "MXC_7278_8580", "MXCR_48" }, { kind = "road", lanes = 4, width = 52, speed = 70, district = "CityC" })
	chain("CLink4", { "MXC_8250_6720", "MXCR_10" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CLink5", { "MXC_8250_8580", "MXCR_44" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CLink6", { "MXC_9222_6720", "MXCR_14" }, { kind = "road", lanes = 4, width = 52, speed = 70, district = "CityC" })
	chain("CLink7", { "MXC_9222_8580", "MXCR_40" }, { kind = "road", lanes = 4, width = 52, speed = 70, district = "CityC" })
	chain("CLink8", { "MXC_10194_6720", "MXCR_18" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CLink9", { "MXC_10194_8580", "MXCR_36" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CLink10", { "MXC_5820_7185", "MXCR_63" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CLink11", { "MXC_10680_7185", "MXCR_25" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CLink12", { "MXC_5820_7650", "MXCR_61" }, { kind = "road", lanes = 4, width = 52, speed = 70, district = "CityC" })
	chain("CLink13", { "MXC_10680_7650", "MXCR_27" }, { kind = "road", lanes = 4, width = 52, speed = 70, district = "CityC" })
	chain("CLink14", { "MXC_5820_8115", "MXCR_59" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CLink15", { "MXC_10680_8115", "MXCR_29" }, { kind = "road", lanes = 2, width = 36, speed = 55, district = "CityC" })
	chain("CoastBridgeStub0", { "C150", "MXCB_02", "MXCB_03", "MXCB_04", "MXCB_05" }, { kind = "highway", traffic = false })
	chain("CoastBridgeStub1", { "MXCB_65", "MXCR_03" }, { kind = "highway", traffic = false })
	chain("CoastBridge", { "MXCB_05", "MXCB_06", "MXCB_07", "MXCB_08", "MXCB_09", "MXCB_10", "MXCB_11", "MXCB_12", "MXCB_13", "MXCB_14", "MXCB_15", "MXCB_16", "MXCB_17", "MXCB_18", "MXCB_19", "MXCB_20", "MXCB_21", "MXCB_22", "MXCB_23", "MXCB_24", "MXCB_25", "MXCB_26", "MXCB_27", "MXCB_28", "MXCB_29", "MXCB_30", "MXCB_31", "MXCB_32", "MXCB_33", "MXCB_34", "MXCB_35", "MXCB_36", "MXCB_37", "MXCB_38", "MXCB_39", "MXCB_40", "MXCB_41", "MXCB_42", "MXCB_43", "MXCB_44", "MXCB_45", "MXCB_46", "MXCB_47", "MXCB_48", "MXCB_49", "MXCB_50", "MXCB_51", "MXCB_52", "MXCB_53", "MXCB_54", "MXCB_55", "MXCB_56", "MXCB_57", "MXCB_58", "MXCB_59", "MXCB_60", "MXCB_61", "MXCB_62", "MXCB_63", "MXCB_64", "MXCB_65" }, { kind = "highway" })
	chain("HaloBridgeStub0", { "C2BS_33", "MXHB_02", "MXHB_03" }, { kind = "highway", traffic = false })
	chain("HaloBridgeStub1", { "MXHB_45", "MXCR_10" }, { kind = "highway", traffic = false })
	chain("HaloBridge", { "MXHB_03", "MXHB_04", "MXHB_05", "MXHB_06", "MXHB_07", "MXHB_08", "MXHB_09", "MXHB_10", "MXHB_11", "MXHB_12", "MXHB_13", "MXHB_14", "MXHB_15", "MXHB_16", "MXHB_17", "MXHB_18", "MXHB_19", "MXHB_20", "MXHB_21", "MXHB_22", "MXHB_23", "MXHB_24", "MXHB_25", "MXHB_26", "MXHB_27", "MXHB_28", "MXHB_29", "MXHB_30", "MXHB_31", "MXHB_32", "MXHB_33", "MXHB_34", "MXHB_35", "MXHB_36", "MXHB_37", "MXHB_38", "MXHB_39", "MXHB_40", "MXHB_41", "MXHB_42", "MXHB_43", "MXHB_44", "MXHB_45" }, { kind = "highway" })
end
-- MX SOUTH END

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
RoadNetwork.WorldBounds = { min = V(-2300, -60, -1550), max = V(15412, 960, 10712) } -- MX SOUTH: max was x 11150, z 2950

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
RoadNetwork.Signals = { "A2", "A3", "B2", "B3", "B4", "C3", "D1", "D2", "E_P", "E_UA", "E_UC", "N2", "UA3", "UB1", "UB3", "UC3", "SB_1", "SB_2", "C2O0", "C2H0", "C2O1", "C2H1", "C2O2", "C2H2", "C2O3", "C2H3", "C2O4", "C2H4", "C2O5", "C2H5", "C2G7500_576", "C2G8000_576", "C2G9800_576", "C2G10250_576", "MXC_10194_7650", "MXC_10680_7650", "MXC_5820_7650", "MXC_6306_7650", "MXC_6792_7650", "MXC_7278_6720", "MXC_7278_7185", "MXC_7278_7650", "MXC_7278_8115", "MXC_7278_8580", "MXC_7764_7650", "MXC_8250_7650", "MXC_8736_7650", "MXC_9222_6720", "MXC_9222_7185", "MXC_9222_7650", "MXC_9222_8115", "MXC_9222_8580", "MXC_9708_7650" }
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
RoadNetwork.SlipRoads = { -- MX SOUTH (was {}: the old map's slip roads stay off)
	{ node = "MXCR_02", street = "MXC_6306_6720", exit = 110, merge = 110, reach = 80 },
	{ node = "MXCR_52", street = "MXC_6306_8580", exit = 110, merge = 110, reach = 80 },
	{ node = "MXCR_06", street = "MXC_7278_6720", exit = 110, merge = 110, reach = 80 },
	{ node = "MXCR_48", street = "MXC_7278_8580", exit = 110, merge = 110, reach = 80 },
	{ node = "MXCR_10", street = "MXC_8250_6720", exit = 110, merge = 110, reach = 80 },
	{ node = "MXCR_44", street = "MXC_8250_8580", exit = 110, merge = 110, reach = 80 },
	{ node = "MXCR_14", street = "MXC_9222_6720", exit = 110, merge = 110, reach = 80 },
	{ node = "MXCR_40", street = "MXC_9222_8580", exit = 110, merge = 110, reach = 80 },
	{ node = "MXCR_18", street = "MXC_10194_6720", exit = 110, merge = 110, reach = 80 },
	{ node = "MXCR_36", street = "MXC_10194_8580", exit = 110, merge = 110, reach = 80 },
	{ node = "MXCR_63", street = "MXC_5820_7185", exit = 110, merge = 110, reach = 80 },
	{ node = "MXCR_25", street = "MXC_10680_7185", exit = 110, merge = 110, reach = 80 },
	{ node = "MXCR_61", street = "MXC_5820_7650", exit = 110, merge = 110, reach = 80 },
	{ node = "MXCR_27", street = "MXC_10680_7650", exit = 110, merge = 110, reach = 80 },
	{ node = "MXCR_59", street = "MXC_5820_8115", exit = 110, merge = 110, reach = 80 },
	{ node = "MXCR_29", street = "MXC_10680_8115", exit = 110, merge = 110, reach = 80 },
	{ node = "MXCR_03", road = "CoastBridgeStub1", exit = 110, merge = 110, reach = 80 },
	{ node = "MXCR_10", road = "HaloBridgeStub1", exit = 110, merge = 110, reach = 80 },
	{ node = "C2BS_33", road = "HaloBridgeStub0", exit = 110, merge = 110, reach = 80 },
} -- MX SOUTH SLIP END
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
