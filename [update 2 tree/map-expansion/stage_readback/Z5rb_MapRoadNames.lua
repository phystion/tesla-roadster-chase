--!strict
-- MapRoadNames (heist, MAP): street and highway names written along the roads on the map, the way Apple Maps does
-- (user, 2026-11-06: "for streets and highways add text like apple maps").
--   * The names are the ones on the world's own street signs (the map builder build/map/streetfurniture.lua
--     names every RoadNetwork edge for its blade signs: COLNAME / ROWNAME for the Downtown grid, ROADNAME for the
--     rest), in title case: "Aspen Ave", "1st St", "Ring Hwy", "Coast Hwy"... So the map and the signs agree.
--     All fictional (EMBER BAY). One table here (NAMES): change a name in both places.
--   * Each name's edges are joined into polylines (through nodes where only that street goes on), simplified.
--   * place(k, opts): where the labels go at a zoom of k HUD units per stud: on straight stretches only (the text is
--     straight), turned with the road but never upside down, repeated along long roads (every REPEAT units), never
--     overlapping one another or the obstacles given (district names, markers); a north-south road's name reads from
--     the bottom up, the map convention. Highways first, then the longest
--     streets. A road too short for its name at this zoom gets none; side streets wait for a closer zoom.
--   * MapRoadNames.new(layer, X0, Z0, W, H, look) -> a renderer: :show(k, obstacles) lays the labels out on a canvas
--     layer (positions in canvas Scale, so a pan or a zoom moves them with the map for free; sizes in HUD units, so
--     the text stays one size on screen), reusing its TextLabels; :clear(); :destroy(); :count().
-- Client-only, nothing on require; RoadNetwork is read the first time it is needed.
local TextService = game:GetService("TextService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))

local MapRoadNames = {}

-- the world's street-sign names (build/map/streetfurniture.lua: COLNAME, ROWNAME, ROADNAME), title case
local COLNAME = { A = "Aspen Ave", B = "Broadway", C = "Central Ave", D = "Dunmore Ave" }
local ROWNAME = { ["1"] = "1st St", ["2"] = "2nd St", ["3"] = "3rd St", ["4"] = "4th St" }
local NAMES = {
	North = "North Blvd", East = "East Blvd", West = "West Rd", South = "South Rd", Park = "Park Blvd",
	Venue = "Venue Dr", Beach = "Beach Rd", Marina = "Marina Rd", Maple = "Maple St", Oak = "Oak St",
	Elm = "Elm St", Birch = "Birch St", Pine = "Pine St", Grand = "Grand Ave", UptownNorth = "Summit Blvd",
	UptownAve1 = "Gallery St", UptownAve3 = "Tower St", UptownCrossW = "Chestnut St", UptownCrossE = "Chestnut St",
	West3 = "Mesa Rd", Detour = "Detour Rd", Desert = "Desert Rd", Service = "Rail Rd", Skyway = "Skyway",
	EastViaduct = "East Viaduct", Ring = "Ring Hwy", Coast = "Coast Hwy", SouthLink = "South Link", -- (the map update, 2026-11-14: [update 2 tree/mt2/mapdata.lua)
	CoastBridge = "Coast Bridge", CoastBridgeStub0 = "Coast Bridge", CoastBridgeStub1 = "Coast Bridge", HaloBridge = "Halo Bridge", HaloBridgeStub0 = "Halo Bridge", HaloBridgeStub1 = "Halo Bridge", CRing = "Coral Loop", -- MX SOUTH ([update 2 tree/map-expansion/75_map.lua)
	WestwayBridge = "Westway", WestwayBridgeStub0 = "Westway", WestwayBridgeStub1 = "Westway", -- MX WEST ([update 2 tree/map-expansion/75_map.lua)
	WestwayBridge = "Westway", WestwayBridgeStub0 = "Westway", WestwayBridgeStub1 = "Westway", ZHarborLine = "Harbor Line", ZCircus = "Commons Circus", ZParkW = "Commons Way", ZParkE = "Commons Way", ZParkNE = "Broadway", ZParkSW = "Broadway", ZCrescentNWN = "Linden Crescent", ZCrescentNWS = "Linden Crescent", ZCrescentSWN = "Ash Crescent", ZCrescentSWS = "Ash Crescent", ZCourtW5 = "Mercer Court", ZCourtW7 = "Bleeker Court", ZCourtN4 = "Tower Court", ZCourtN7 = "Pine Court", ZCourtS4 = "Garden Court", ZCourtS7 = "Anchor Court", ZLaneVA = "Grove Lane", ZLaneVB = "Grove Lane", ZLaneUA = "Hudson Lane", ZLaneUB = "Hudson Lane", ZLaneEA = "Water Lane", ZLaneEB = "Water Lane", ZPier1 = "Pier 1", ZPier3 = "Pier 3", -- MX WEST ([update 2 tree/map-expansion/75_map.lua)
	EastwayStub0 = "Eastway", Eastway = "Eastway", EastwayStub1 = "Eastway", HaloBridgeNorth = "Halo Bridge", HaloSpurStub0 = "Halo Spur", HaloSpur = "Halo Spur", HaloSpurStub1 = "Halo Spur", MesaRoadStub0 = "Mesa Road", MesaRoad = "Mesa Road", MesaRoadStub1 = "Mesa Road", NorthSpurStub0 = "North Spur", NorthSpur = "North Spur", NorthSpurStub1 = "North Spur", WestwayStub0 = "Westway", Westway = "Westway", WestwayStub1 = "Westway", JStrip = "The Strip", -- MX MAIN ([update 2 tree/map-expansion/75_map.lua)
	EastwayBridge = "Eastway", EastwayBridgeStub0 = "Eastway", EastwayBridgeStub1 = "Eastway", ERing = "Summit Loop", -- MX EAST ([update 2 tree/map-expansion/75_map.lua)
	EastwayStub0 = "Eastway", Eastway = "Eastway", EastwayStub1 = "Eastway", HaloBridgeNorth = "Halo Bridge", HaloSpurStub0 = "Halo Spur", HaloSpur = "Halo Spur", HaloSpurStub1 = "Halo Spur", MesaRoadStub0 = "Mesa Road", MesaRoad = "Mesa Road", MesaRoadStub1 = "Mesa Road", NorthSpurStub0 = "North Spur", NorthSpur = "North Spur", NorthSpurStub1 = "North Spur", WestwayStub0 = "Westway", Westway = "Westway", WestwayStub1 = "Westway", JStrip = "The Strip", JStarCircus = "Jackpot Circus", JStarN = "The Strip", JStarS = "The Strip", JStarRayNEa = "Ace Avenue", JStarRayNEb = "Ace Avenue", JStarRaySEa = "King Avenue", JStarRaySEb = "King Avenue", JStarRaySWa = "Queen Avenue", JStarRaySWb = "Queen Avenue", JStarRayNWa = "Jack Avenue", JStarRayNWb = "Jack Avenue", JStarIn0a = "Crown Ring", JStarIn0b = "Crown Ring", JStarIn1a = "Crown Ring", JStarIn1b = "Crown Ring", JStarIn2a = "Crown Ring", JStarIn2b = "Crown Ring", JStarIn3a = "Crown Ring", JStarIn3b = "Crown Ring", JStarIn4a = "Crown Ring", JStarIn4b = "Crown Ring", JStarIn5a = "Crown Ring", JStarIn5b = "Crown Ring", JStarOutEa = "Golden Ring", JStarOutEmid = "Golden Ring", JStarOutEb = "Golden Ring", JStarOutWb = "Golden Ring", JStarOutWmid = "Golden Ring", JStarOutWa = "Golden Ring", JStarFeedE = "Spade Street", JStarFeedW = "Club Street", JStarHookNa = "Diamond Lane", JStarHookNb = "Diamond Lane", JStarHookSa = "Heart Lane", JStarHookSb = "Heart Lane", JStarLaneNW = "Chip Lane", JStarLaneSW = "Token Lane", -- MX MAIN ([update 2 tree/map-expansion/75_map.lua)
	CoastBridge = "Coast Bridge", CoastBridgeStub0 = "Coast Bridge", CoastBridgeStub1 = "Coast Bridge", HaloBridge = "Halo Bridge", HaloBridgeStub0 = "Halo Bridge", HaloBridgeStub1 = "Halo Bridge", CRing = "Coral Loop", CZSpine = "Sea Fan Crescent", CZOuter = "Coral Crescent", CZBeach = "Beach Drive", CZAxisa1 = "Lagoon Way", CZAxisa2 = "Lagoon Way", CZAxisb = "Lagoon Way", CZIbis1 = "Ibis Way", CZIbis2 = "Ibis Way", CZPelican1 = "Pelican Way", CZPelican2 = "Pelican Way", CZHeron1 = "Heron Way", CZHeron2 = "Heron Way", CZEgret1 = "Egret Way", CZEgret2 = "Egret Way", CZLanea1 = "Pearl Lane", CZLanea2 = "Pearl Lane", CZLaneb1 = "Pearl Lane", CZLaneb2 = "Pearl Lane", CZLanec1 = "Pearl Lane", CZLanec2 = "Pearl Lane", CZMarlin = "Marlin Way", CZTarpon1 = "Tarpon Way", CZTarpon2 = "Tarpon Way", CZSandpiper = "Sandpiper Way", CZPlover = "Plover Way", -- MX SOUTH ([update 2 tree/map-expansion/75_map.lua)
	WestwayBridge = "Westway", WestwayBridgeStub0 = "Westway", WestwayBridgeStub1 = "Westway", ZHarborLine = "Harbor Line", ZCircus = "Commons Circus", ZParkW = "Commons Way", ZParkE = "Commons Way", ZParkNE = "Broadway", ZParkSW = "Broadway", ZCrescentNWN = "Linden Crescent", ZCrescentNWS = "Linden Crescent", ZCrescentSWN = "Ash Crescent", ZCrescentSWS = "Ash Crescent", ZCourtW5 = "Mercer Court", ZCourtW7 = "Bleeker Court", ZCourtN4 = "Tower Court", ZCourtN7 = "Pine Court", ZCourtS4 = "Garden Court", ZCourtS7 = "Anchor Court", ZLaneUA = "Hudson Lane", ZLaneUB = "Hudson Lane", ZLaneEA = "Water Lane", ZLaneEB = "Water Lane", ZPier1 = "Pier 1", ZPier3 = "Pier 3", WDiagT1 = "Broadway", WDiagT2 = "Broadway", WDiagT3 = "Broadway", WDiagT4 = "Broadway", WDiagT5 = "Broadway", TL5 = "Linden Row", TL6 = "Mill Street", TL7 = "Cooper Street", TL4 = "Rigging Row", TL8 = "Wharf Street", TL9 = "Quay Street", TL10 = "Net Street", TC1a = "Chandler Avenue", TC1b1 = "Chandler Avenue", TC1b2 = "Chandler Avenue", TC1c1 = "Chandler Avenue", TC1c2 = "Chandler Avenue", TC1d1 = "Chandler Avenue", TC1d2 = "Chandler Avenue", TC1e1 = "Chandler Avenue", TC1e2 = "Chandler Avenue", TC1f = "Chandler Avenue", TC2Na = "Grove Avenue", TC2Nb1 = "Grove Avenue", TC2Nb2 = "Grove Avenue", TC2Nc1 = "Grove Avenue", TC2Nc2 = "Grove Avenue", TC2Sa = "Grove Avenue", TC2Sb1 = "Grove Avenue", TC2Sb2 = "Grove Avenue", TC2Sc1 = "Grove Avenue", TC2Sc2 = "Grove Avenue", TC4 = "Pier Lane", TC0 = "Tackle Street", TAsh = "Ash Lane", TRopeA1 = "Rope Lane", TRopeA2 = "Rope Lane", TRopeB1 = "Rope Lane", TRopeB2 = "Rope Lane", TRopeC1 = "Rope Lane", TRopeC2 = "Rope Lane", TTar1 = "Tar Lane", TTar2 = "Tar Lane", TNet1 = "Net Lane", TNet2 = "Net Lane", -- MX WEST ([update 2 tree/map-expansion/75_map.lua)
	SkyRoadStub0 = "Sky Road", SkyRoad = "Sky Road", SkyTurnLow = "Sky Road", SkyTurnHigh = "Sky Road", SkyRoadStub1 = "Sky Road", -- MX SKY ([update 2 tree/map-expansion/75_map.lua)
	EastwayStub0 = "Eastway", Eastway = "Eastway", EastwayStub1 = "Eastway", HaloBridgeNorth = "Halo Bridge", HaloSpurStub0 = "Halo Spur", HaloSpur = "Halo Spur", HaloSpurStub1 = "Halo Spur", MesaRoadStub0 = "Mesa Road", MesaRoad = "Mesa Road", MesaRoadStub1 = "Mesa Road", NorthSpurStub0 = "North Spur", NorthSpur = "North Spur", NorthSpurStub1 = "North Spur", WestwayStub0 = "Westway", Westway = "Westway", WestwayStub1 = "Westway", JStrip = "The Strip", LoopWestGate = "The Loop", LoopWestTube = "The Loop", LoopVaultRing = "The Vault", LoopEastTube = "The Loop", LoopSpiral = "The Spiral", LoopEastGate = "The Loop", JStarCircus = "Jackpot Circus", JStarN = "The Strip", JStarS = "The Strip", JStarRayNEa = "Ace Avenue", JStarRayNEb = "Ace Avenue", JStarRaySEa = "King Avenue", JStarRaySEb = "King Avenue", JStarRaySWa = "Queen Avenue", JStarRaySWb = "Queen Avenue", JStarRayNWa = "Jack Avenue", JStarRayNWb = "Jack Avenue", JStarIn0a = "Crown Ring", JStarIn0b = "Crown Ring", JStarIn1a = "Crown Ring", JStarIn1b = "Crown Ring", JStarIn2a = "Crown Ring", JStarIn2b = "Crown Ring", JStarIn3a = "Crown Ring", JStarIn3b = "Crown Ring", JStarIn4a = "Crown Ring", JStarIn4b = "Crown Ring", JStarIn5a = "Crown Ring", JStarIn5b = "Crown Ring", JStarOutEa = "Golden Ring", JStarOutEmid = "Golden Ring", JStarOutEb = "Golden Ring", JStarOutWb = "Golden Ring", JStarOutWmid = "Golden Ring", JStarOutWa = "Golden Ring", JStarFeedE = "Spade Street", JStarFeedW = "Club Street", JStarHookNa = "Diamond Lane", JStarHookNb = "Diamond Lane", JStarHookSa = "Heart Lane", JStarHookSb = "Heart Lane", JStarLaneNW = "Chip Lane", JStarLaneSW = "Token Lane", -- MX MAIN ([update 2 tree/map-expansion/75_map.lua)
	WestwayBridge = "Westway", WestwayBridgeStub0 = "Westway", WestwayBridgeStub1 = "Westway", ZHarborLine = "Harbor Line", ZCircus = "Commons Circus", ZParkW = "Commons Way", ZParkE = "Commons Way", ZParkNE = "Broadway", ZParkSW = "Broadway", ZCrescentNWN = "Linden Crescent", ZCrescentNWS = "Linden Crescent", ZCrescentSWN = "Ash Crescent", ZCrescentSWS = "Ash Crescent", ZCourtW5 = "Mercer Court", ZCourtW7 = "Bleeker Court", ZCourtN4 = "Tower Court", ZCourtN7 = "Pine Court", ZCourtS4 = "Garden Court", ZCourtS7 = "Anchor Court", ZLaneUA = "Hudson Lane", ZLaneUB = "Hudson Lane", ZLaneEA = "Water Lane", ZLaneEB = "Water Lane", ZPier1 = "Pier 1", ZPier3 = "Pier 3", WDiagT1 = "Broadway", WDiagT2 = "Broadway", WDiagT3 = "Broadway", WDiagT4 = "Broadway", WDiagT5 = "Broadway", TL5 = "Linden Row", TL6 = "Mill Street", TL7 = "Cooper Street", TL4 = "Rigging Row", TL8 = "Wharf Street", TL9 = "Quay Street", TL10 = "Net Street", TC1a = "Chandler Avenue", TC1b1 = "Chandler Avenue", TC1b2 = "Chandler Avenue", TC1c1 = "Chandler Avenue", TC1c2 = "Chandler Avenue", TC1d1 = "Chandler Avenue", TC1d2 = "Chandler Avenue", TC1e = "Chandler Avenue", TC2Na = "Grove Avenue", TC2Nb1 = "Grove Avenue", TC2Nb2 = "Grove Avenue", TC2Nc1 = "Grove Avenue", TC2Nc2 = "Grove Avenue", TC2Sa = "Grove Avenue", TC2Sb1 = "Grove Avenue", TC2Sb2 = "Grove Avenue", TC2Sc1 = "Grove Avenue", TC2Sc2 = "Grove Avenue", TC4 = "Pier Lane", TC0 = "Tackle Street", TAsh = "Ash Lane", TRopeA1 = "Rope Lane", TRopeA2 = "Rope Lane", TRopeB1 = "Rope Lane", TRopeB2 = "Rope Lane", TRopeC1 = "Rope Lane", TRopeC2 = "Rope Lane", TTar1 = "Tar Lane", TTar2 = "Tar Lane", TNet1 = "Net Lane", TNet2 = "Net Lane", -- MX WEST ([update 2 tree/map-expansion/75_map.lua)
	EastwayStub0 = "Eastway", Eastway = "Eastway", EastwayStub1 = "Eastway", HaloBridgeNorth = "Halo Bridge", HaloSpurStub0 = "Halo Spur", HaloSpur = "Halo Spur", HaloSpurStub1 = "Halo Spur", MesaRoadStub0 = "Mesa Road", MesaRoad = "Mesa Road", MesaRoadStub1 = "Mesa Road", NorthSpurStub0 = "North Spur", NorthSpur = "North Spur", NorthSpurStub1 = "North Spur", WestwayStub0 = "Westway", Westway = "Westway", WestwayStub1 = "Westway", JStrip = "The Strip", LoopWestGate = "The Loop", LoopWestTube = "The Loop", LoopVaultRing = "The Vault", LoopEastTube = "The Loop", LoopSpiral = "The Spiral", LoopEastGate = "The Loop", JStarCircus = "Jackpot Circus", JStarN = "The Strip", JStarS = "The Strip", JStarRayNEa = "Ace Avenue", JStarRayNEb = "Ace Avenue", JStarRaySEa = "King Avenue", JStarRaySEb = "King Avenue", JStarRaySWa = "Queen Avenue", JStarRaySWb = "Queen Avenue", JStarRayNWa = "Jack Avenue", JStarRayNWb = "Jack Avenue", JStarIn0a = "Crown Ring", JStarIn0b = "Crown Ring", JStarIn1a = "Crown Ring", JStarIn1b = "Crown Ring", JStarIn2a = "Crown Ring", JStarIn2b = "Crown Ring", JStarIn3a = "Crown Ring", JStarIn3b = "Crown Ring", JStarIn4a = "Crown Ring", JStarIn4b = "Crown Ring", JStarIn5a = "Crown Ring", JStarIn5b = "Crown Ring", JStarOutEa = "Golden Ring", JStarOutEmid = "Golden Ring", JStarOutEb = "Golden Ring", JStarOutWb = "Golden Ring", JStarOutWmid = "Golden Ring", JStarOutWa = "Golden Ring", JStarFeedE = "Spade Street", JStarFeedW = "Club Street", JStarHookNa = "Diamond Lane", JStarHookNb = "Diamond Lane", JStarHookSa = "Heart Lane", JStarHookSb = "Heart Lane", JStarLaneNW = "Chip Lane", JStarLaneSW = "Token Lane", HelixCyanN = "Cyan Way", HelixCyanS = "Cyan Way", HelixMagentaN = "Magenta Way", HelixMagentaS = "Magenta Way", HelixAeroW = "Aero East", HelixAeroC1 = "Aero East", HelixAeroC2 = "Aero East", HelixAeroE = "Aero East", HelixRungNa = "North Rung", HelixRungNb = "North Rung", HelixRungSa = "South Rung", HelixRungSb = "South Rung", HelixLaneLaba = "Lab Lane", HelixLaneLabb = "Lab Lane", HelixLaneCapea = "Cape Lane", HelixLaneCapeb = "Cape Lane", HelixLaneDocka = "Dock Lane", HelixLaneDockb = "Dock Lane", HelixLaneGardena = "Garden Lane", HelixLaneGardenb = "Garden Lane", -- MX MAIN ([update 2 tree/map-expansion/75_map.lua)
	EastwayBridge = "Eastway", EastwayBridgeStub0 = "Eastway", EastwayBridgeStub1 = "Eastway", ERing = "Summit Loop", Z4Foot = "Foot Road", Z4T1a = "Lower Terrace", Z4T1b = "Lower Terrace", Z4T2a = "Upper Terrace", Z4T2b = "Upper Terrace", Z4BendN = "North Bend", Z4BendS = "South Bend", Z4LinkNa = "Goat Steps", Z4LinkNb = "Goat Steps", Z4LinkSa = "Bell Steps", Z4LinkSb = "Bell Steps", Z4Lane1an = "Sledge Lane", Z4Lane1as = "Sledge Lane", Z4Lane1bn = "Lantern Lane", Z4Lane1bs = "Lantern Lane", Z4Lane2an = "Larch Lane", Z4Lane2as = "Larch Lane", Z4Lane2bn = "Woodpile Lane", Z4Lane2bs = "Woodpile Lane", Z4LegMill = "Mill Row", Z4LegDairy = "Dairy Row", Z4LegTannery = "Tannery Row", Z4LegBrewery = "Brewery Row", EOver1 = "North Stair", EOver2 = "Grand Stair", EOver3 = "South Stair", -- MX EAST ([update 2 tree/map-expansion/75_map.lua)
}
MapRoadNames.NAMES = NAMES

-- look (HUD units)
local SIZE = { highway = 12.5, road = 11, dirt = 10 } -- text size by road kind (phones x PHONE_K; the minimap its own)
local PHONE_K = 1 -- (phones' HUD scale already makes it ~10 px: smaller didn't read)
local MINI = { highway = 9, road = 8.5, dirt = 8 }
local COLOR = {
	highway = Color3.fromRGB(250, 240, 216), -- a warm white: the highways read first
	road = Color3.fromRGB(226, 230, 236),
	dirt = Color3.fromRGB(214, 200, 174),
}
local HALO = Color3.fromRGB(12, 14, 18)
local FONT = UIKit.F.body
local MIN_K = { highway = 0, road = 0.17, dirt = 0.24 } -- below these zooms a kind gets no names (the whole-map view)
local REPEAT = 520 -- units between two labels of one road
local PAD = 7 -- units of road kept clear before and after a name
local GAP = 5 -- units between two labels' boxes
local SIMPLIFY = 2 -- studs

local function isGrid(n: string): boolean
	return string.match(n, "^[ABCD][1234]$") ~= nil
end

-- the sign name of a RoadNetwork edge (the map builder's streetName, word for word, in title case)
function MapRoadNames.nameOf(e: any): string?
	if e.road == "City" then
		if (e.a == "V1" and e.b == "VG") or (e.a == "VG" and e.b == "V1") then
			return "Venue Dr"
		end
		if isGrid(e.a) and isGrid(e.b) and string.sub(e.a, 1, 1) == string.sub(e.b, 1, 1) then
			return COLNAME[string.sub(e.a, 1, 1)]
		end
		local g = if isGrid(e.a) then e.a else e.b
		return ROWNAME[string.sub(g, 2, 2)] or "1st St"
	end
	return NAMES[e.road]
end

---------------------------------------------------------------------------------------------------------------------
-- Named polylines (once per client)
---------------------------------------------------------------------------------------------------------------------
export type Road = {
	name: string,
	kind: string,
	elevated: boolean,
	xs: { number },
	zs: { number },
	cum: { number },
	len: number,
}

local cache: { Road }? = nil

local function simplify(xs: { number }, zs: { number }, tol: number): ({ number }, { number })
	local n = #xs
	if n <= 2 then
		return xs, zs
	end
	local keep = table.create(n, false)
	keep[1], keep[n] = true, true
	local stack = { { 1, n } }
	while #stack > 0 do
		local seg = table.remove(stack) :: { number }
		local a, b = seg[1], seg[2]
		local dx, dz = xs[b] - xs[a], zs[b] - zs[a]
		local len = math.sqrt(dx * dx + dz * dz)
		local worst, wi = -1, -1
		for i = a + 1, b - 1 do
			local px, pz = xs[i] - xs[a], zs[i] - zs[a]
			local d = if len > 1e-6 then math.abs(px * dz - pz * dx) / len else math.sqrt(px * px + pz * pz)
			if d > worst then
				worst, wi = d, i
			end
		end
		if worst > tol then
			keep[wi] = true
			table.insert(stack, { a, wi })
			table.insert(stack, { wi, b })
		end
	end
	local ox, oz = {}, {}
	for i = 1, n do
		if keep[i] then
			table.insert(ox, xs[i])
			table.insert(oz, zs[i])
		end
	end
	return ox, oz
end

function MapRoadNames.roads(): { Road }?
	if cache then
		return cache
	end
	local RN = UIKit.optional("RoadNetwork")
	if type(RN) ~= "table" or type(RN.Nodes) ~= "table" or type(RN.Edges) ~= "table" then
		return nil
	end
	local nodes = RN.Nodes
	-- per name: node -> links { to, id }
	local graphs: { [string]: any } = {}
	local order: { string } = {}
	for i, e in RN.Edges do
		local a, b = e.a or e[1], e.b or e[2]
		local name = MapRoadNames.nameOf(e)
		if name and typeof(nodes[a]) == "Vector3" and typeof(nodes[b]) == "Vector3" then
			local g = graphs[name]
			if not g then
				g = { adj = {}, kind = e.kind or "road" }
				graphs[name] = g
				table.insert(order, name)
			end
			g.adj[a] = g.adj[a] or {}
			g.adj[b] = g.adj[b] or {}
			table.insert(g.adj[a], { to = b, id = i })
			table.insert(g.adj[b], { to = a, id = i })
		end
	end
	local out: { Road } = {}
	for _, name in order do
		local g = graphs[name]
		local used: { [number]: boolean } = {}
		local function walk(start: string, link: any)
			local chain = { start }
			local l = link
			while true do
				used[l.id] = true
				local nxt = l.to
				table.insert(chain, nxt)
				local list = g.adj[nxt]
				if nxt == start or #list ~= 2 then
					break
				end
				local nextLink = nil
				for _, c in list do
					if c.id ~= l.id and not used[c.id] then
						nextLink = c
						break
					end
				end
				if not nextLink then
					break
				end
				l = nextLink
			end
			local xs, zs = {}, {}
			local ySum = 0
			for _, nn in chain do
				local p = nodes[nn]
				table.insert(xs, p.X)
				table.insert(zs, p.Z)
				ySum += p.Y
			end
			local elevated = ySum / #chain > 8
			xs, zs = simplify(xs, zs, SIMPLIFY)
			local cum = { 0 }
			for k = 2, #xs do
				cum[k] = cum[k - 1] + math.sqrt((xs[k] - xs[k - 1]) ^ 2 + (zs[k] - zs[k - 1]) ^ 2)
			end
			if cum[#cum] > 1 then
				table.insert(out, { name = name, kind = g.kind, elevated = elevated, xs = xs, zs = zs, cum = cum, len = cum[#cum] })
			end
		end
		for node, list in g.adj do
			if #list ~= 2 then
				for _, link in list do
					if not used[link.id] then
						walk(node, link)
					end
				end
			end
		end
		for node, list in g.adj do -- closed loops (the Ring)
			for _, link in list do
				if not used[link.id] then
					walk(node, link)
				end
			end
		end
	end
	-- highways first, then the longest
	table.sort(out, function(a, b)
		local ha, hb = a.kind == "highway", b.kind == "highway"
		if ha ~= hb then
			return ha
		end
		return a.len > b.len
	end)
	cache = out
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Placement
---------------------------------------------------------------------------------------------------------------------
export type Label = { text: string, x: number, z: number, rot: number, w: number, h: number, size: number, kind: string }

local widthCache: { [string]: Vector2 } = {}
local function textBox(text: string, size: number): Vector2
	local key = text .. "|" .. size
	local v = widthCache[key]
	if not v then
		local ok, r = pcall(function()
			return TextService:GetTextSize(text, size, FONT, Vector2.new(4000, 400))
		end)
		v = if ok then r else Vector2.new(#text * size * 0.56, size * 1.2)
		widthCache[key] = v :: Vector2
	end
	return v :: Vector2
end

-- the point at s studs along the road, and the index of its segment
local function pointAt(r: Road, s: number): (number, number, number)
	local cum = r.cum
	local n = #cum
	if s <= 0 then
		return r.xs[1], r.zs[1], 1
	elseif s >= cum[n] then
		return r.xs[n], r.zs[n], n - 1
	end
	local lo, hi = 1, n
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if cum[mid] <= s then
			lo = mid
		else
			hi = mid
		end
	end
	local t = (s - cum[lo]) / math.max(1e-6, cum[lo + 1] - cum[lo])
	return r.xs[lo] + (r.xs[lo + 1] - r.xs[lo]) * t, r.zs[lo] + (r.zs[lo + 1] - r.zs[lo]) * t, lo
end

-- straight enough from s0 to s1? (every vertex within tol of the chord, every segment within 20 degrees of it)
local COS20 = math.cos(math.rad(20))
local function straight(r: Road, s0: number, s1: number, tol: number): (boolean, number, number, number, number)
	local x0, z0, i0 = pointAt(r, s0)
	local x1, z1, i1 = pointAt(r, s1)
	local dx, dz = x1 - x0, z1 - z0
	local len = math.sqrt(dx * dx + dz * dz)
	if len < 1e-3 then
		return false, x0, z0, x1, z1
	end
	local ux, uz = dx / len, dz / len
	for i = i0 + 1, i1 do
		local px, pz = r.xs[i] - x0, r.zs[i] - z0
		if math.abs(px * uz - pz * ux) > tol then
			return false, x0, z0, x1, z1
		end
	end
	for i = i0, i1 do
		local sx, sz = r.xs[i + 1] - r.xs[i], r.zs[i + 1] - r.zs[i]
		local sl = math.sqrt(sx * sx + sz * sz)
		if sl > 1e-3 and (sx * ux + sz * uz) / sl < COS20 then
			return false, x0, z0, x1, z1
		end
	end
	return true, x0, z0, x1, z1
end

-- two turned boxes (centre, half sizes, angle in radians) overlap? (separating axes)
local function overlap(a: any, b: any): boolean
	local dx, dz = b.cx - a.cx, b.cz - a.cz
	for _, box in { a, b } do
		for _, ang in { box.a, box.a + math.pi / 2 } do
			local nx, nz = math.cos(ang), math.sin(ang)
			local ra = a.hw * math.abs(math.cos(a.a) * nx + math.sin(a.a) * nz) + a.hh * math.abs(-math.sin(a.a) * nx + math.cos(a.a) * nz)
			local rb = b.hw * math.abs(math.cos(b.a) * nx + math.sin(b.a) * nz) + b.hh * math.abs(-math.sin(b.a) * nx + math.cos(b.a) * nz)
			if math.abs(dx * nx + dz * nz) > ra + rb then
				return false
			end
		end
	end
	return true
end
MapRoadNames.overlap = overlap

-- opts: { phone, mini (the minimap's smaller text), obstacles = { { x0, z0, x1, z1 } } (world studs), maxLabels }
function MapRoadNames.place(k: number, opts: any?): { Label }
	local o = opts or {}
	local roads = MapRoadNames.roads()
	local out: { Label } = {}
	if not roads or k <= 0 then
		return out
	end
	local placed: { any } = {}
	for _, ob in (o.obstacles or {}) :: { any } do
		table.insert(placed, { cx = (ob[1] + ob[3]) / 2 * k, cz = (ob[2] + ob[4]) / 2 * k, hw = math.abs(ob[3] - ob[1]) / 2 * k, hh = math.abs(ob[4] - ob[2]) / 2 * k, a = 0 })
	end
	local maxLabels = o.maxLabels or 400
	local sizeOf = if o.mini then MINI else SIZE
	local kf = if o.phone and not o.mini then PHONE_K else 1
	for _, r in roads do
		if k < (MIN_K[r.kind] or 0) and not o.mini then
			continue
		end
		local size = math.floor((sizeOf[r.kind] or sizeOf.road) * kf * 2 + 0.5) / 2
		local box = textBox(r.name, size)
		local w, h = box.X + 2, box.Y
		local L = (w + PAD * 2) / k -- studs of road the label needs
		if r.len < L * 1.02 then
			continue
		end
		local tol = math.max(1.5, 0.2 * h / k)
		local stride = math.max(L * 0.2, 10 / k)
		local spacing = math.max(REPEAT / k, L * 1.6)
		-- short roads: one name, as near the middle as it fits; long ones: from the start, every `spacing`
		local starts = {}
		if r.len < spacing * 1.5 then
			local mid = r.len / 2
			table.insert(starts, mid)
			for step = 1, 40 do
				local d = step * stride
				if mid - d < L / 2 and mid + d > r.len - L / 2 then
					break
				end
				table.insert(starts, mid - d)
				table.insert(starts, mid + d)
			end
		end
		local s = math.max(L / 2, spacing * 0.35) -- (the first name a little way in from the road's start)
		local function try(sc: number): boolean
			if sc < L / 2 or sc > r.len - L / 2 then
				return false
			end
			local ok, x0, z0, x1, z1 = straight(r, sc - L / 2, sc + L / 2, tol)
			if not ok then
				return false
			end
			local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
			local ang = math.atan2(z1 - z0, x1 - x0)
			-- never upside down; a north-south road reads from the bottom up (the map convention)
			if ang >= math.pi / 2 - 1e-6 then
				ang -= math.pi
			elseif ang < -math.pi / 2 - 1e-6 then
				ang += math.pi
			end
			local cand = { cx = cx * k, cz = cz * k, hw = w / 2 + GAP / 2, hh = h / 2 + GAP / 2, a = ang }
			for _, p in placed do
				if overlap(cand, p) then
					return false
				end
			end
			table.insert(placed, cand)
			table.insert(out, { text = r.name, x = cx, z = cz, rot = math.deg(ang), w = w, h = h, size = size, kind = r.kind })
			return true
		end
		if #starts > 0 then
			for _, sc in starts do
				if try(sc) then
					break
				end
			end
		else
			while s <= r.len - L / 2 and #out < maxLabels do
				if try(s) then
					s += spacing
				else
					s += stride
				end
			end
		end
		if #out >= maxLabels then
			break
		end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Renderer: TextLabels on a canvas layer
---------------------------------------------------------------------------------------------------------------------
local Renderer = {}
Renderer.__index = Renderer

-- layer: a Frame the size of the canvas (the world rect X0 / Z0 / W / H); look: { phone, mini, z }
function MapRoadNames.new(layer: GuiObject, X0: number, Z0: number, W: number, H: number, look: any?): any
	local self = setmetatable({}, Renderer) :: any
	self.layer = layer
	self.X0, self.Z0, self.W, self.H = X0, Z0, W, H
	self.look = look or {}
	self.pool = {}
	self.shown = 0
	return self
end

function Renderer:show(k: number, obstacles: { any }?): number
	local labels = MapRoadNames.place(k, { phone = self.look.phone, mini = self.look.mini, obstacles = obstacles, maxLabels = self.look.maxLabels })
	local z = self.look.z or 1
	for i, lb in labels do
		local t = self.pool[i]
		if not t then
			t = Instance.new("TextLabel")
			t.Name = "Road"
			t.BackgroundTransparency = 1
			t.BorderSizePixel = 0
			t.Font = FONT
			t.TextStrokeColor3 = HALO
			t.AnchorPoint = Vector2.new(0.5, 0.5)
			t.TextXAlignment = Enum.TextXAlignment.Center
			t.TextYAlignment = Enum.TextYAlignment.Center
			t.ZIndex = z
			t.Parent = self.layer
			self.pool[i] = t
		end
		t.Text = lb.text
		t.TextSize = lb.size
		t.TextColor3 = COLOR[lb.kind] or COLOR.road
		t.TextStrokeTransparency = if lb.kind == "highway" then 0.05 else 0.15
		t.Size = UDim2.fromOffset(math.ceil(lb.w + 2), math.ceil(lb.h + 2))
		t.Position = UDim2.fromScale((lb.x - self.X0) / self.W, (lb.z - self.Z0) / self.H)
		t.Rotation = lb.rot
		t.Visible = true
	end
	for i = #labels + 1, #self.pool do
		self.pool[i].Visible = false
	end
	self.shown = #labels
	self.last = labels
	return #labels
end

function Renderer:clear()
	for _, t in self.pool do
		t.Visible = false
	end
	self.shown = 0
end

function Renderer:count(): number
	return self.shown
end

function Renderer:destroy()
	for _, t in self.pool do
		t:Destroy()
	end
	self.pool = {}
end

return MapRoadNames
