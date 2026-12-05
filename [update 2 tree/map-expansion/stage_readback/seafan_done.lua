### south 72_district_C.lua dry
DRY RUN (Sea Fan, contract Z3b): nothing written
road folders to move: 18 (709 instances; 18 of the 18 chains that go found)
fill buildings inside the district: 144; kerb palms and roadside trees: 208; sidewalk pieces: 56
other things standing inside (never moved: look at each): 0
to lay: 25 chains (Map.Roads.MXSouth, at their heights), 896 sidewalk pieces, 7 paved grounds (terrain), 109 bays, 11 pool decks, 84 buildings (0 catalogue models missing), 574 palms + 246 kerb palms (Palm found), 86 props, the cutting's 47 wall pieces and 4 lamps, 6 run-out bars
new chains laid already: 0 of 25
### south 72_district_C.lua clear
moved to ServerStorage.MXRemoved.DistrictC: 18 road folders, 144 fill buildings, 208 palms and trees, 56 sidewalk pieces: 426 in all
### south 72_district_C.lua terrain
the ground before kept: MXRemoved.DistrictC.Ground (x 4752 .. 6488, z 4852 .. 7248, y -16 .. 40)
ground written: 246711 columns in 69 tiles (inside the district, where it changes; outside each tile's columns written back as they were); 19624 water voxels (the lagoon); 632 columns by a slip lane left alone
### south 72_district_C.lua roads
laid: 25 chains (40_roads.lua "apply" each); failed: none
### south 60_world.lua net
RoadNetwork (net): 473901 -> 502250 bytes, 654 new nodes, 91 chains, WorldBounds max x 15412
### south 60_world.lua slip
RoadNetwork.SlipRoads: 18 sides
### rural 60_world.lua net
RoadNetwork (net): 502250 -> 502253 bytes, 1797 new nodes, 27 chains, WorldBounds max x 24212
read back RoadNetwork: 502253 chars, saved 502253, compiles true RoadNetwork.WorldBounds = { min = V(-19212, -60, -10312), max = V(24212, 960, 10712) } -- MX RURAL: max was x 24212, z 1
### south 45_signals.lua apply
grid C: lights: 74 poles at 19 junctions (450 parts, 188 SurfaceGuis); stop signs: 24 (48 parts, 48 SurfaceGuis)
### south 72_district_C.lua apply
Sea Fan: sidewalks 1880 parts (47 pieces thicker than 2: their own retaining walls; 62 parapets), the cutting's walls 47 and its lamps 4, the jump's bars 6 of 6, bays painted 109 of 109, 11 pool decks, 18 piers, the square 50 parts, buildings 84 stood (68 on a foundation; 0 lights taken out)
palms 574, kerb palms 246 (dropped as reaching over a street's lanes: 0), lamps 30, benches 40, umbrellas 16
next: add { "MXBuildings", "DistrictC" } to 80_ridewalls.lua's MORE list, run it; then build/map/breakables.lua (palms, lamps, benches, umbrellas)
### south 75_map.lua apply
MX South adds: water 144 (97 in bands: 47 bands with land, 3 runs without; 47 round the shore), sand 47 (0 of the desert), urban 1, buildings 2106, CoralKey (7450, 6050); bounds x -2300 .. 15412, z -1550 .. 10712
UI.MapData: 76582 -> 125978 bytes; water 1120, sand 318, urban 155, buildings 2498, shore points 26, bounds { -19212, -10312, 24212, 10712 } (the mainland's note on the line)
MT2Assets.MapOriginals.MapData: 75848 -> 125244 bytes; water 1120, sand 318, urban 148, buildings 2498, shore points 26, bounds { -19212, -10312, 24212, 10712 } (the mainland's note on the line)
UI.MinimapPOI: 26015 -> 26015 bytes; this builder's row 1
MT2Assets.MapOriginals.MinimapPOI: 25461 -> 25461 bytes; this builder's row 1
UI.MapRoadNames: 22437 -> 23344 bytes; this builder's row 1
MT2Assets.MapOriginals.MapRoadNames: 22347 -> 23254 bytes; this builder's row 1
### east 75_map.lua apply
MX East adds: water 351 (303 in bands: 149 bands with land, 5 runs without; 48 round the shore), sand 48 (0 of the desert), urban 0, buildings 0, SummitCity (17300, 200); bounds x -19212 .. 24212, z -10312 .. 10712
UI.MapData: 125978 -> 125978 bytes; water 1120, sand 318, urban 155, buildings 2498, shore points 26, bounds { -19212, -10312, 24212, 10712 } (the mainland's note on the line)
MT2Assets.MapOriginals.MapData: 125244 -> 125244 bytes; water 1120, sand 318, urban 148, buildings 2498, shore points 26, bounds { -19212, -10312, 24212, 10712 } (the mainland's note on the line)
UI.MinimapPOI: 26015 -> 26015 bytes; this builder's row 1
MT2Assets.MapOriginals.MinimapPOI: 25461 -> 25461 bytes; this builder's row 1
UI.MapRoadNames: 23344 -> 23344 bytes; this builder's row 1
MT2Assets.MapOriginals.MapRoadNames: 23254 -> 23254 bytes; this builder's row 1
read back MapData: 125978 chars, saved 125978, compiles true bounds = { -19212, -10312, 24212, 10712 }
read back MinimapPOI: 26015 chars, saved 26015, compiles true 
read back MapRoadNames: 23344 chars, saved 23344, compiles true 
### south 80_ridewalls.lua apply
ridewalls: 2539 buildings tagged (3 untagged), decoration off 165, 9445 sides with faces, 9629 faces, 699 sides without (no hits 230, short 369, holes 2, hidden 30, ceiling 68), 3252984 rays
RideWall tags 3049 -> 3049; City 2 buildings tagged 174, with 714 faces in all, 0 with none; Summit Tunnel walls tagged 2; Map.MXBuildings.CityC tagged 0, with 0 faces in all, 0 with none; Map.MXBuildings.Sample tagged 0, with 0 faces in all, 0 with none; Map.MXBuildings.FillJ tagged 49, with 206 faces in all, 0 with none; Map.MXBuildings.FillC tagged 337, with 1348 faces in all, 0 with none; Map.MXBuildings.FillTW tagged 96, with 394 faces in all, 0 with none; Map.MXBuildings.FillTE tagged 96, with 394 faces in all, 0 with none; Map.MXBuildings.FillTN tagged 89, with 368 faces in all, 0 with none; Map.MXBuildings.FillNH tagged 237, with 948 faces in all, 0 with none; Map.MXBuildings.FillEW tagged 74, with 297 faces in all, 0 with none; Map.MXBuildings.FillEE tagged 156, with 627 faces in all, 0 with none; Map.MXBuildings.FillSK tagged 46, with 184 faces in all, 0 with none; Map.MXBuildings.Rural tagged 168, with 519 faces in all, 21 with none; Map.MXBuildings.StructNH tagged 53, with 208 faces in all, 1 with none; Map.MXBuildings.StructJ.Buildings tagged 23, with 87 faces in all, 0 with none; Map.MXBuildings.StructJ.Landmarks tagged 4, with 2 faces in all, 3 with none; Map.MXBuildings.StructJ.OldTown tagged 1, with 0 faces in all, 1 with none; Map.MXBuildings.StructJ.ResortRow tagged 0, with 0 faces in all, 0 with none; Map.MXBuildings.StructJ.DesertEdge tagged 3, with 20 faces in all, 1 with none; Map.MXBuildings.StructJ.SouthGate tagged 0, with 0 faces in all, 0 with none; Map.MXBuildings.DistrictNH tagged 160, with 610 faces in all, 0 with none; Map.MXBuildings.DistrictE tagged 385, with 1455 faces in all, 1 with none; Map.MXBuildings.DistrictJ tagged 105, with 250 faces in all, 37 with none; Map.MXBuildings.DistrictC tagged 84, with 317 faces in all, 0 with none
### breakables
Breakable: 16506 units (Bench 115, Cone 127, Crate 644, Fence 1755, Lamp 3110, Pole 68, Tree 10584, Umbrella 103); cleared 13020 old model tags
### south 72_district_C.lua check
new chains laid: 25 of 25 (1364 instances)
pieces of this builder on a new deck: 0
terrain over a new deck: 0 of 1089 samples (the ground nearest under a deck's top: 1.62)
the underpass: 18.60 clear at the least (18 at least), the cutting's walls 47 of 47 (0 not solid), its lamps 4 of 4 lit
the lagoon: 9812 columns hold water (6682 in its middle), 0 too high under a bridge, 0 within 4 of another deck
props: 906 units, 0 not crashable
LOOK: sunk: Workspace.Map.MXLand.DistrictC.Palms.Palm 0.98 into the ground at (5635, 6187)
LOOK: sunk: Workspace.Map.MXLand.DistrictC.Props.StreetLamp 0.64 into the ground at (6242, 5853)
LOOK: sunk: Workspace.Map.MXLand.DistrictC.Props.StreetLamp 0.76 into the ground at (6335, 6038)
on the ground: 906 props judged, 0 floating (over 0.3), 3 sunk (over 0.6), the most over 0.09, the most into 0.98; buildings: 0 floating, 0 sunk 3+
doors at their street's level: 0 off by 0.6+ (the most 0.03), 0 with no sidewalk found in front
buildings standing: 84 of 84 (lights in them: 0); Pack 74, Prefab 10, the least scale x0.620, under the proper scale: 0
the most within 1,024: 11198 parts at (6400, 6000), 128 lights at (6600, 6000) (the budget: 12,500 and 165)
RESULT: 3 things to look at
### south 66_quests_mx.lua check
CHECK (the modules as they stand)
363 checks, 0 failed; this builder's 5 quests pay $33000 in first clears, the two arcs $78000; a repeat round of the two arcs $19500
     jackpot: chiprun -> hotstreak -> neonmile -> longodds
     coral: riptide -> shoreleave -> islandhop -> beachballs -> overthetop -> coralloop
     FINN (Ferry Captain): on a sidewalk at (7474.0, 0.80, 5330.0), the road 6 studs ahead, talk reach from a car 36; the nearest other person 814 away (spot_coral_east)
     NEON MILE (rings, ACE): $5400, then $1350 once per 600 s; 4303 studs in straight lines, 85 s = 51 studs/s (42 % of a stock car's 120)
     longodds: its zone at (2749, 6.4, -5386) on Workspace.Map.MXLand.StuntBaysmain.pipe_04.Apron
     LONG ODDS (reach, DICE): $6600, then $1650 once per 600 s; 1733 studs in straight lines, 50 s = 35 studs/s (29 % of a stock car's 120)
     BEACH BALLS (tokens, KAI): $5400, then $1350 once per 600 s; 2274 studs in straight lines, 55 s = 41 studs/s (34 % of a stock car's 120)
     overthetop: its zone at (8337, 51.0, 3088) on Workspace.Map.Roads.MXSouth.HaloBridge.Deck
     OVER THE TOP (reach, FINN): $6600, then $1650 once per 600 s; 2402 studs in straight lines, 60 s = 40 studs/s (33 % of a stock car's 120)
     ISLAND RECORD (rings, REEF): $9000, then $2250 once per 600 s; 13554 studs in straight lines, 280 s = 48 studs/s (40 % of a stock car's 120)
Config outside the MX QUESTS 2 blocks: CHANGED since the last apply (61043:3303165705 -> 72858:2526405704): another session's edit, or a fault
Places outside the MX QUESTS 2 blocks: CHANGED since the last apply (45699:2723371706 -> 51996:2847505937): another session's edit, or a fault
Cast outside the MX QUESTS 2 blocks: CHANGED since the last apply (22650:4173546671 -> 25150:2100625574): another session's edit, or a fault
### south 67_quests_cities.lua check
CHECK (the modules as they stand)
651 checks, 0 failed; the new cities' 18 quests pay $138900 in first clears; a repeat round of them $34725; repeating all of them as often as Config.Repeat allows (once per 600 s each) = $208350 an hour at most
     jackpot: chiprun -> hotstreak -> neonmile -> longodds
     coral: riptide -> shoreleave -> islandhop -> beachballs -> overthetop -> coralloop
     neon: cargospill -> marketrun -> broadway -> lightsout
     summit: highpass -> switchback -> snowdrift -> longhaul
     NIKO (Crane Operator): on a sidewalk at (-11196.0, 0.80, -1060.0), the road 6 studs ahead, talk reach from a car 36; the nearest other person 2326 away (spot_neon_park)
     OPAL (Night Market Cook): on a sidewalk at (-13345.0, 0.80, -1950.0), the road 6 studs ahead, talk reach from a car 36; the nearest other person 2326 away (spot_neon_docks)
     BRAM (Ski Patrol): on a sidewalk at (15784.0, 0.80, 400.0), the road 6 studs ahead, talk reach from a car 36; the nearest other person 2759 away (spot_summit_east)
     ELKE (Hut Keeper): on a sidewalk at (18424.0, 0.80, -400.0), the road 6 studs ahead, talk reach from a car 36; the nearest other person 2759 away (spot_summit_west)
     CARGO SPILL (tokens, NIKO): $6000, then $1500 once per 600 s; 4688 studs in straight lines, 200 s = 23 studs/s (20 % of a stock car's 120)
     MARKET RUN (deliver, NIKO): $5400, then $1350 once per 600 s; 2326 studs in straight lines, 75 s = 31 studs/s (26 % of a stock car's 120)
     BROADWAY (rings, OPAL): $7500, then $1875 once per 600 s; 5885 studs in straight lines, 155 s = 38 studs/s (32 % of a stock car's 120)
     LIGHTS OUT (escape, OPAL): $9000, then $2250 once per 600 s; 150 s counted, the police from stage 2 to 4 a stage every 45 s (stage 4 by the end), 10 s of grace
     highpass: its zone at (17300, 97.4, -326) on Workspace.Map.Roads.MXEast.ECrestN.Deck
     HIGH PASS (reach, BRAM): $5400, then $1350 once per 600 s; 1681 studs in straight lines, 55 s = 31 studs/s (25 % of a stock car's 120)
     HAIRPINS (rings, ELKE): $6600, then $1650 once per 600 s; 1890 studs in straight lines, 70 s = 27 studs/s (22 % of a stock car's 120)
     SNOWDRIFT (tokens, ELKE): $6000, then $1500 once per 600 s; 3339 studs in straight lines, 100 s = 33 studs/s (28 % of a stock car's 120)
     LONG HAUL (deliver, BRAM): $15000, then $3750 once per 600 s; 27019 studs in a straight line, no clock
     arc neon: 4 quests of 4 kinds, $27900 of first clears
     arc summit: 4 quests of 4 kinds, $33000 of first clears
Config outside the MX QUESTS 3 blocks: identical to what stood at the last apply (68990:4163314191)
Places outside the MX QUESTS 3 blocks: identical to what stood at the last apply (50667:2136411253)
Cast outside the MX QUESTS 3 blocks: identical to what stood at the last apply (23867:2498927543)
### G1: finished true error nil; cars 2485 tours 77 dropped 1 forcedTurns 0 cpu 34.4 attempt 3 emptyTours 3
DROP tour 64: len 13972 express false blockers 37: turn at MXWT_J01 x32; turn at MXWT_C1_65 x16