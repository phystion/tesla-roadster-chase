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
-- MAP NAMES 2026-11-24 (contract M4; user: "see how main city has street names, and names of like different landmarks
-- and activities within the city, make it like that for all cities/locations on amp"): every drivable street of the
-- new land and of Halo City has a name: NEW_NAMES (one marked line per region, "-- MAP NAMES 2026-11-24 <region>",
-- written by [update 2 tree/map-expansion/map_names_text.lua from map_names.lua, THE ONE TABLE; never by hand), drawn
-- by this same renderer with the same zoom rules. A name is written short on the map the way the main city's are
-- ("Aspen Ave", "1st St"): MapRoadNames.short ("Chandler Avenue" -> "Chandler Ave"); the tables keep the full words.
-- Today's names are placed first, exactly as before; the new ones after them, never more in one map window than
-- Downtown's busiest window holds today at that zoom on that device (M4.caps, measured): lanes and courts give way
-- first, then the shortest streets.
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
-- MAP NAMES 2026-11-24 BEGIN (generated by [update 2 tree/map-expansion/map_names_text.lua from map_names.lua; never by hand)
local M4 = {
	short = { Avenue = "Ave", Boulevard = "Blvd", Drive = "Dr", Road = "Rd", Street = "St" },
	lastClass = { "Lane", "Court", "Row", "Steps", "Circle", "Spur", "Pier", "Link" },
	caps = { pc = { window = { 1184, 574 }, steps = { { 0.0251, 2 }, { 0.0276, 5 }, { 0.0304, 6 }, { 0.0334, 6 }, { 0.0367, 5 }, { 0.0404, 5 }, { 0.0444, 6 }, { 0.0489, 9 }, { 0.0538, 8 }, { 0.0591, 8 }, { 0.0651, 7 }, { 0.0716, 7 }, { 0.0787, 8 }, { 0.0866, 7 }, { 0.0953, 8 }, { 0.1048, 8 }, { 0.1153, 7 }, { 0.1268, 8 }, { 0.1395, 7 }, { 0.1534, 8 }, { 0.1688, 8 }, { 0.1699, 8 }, { 0.17, 28 }, { 0.1856, 28 }, { 0.2042, 28 }, { 0.2246, 27 }, { 0.2399, 26 }, { 0.24, 28 }, { 0.2471, 27 }, { 0.2718, 28 }, { 0.299, 27 }, { 0.3289, 25 }, { 0.3617, 22 }, { 0.3979, 22 }, { 0.4377, 20 }, { 0.4815, 20 }, { 0.5296, 19 }, { 0.5826, 17 }, { 0.6409, 16 }, { 0.7049, 15 }, { 0.7754, 14 }, { 0.85, 13 } } }, phone = { window = { 820, 336 }, steps = { { 0.0147, 1 }, { 0.0162, 1 }, { 0.0178, 1 }, { 0.0196, 1 }, { 0.0215, 1 }, { 0.0237, 2 }, { 0.026, 2 }, { 0.0287, 5 }, { 0.0315, 5 }, { 0.0347, 4 }, { 0.0381, 4 }, { 0.0419, 2 }, { 0.0461, 2 }, { 0.0508, 2 }, { 0.0558, 4 }, { 0.0614, 4 }, { 0.0676, 5 }, { 0.0743, 5 }, { 0.0817, 4 }, { 0.0899, 5 }, { 0.0989, 6 }, { 0.1088, 6 }, { 0.1197, 6 }, { 0.1317, 5 }, { 0.1448, 3 }, { 0.1593, 4 }, { 0.1699, 5 }, { 0.17, 18 }, { 0.1752, 18 }, { 0.1928, 19 }, { 0.212, 20 }, { 0.2332, 17 }, { 0.2399, 17 }, { 0.24, 18 }, { 0.2566, 20 }, { 0.2822, 19 }, { 0.3104, 17 }, { 0.3415, 16 }, { 0.3756, 15 }, { 0.4132, 13 }, { 0.4545, 13 }, { 0.5, 13 }, { 0.55, 12 }, { 0.605, 10 }, { 0.6655, 9 }, { 0.732, 7 }, { 0.8052, 7 }, { 0.85, 7 } } } },
}
local NEW_NAMES = {}
for _, part in {
	function() return { CAv3 = "Nautilus Avenue", CLink2 = "Nautilus Avenue", CLink3 = "Nautilus Avenue", CAv4 = "Whelk Avenue", CAv5 = "Abalone Avenue", CLink4 = "Abalone Avenue", CLink5 = "Abalone Avenue", CAv6 = "Limpet Avenue", CAv7 = "Murex Avenue", CLink6 = "Murex Avenue", CLink7 = "Murex Avenue", CAv8 = "Coquina Avenue", CAv9 = "Triton Avenue", CLink8 = "Triton Avenue", CLink9 = "Triton Avenue", CAv10 = "Volute Avenue", CSt0_3 = "Surf Street", CSt0_4 = "Surf Street", CSt0_5 = "Surf Street", CSt0_6 = "Surf Street", CSt0_7 = "Surf Street", CSt0_8 = "Surf Street", CSt0_9 = "Surf Street", CSt1_3 = "Shoal Street", CSt1_4 = "Shoal Street", CSt1_5 = "Shoal Street", CSt1_6 = "Shoal Street", CSt1_7 = "Shoal Street", CSt1_8 = "Shoal Street", CSt1_9 = "Shoal Street", CLink10 = "Shoal Street", CLink11 = "Shoal Street", CSt2_3 = "Tide Street", CSt2_4 = "Tide Street", CSt2_5 = "Tide Street", CSt2_6 = "Tide Street", CSt2_7 = "Tide Street", CSt2_8 = "Tide Street", CSt2_9 = "Tide Street", CLink12 = "Tide Street", CLink13 = "Tide Street", CSt3_3 = "Breaker Street", CSt3_4 = "Breaker Street", CSt3_5 = "Breaker Street", CSt3_6 = "Breaker Street", CSt3_7 = "Breaker Street", CSt3_8 = "Breaker Street", CSt3_9 = "Breaker Street", CLink14 = "Breaker Street", CLink15 = "Breaker Street", CSt4_3 = "Driftwood Street", CSt4_4 = "Driftwood Street", CSt4_5 = "Driftwood Street", CSt4_6 = "Driftwood Street", CSt4_7 = "Driftwood Street", CSt4_8 = "Driftwood Street", CSt4_9 = "Driftwood Street", CLink0 = "Cowrie Avenue", CLink1 = "Cowrie Avenue", } end, -- MAP NAMES 2026-11-24 MX SOUTH
	function() return { JAvWest = "Roulette Avenue", JAvEast = "Blackjack Avenue", JSt0_0 = "Fortune Street", JSt0_1 = "Fortune Street", JSt2_0 = "Silver Street", JSt2_1 = "Silver Street", JLink1 = "Silver Street", JSt3_0 = "Bonus Street", JSt3_1 = "Bonus Street", JLink2 = "Bonus Street", JSt4_0 = "Penny Street", JSt4_1 = "Penny Street", JLink3 = "Penny Street", JSt5_0 = "Dollar Street", JSt5_1 = "Dollar Street", JLink0 = "Lucky Street", TWMain = "High Street", TWSt0_0 = "Alder Street", TWSt0_1 = "Alder Street", TWSt1_0 = "Hazel Street", TWSt1_1 = "Hazel Street", TWSt2_0 = "Rowan Street", TWSt2_1 = "Rowan Street", TWSt3_0 = "Juniper Street", TWSt3_1 = "Juniper Street", TWSt4_0 = "Holly Street", TWSt4_1 = "Holly Street", TEMain = "Market Street", TESt0_0 = "Barley Street", TESt0_1 = "Barley Street", TESt1_0 = "Clover Street", TESt1_1 = "Clover Street", TESt2_0 = "Meadow Street", TESt2_1 = "Meadow Street", TESt3_0 = "Harvest Street", TESt3_1 = "Harvest Street", TESt4_0 = "Thistle Street", TESt4_1 = "Thistle Street", TNMain = "Front Street", TNEdgeNorth = "North Edge Road", TNEdgeSouth = "South Edge Road", TNSt0_0 = "Cactus Street", TNSt0_1 = "Cactus Street", TNSt1_0 = "Yucca Street", TNSt1_1 = "Yucca Street", TNSt2_0 = "Adobe Street", TNSt2_1 = "Adobe Street", TNSt3_0 = "Coyote Street", TNSt3_1 = "Coyote Street", TNSt4_0 = "Agave Street", TNSt4_1 = "Agave Street", TNSt5_0 = "Canyon Street", TNSt5_1 = "Canyon Street", TNSt6_0 = "Mesquite Street", TNSt6_1 = "Mesquite Street", JTowerRing = "Tower Circle", JTowerSpoke = "The Strip", JWelcomeSpoke = "The Strip", JWelcomeRing = "Welcome Circle", JSkyLink = "The Skyway", JSkyLeg = "The Skyway", JSkyway = "The Skyway", JSkyFoot = "The Skyway", JOldMain = "Main Street", JOldNW1 = "Saddle Street", JOldSE1 = "Spur Street", JOldMarket = "Market Lane", JOldSE2 = "Lasso Street", JCrescent = "The Crescent", JCourtE4 = "Motel Court", } end, -- MAP NAMES 2026-11-24 MX MAIN
	function() return { WRing = "Neon Ring", WAv1 = "Avenue A", WAv2 = "Avenue B", WLinkN2 = "Avenue B", WLinkS2 = "Avenue B", WAv3 = "Avenue C", WLinkN3 = "Avenue C", WLinkS3 = "Avenue C", WAv4 = "Avenue D", WAv5N = "Avenue E", WAv5S = "Avenue E", WLinkN5 = "Avenue E", WLinkS5 = "Avenue E", WAv6 = "Avenue F", WLinkN6 = "Avenue F", WLinkS6 = "Avenue F", WAv7 = "Avenue G", WAv8 = "Avenue H", WDiag6E = "Broadway", WDiag7W = "Broadway", WDiag7E = "Broadway", WDiag8W = "Broadway", WSt1_1 = "Canal Street", WSt1_2 = "Canal Street", WSt1_3 = "Canal Street", WSt1_4 = "Canal Street", WSt1_5 = "Canal Street", WSt1_6 = "Canal Street", WSt1_7 = "Canal Street", WSt2_1 = "Ferry Street", WSt2_2 = "Ferry Street", WSt2_3 = "Ferry Street", WSt2_4 = "Ferry Street", WSt2_5 = "Ferry Street", WSt2_6 = "Ferry Street", WSt2_7 = "Ferry Street", WSt3_1 = "Barge Street", WSt3_2 = "Barge Street", WSt3_3 = "Barge Street", WSt3_4 = "Barge Street", WSt3_5 = "Barge Street", WSt3_6 = "Barge Street", WSt3_7 = "Barge Street", WSt4_1 = "Keel Street", WSt4_2 = "Keel Street", WSt4_3 = "Keel Street", WSt4_4 = "Keel Street", WSt4_5 = "Keel Street", WSt4_6 = "Keel Street", WSt4_7W = "Keel Street", WSt4_7E = "Keel Street", WLinkW4 = "Keel Street", WLinkE4 = "Keel Street", WSt5_3 = "Ballast Street", WSt5_6W = "Ballast Street", WSt5_6E = "Ballast Street", WSt5_7 = "Ballast Street", WSt6_3 = "Cargo Street", WSt6_6 = "Cargo Street", WSt6_7 = "Cargo Street", WLinkW6 = "Cargo Street", WLinkE6 = "Cargo Street", WSt7_3 = "Tug Street", WSt7_6 = "Tug Street", WSt7_7 = "Tug Street", WSt8_4 = "Hull Street", WSt8_5 = "Hull Street", WSt8_6 = "Hull Street", WSt8_7 = "Hull Street", WLinkW8 = "Hull Street", WLinkE8 = "Hull Street", WSt9_5 = "Cutter Street", WSt9_6 = "Cutter Street", WSt9_7 = "Cutter Street", WSt10_5 = "Buoy Street", WSt10_6 = "Buoy Street", WSt10_7 = "Buoy Street", WSt11_1 = "Gull Street", WSt11_2 = "Gull Street", WSt11_3 = "Gull Street", WSt11_4 = "Gull Street", WSt11_5 = "Gull Street", WSt11_6 = "Gull Street", WSt11_7 = "Gull Street", WDock1 = "Dock Road", WDock2 = "Dock Road", WDock3 = "Dock Road", } end, -- MAP NAMES 2026-11-24 MX WEST
	function() return { EWAv1 = "Moraine Avenue", EWAv2 = "Glacier Avenue", EWLinkN = "Glacier Avenue", EWSt1_1 = "Granite Street", EWSt1_2 = "Granite Street", EESt1_1 = "Granite Street", EESt1_2 = "Granite Street", EWSt2_1 = "Flint Street", EWSt2_2 = "Flint Street", EESt2_1 = "Flint Street", EESt2_2 = "Flint Street", EWSt3_1 = "Slate Street", EWLink3 = "Slate Street", EESt3_1 = "Slate Street", EESt3_2 = "Slate Street", EELink3 = "Slate Street", EWSt4_1 = "Quartz Street", EESt4_1 = "Quartz Street", EESt4_2 = "Quartz Street", EWSt5_1 = "Marble Street", EWSt5_2 = "Marble Street", EWLink5 = "Marble Street", EESt5_1 = "Marble Street", EESt5_2 = "Marble Street", EELink5 = "Marble Street", EWSt6_1 = "Basalt Street", EESt6_1 = "Basalt Street", EESt6_2 = "Basalt Street", EWSt7_1 = "Shale Street", EWLink7 = "Shale Street", EESt7_1 = "Shale Street", EESt7_2 = "Shale Street", EELink7 = "Shale Street", EWSt8_1 = "Garnet Street", EWSt8_2 = "Garnet Street", EESt8_1 = "Garnet Street", EESt8_2 = "Garnet Street", EWSt9_1 = "Cobalt Street", EWSt9_2 = "Cobalt Street", EESt9_1 = "Cobalt Street", EESt9_2 = "Cobalt Street", EEAv1 = "Cirque Avenue", EEAv2 = "Alpine Avenue", EELinkN = "Alpine Avenue", EEAv3 = "Tundra Avenue", ECrestN = "Crest Road", ECrestS = "Crest Road", ESwitchback = "The Switchback", } end, -- MAP NAMES 2026-11-24 MX EAST
	function() return { SKAv1_N = "Cirrus Avenue", SKAv1_S = "Cirrus Avenue", SKAv2_N = "Stratus Avenue", SKAv2_S = "Stratus Avenue", SKAv3_N = "Nimbus Avenue", SKAv3_S = "Nimbus Avenue", SKSt1_W = "Zephyr Street", SKSt1_E = "Zephyr Street", SKSt1_1 = "Zephyr Street", SKSt1_2 = "Zephyr Street", SKSt2_W = "Breeze Street", SKSt2_E = "Breeze Street", SKSt2_1 = "Breeze Street", SKSt2_2 = "Breeze Street", SkyIsletSpur = "Islet Spur", SkyRing = "Cloud Ring", } end, -- MAP NAMES 2026-11-24 MX SKY
	function() return { MoorRoad = "Moor Road", HeathRoad = "Heath Road", MidRoad = "Mid Road", QuarryLoop = "Quarry Loop", SaltLoop = "Salt Loop", CoveDrive = "Cove Drive", OrchardRoad = "Orchard Road", MillRoad = "Mill Road", NorthCoastRoad = "North Coast Road", NorthPierLane = "North Pier Lane", UplandRoad = "Upland Road", CapeRoad = "Cape Road", LighthouseRoad = "Lighthouse Road", BrookLoop = "Brook Loop", HarbourLoop = "Harbour Loop", WestLink = "West Link", NetLane = "Net Lane", NorthCoveLane = "North Cove Lane", WestCoveLane = "West Cove Lane", SouthCoveLane = "South Cove Lane", SaltPanLane = "Salt Pan Lane", PassRoad = "Pass Road", EastLink = "East Link", FirLane = "Fir Lane", PalmLoop = "Palm Loop", ReefLoop = "Reef Loop", ReefPierLane = "Reef Pier Lane", } end, -- MAP NAMES 2026-11-24 MX RURAL
	function() return { Bayline = "Bayline", Spoke0 = "Vega Way", Spoke1 = "Rigel Way", Spoke2 = "Altair Way", Spoke3 = "Deneb Way", Spoke4 = "Lyra Way", Spoke5 = "Orion Way", SpireRing0 = "Spire Ring", SpireRing1 = "Spire Ring", SpireRing2 = "Spire Ring", SpireRing3 = "Spire Ring", SpireRing4 = "Spire Ring", SpireRing5 = "Spire Ring", Orbit0 = "The Orbit", Orbit1 = "The Orbit", Orbit2 = "The Orbit", Orbit3 = "The Orbit", Orbit4 = "The Orbit", Orbit5 = "The Orbit", ShoreDrive0 = "Shore Drive", ShoreDrive1 = "Shore Drive", ShoreDrive2 = "Shore Drive", ShoreDrive3 = "Shore Drive", ShoreDrive4 = "Shore Drive", ShoreDrive5 = "Shore Drive", Halo0 = "The Halo", Halo1 = "The Halo", Halo2 = "The Halo", Halo3 = "The Halo", Halo4 = "The Halo", Halo5 = "The Halo", Skyway0 = "Halo Skyway", Skyway2 = "Halo Skyway", Skyway4 = "Halo Skyway", SummitRoad = "Summit Road", Midway = "Midway", BeltN = "Halo Beltway", BeltS = "Halo Beltway", AeroWest = "Aero West", OuterN = "Outer Avenue", OuterS = "Outer Avenue", Av8000N = "Lumen Avenue", Av8000S = "Lumen Avenue", St0W = "Arc Street", St1152W = "Beam Street", Radial1 = "Comet Boulevard", Link1 = "Halo Link", Radial2 = "Meteor Boulevard", Link2 = "Halo Link", Link4 = "Halo Link", Link5 = "Halo Link", Radial4 = "Quasar Boulevard", Radial5 = "Pulsar Boulevard", HelixCyanN = "Cyan Way", HelixCyanS = "Cyan Way", HelixMagentaN = "Magenta Way", HelixMagentaS = "Magenta Way", HelixAeroW = "Aero East", HelixAeroC1 = "Aero East", HelixAeroC2 = "Aero East", HelixAeroE = "Aero East", HelixRungNa = "North Rung", HelixRungNb = "North Rung", HelixRungSa = "South Rung", HelixRungSb = "South Rung", HelixLaneLaba = "Lab Lane", HelixLaneLabb = "Lab Lane", HelixLaneCapea = "Cape Lane", HelixLaneCapeb = "Cape Lane", HelixLaneDocka = "Dock Lane", HelixLaneDockb = "Dock Lane", HelixLaneGardena = "Garden Lane", HelixLaneGardenb = "Garden Lane", } end, -- MAP NAMES 2026-11-24 CITY2
} do
	for k, v in part() do
		NEW_NAMES[k] = v
	end
end
-- MAP NAMES 2026-11-24 END
-- (MAP NAMES 2026-11-24) the new names join NAMES (a chain NAMES names already keeps that name). A name that any of
-- today's rows gives is TODAY'S; a name only NEW_NAMES gives is NEW: placed after every today's name, and only where
-- the map window still has room (M4.caps; place() below).
local NEW_KEY: { [string]: boolean } = {}
for k, v in NEW_NAMES do
	if NAMES[k] == nil then
		NAMES[k] = v
		NEW_KEY[k] = true
	end
end
MapRoadNames.NEW_NAMES = NEW_NAMES
MapRoadNames.CAPS = M4.caps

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

-- MAP NAMES 2026-11-24: the name as the map writes it: the long street words cut the way the main city's names are
-- ("Avenue" -> "Ave", "Street" -> "St", "Road" -> "Rd", "Drive" -> "Dr", "Boulevard" -> "Blvd"), whole words only
local SHORT = M4.short -- (map_names.lua)
local shortCache: { [string]: string } = {}
function MapRoadNames.short(name: string): string
	local s = shortCache[name]
	if not s then
		s = (string.gsub(name, "%a+", function(w: string): string?
			return SHORT[w]
		end))
		shortCache[name] = s
	end
	return s :: string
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
	new: boolean?, -- (MAP NAMES 2026-11-24)
	class: number?,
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

-- (MAP NAMES 2026-11-24) a new name's class: 0 a highway, 2 a lane / court / row ... (M4.lastClass), 1 the rest
local LAST: { [string]: boolean } = {}
for _, w in M4.lastClass do
	LAST[w] = true
end
local function classOf(name: string, kind: string): number
	if kind == "highway" then
		return 0
	end
	return if LAST[string.match(name, "(%a+)$") or ""] then 2 else 1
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
			-- (MAP NAMES 2026-11-24: a new chain's edges make their own lines even where today's name is the same, so
			-- today's lines are exactly today's)
			local key = if NEW_KEY[e.road] then name .. "|new" else name
			local g = graphs[key]
			if not g then
				g = { adj = {}, kind = e.kind or "road", name = name, today = not NEW_KEY[e.road] }
				graphs[key] = g
				table.insert(order, key)
			end
			g.adj[a] = g.adj[a] or {}
			g.adj[b] = g.adj[b] or {}
			table.insert(g.adj[a], { to = b, id = i })
			table.insert(g.adj[b], { to = a, id = i })
		end
	end
	local out: { Road } = {}
	for _, key in order do
		local g = graphs[key]
		local name = g.name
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
				table.insert(out, { name = name, kind = g.kind, elevated = elevated, xs = xs, zs = zs, cum = cum, len = cum[#cum], new = not g.today,
					class = classOf(name, g.kind) })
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
	-- highways first, then the longest (MAP NAMES 2026-11-24: today's names all before the new ones, among themselves as
	-- before; the new ones: highways, then streets, then lanes and courts (M4.lastClass), each the longest first)
	table.sort(out, function(a, b)
		if a.new ~= b.new then
			return b.new
		end
		if a.new and a.class ~= b.class then
			return a.class < b.class
		end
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
export type Label = { text: string, x: number, z: number, rot: number, w: number, h: number, size: number, kind: string, new: boolean? }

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

-- opts: { phone, mini (the minimap's smaller text), obstacles = { { x0, z0, x1, z1 } } (world studs), maxLabels,
--   view = { w, h } (MAP NAMES 2026-11-24: the map window in HUD units: the new names' cap is per window of that size) }

-- (MAP NAMES 2026-11-24) the most street labels one window may hold at zoom k on a device: M4.caps[device].steps =
-- { { k, n } } measured for the window M4.caps[device].window (Downtown's busiest window today); between two steps the
-- smaller n; a window of another size scales n by its area. nil = no cap (no view given, or no steps).
function MapRoadNames.capAt(k: number, phone: boolean, w: number, h: number): number?
	local c = M4.caps[if phone then "phone" else "pc"]
	local steps = c and c.steps
	if not steps or #steps == 0 then
		return nil
	end
	local n
	if k <= steps[1][1] then
		n = steps[1][2]
	elseif k >= steps[#steps][1] then
		n = steps[#steps][2]
	else
		for i = 1, #steps - 1 do
			if math.abs(k - steps[i + 1][1]) < 5e-5 then
				n = steps[i + 1][2] -- (a measured zoom itself: its own number)
				break
			elseif k >= steps[i][1] and k < steps[i + 1][1] then
				n = math.min(steps[i][2], steps[i + 1][2])
				break
			end
		end
	end
	local win = c.window
	if win and win[1] > 0 and win[2] > 0 then
		n = n * (w * h) / (win[1] * win[2])
	end
	return math.floor(n)
end
function MapRoadNames.place(k: number, opts: any?): { Label }
	local o = opts or {}
	local roads = MapRoadNames.roads()
	local out: { Label } = {}
	if not roads or k <= 0 then
		return out
	end
	-- (MAP NAMES 2026-11-24: the placed boxes in buckets of CELL units, so a candidate is tested only against the boxes
	-- near it: the same answer as testing all of them, at the new land's count of labels (up to ~1,000 at the nearest zoom))
	local CELL = 160
	local cells: { [number]: { any } } = {}
	local function span(b: any): (number, number, number, number)
		local r = math.sqrt(b.hw * b.hw + b.hh * b.hh)
		return math.floor((b.cx - r) / CELL), math.floor((b.cx + r) / CELL), math.floor((b.cz - r) / CELL), math.floor((b.cz + r) / CELL)
	end
	local function add(b: any)
		local x0, x1, z0, z1 = span(b)
		for ix = x0, x1 do
			for iz = z0, z1 do
				local key = ix * 65536 + iz
				local list = cells[key]
				if not list then
					list = {}
					cells[key] = list
				end
				table.insert(list, b)
			end
		end
	end
	local function hits(b: any): boolean
		local x0, x1, z0, z1 = span(b)
		for ix = x0, x1 do
			for iz = z0, z1 do
				for _, p in cells[ix * 65536 + iz] or {} do
					if overlap(b, p) then
						return true
					end
				end
			end
		end
		return false
	end
	for _, ob in (o.obstacles or {}) :: { any } do
		add({ cx = (ob[1] + ob[3]) / 2 * k, cz = (ob[2] + ob[4]) / 2 * k, hw = math.abs(ob[3] - ob[1]) / 2 * k, hh = math.abs(ob[4] - ob[2]) / 2 * k, a = 0 })
	end
	local maxLabels = o.maxLabels or 400
	-- (MAP NAMES 2026-11-24) the cap: windows the view's size and 1.25 x it, their middles on a grid of a quarter view;
	-- every window that holds a point is counted; a NEW name is placed only while every such window round it holds
	-- fewer than the cap (a real view lies inside one of them, so it never holds more). Today's names are never held back.
	local cap: number? = nil
	local sx, sz, ex, ez = 0, 0, 0, 0
	local counts: { [number]: number } = {}
	if o.view and not o.mini then
		cap = MapRoadNames.capAt(k, o.phone == true, o.view[1], o.view[2])
		sx, sz = o.view[1] / 4, o.view[2] / 4
		ex, ez = o.view[1] * 0.625, o.view[2] * 0.625
	end
	local function windows(px: number, pz: number, fn: (number) -> boolean?): boolean
		for i = math.ceil((px - ex) / sx), math.floor((px + ex) / sx) do
			for j = math.ceil((pz - ez) / sz), math.floor((pz + ez) / sz) do
				if fn(i * 65536 + j) then
					return true
				end
			end
		end
		return false
	end
	local sizeOf = if o.mini then MINI else SIZE
	local kf = if o.phone and not o.mini then PHONE_K else 1
	for _, r in roads do
		if k < (MIN_K[r.kind] or 0) and not o.mini then
			continue
		end
		local size = math.floor((sizeOf[r.kind] or sizeOf.road) * kf * 2 + 0.5) / 2
		local text = MapRoadNames.short(r.name) -- (MAP NAMES 2026-11-24)
		local box = textBox(text, size)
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
			if hits(cand) then
				return false
			end
			if cap and r.new and windows(cx * k, cz * k, function(key: number): boolean?
				return (counts[key] or 0) >= (cap :: number)
			end) then
				return false
			end
			add(cand)
			if cap then
				windows(cx * k, cz * k, function(key: number): boolean?
					counts[key] = (counts[key] or 0) + 1
					return nil
				end)
			end
			table.insert(out, { text = text, x = cx, z = cz, rot = math.deg(ang), w = w, h = h, size = size, kind = r.kind, new = r.new })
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
	local labels = MapRoadNames.place(k, { phone = self.look.phone, mini = self.look.mini, obstacles = obstacles, maxLabels = self.look.maxLabels, view = self.look.view })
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
