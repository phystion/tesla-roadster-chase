### west 72_district_NH.lua clear
moved to ServerStorage.MXRemoved.DistrictNH: 31 road folders, 125 fill buildings, 142 palms and trees, 96 sidewalk pieces, 8 of Z1's: 402 in all
### west 72_district_NH.lua terrain
the ground before kept: MXRemoved.DistrictNH.Ground (x -14988 .. -12820, z -2400 .. -312, y -8 .. 8)
ground written: 208532 columns in 67 tiles (inside the seams only; outside each tile's columns written back as they were)
### west 72_district_NH.lua roads
laid: 48 chains (40_roads.lua "apply" each); failed: none
### west 60_world.lua net
RoadNetwork (net): 370656 -> 407348 bytes, 912 new nodes, 157 chains, WorldBounds max x 15412
### rural 60_world.lua net
RoadNetwork (net): 407348 -> 407349 bytes, 1797 new nodes, 27 chains, WorldBounds max x 24212
### west 60_world.lua slip
RoadNetwork.SlipRoads: 20 sides
read back RoadNetwork: 407349 chars, saved 407349, compiles true RoadNetwork.WorldBounds = { min = V(-19212, -60, -10312), max = V(24212, 960, 10712) } -- MX RURAL: max was x 24212, z 1
### west 45_signals.lua apply
grid NH: lights: 91 poles at 23 junctions (547 parts, 228 SurfaceGuis); stop signs: 34 (68 parts, 68 SurfaceGuis)
### west 72_district_NH.lua apply
Bowline: sidewalks 1559 parts, pavings 350 parts, 265 bays painted, buildings 160 stood (0 lights taken out), 142 trees
stop signs: lights: 0 poles at 0 junctions (0 parts, 0 SurfaceGuis); stop signs: 17 (34 parts, 34 SurfaceGuis)
next: add { "MXBuildings", "DistrictNH" } to 80_ridewalls.lua's MORE list, run it; then build/map/breakables.lua (the trees)
### west 80_ridewalls.lua apply
ridewalls: 2198 buildings tagged (3 untagged), decoration off 321, 8267 sides with faces, 8405 faces, 513 sides without (no hits 234, short 209, holes 2, hidden 13, ceiling 55), 3165229 rays
RideWall tags 2440 -> 2440; City 2 buildings tagged 174, with 714 faces in all, 0 with none; Summit Tunnel walls tagged 2; Map.MXBuildings.CityC tagged 0, with 0 faces in all, 0 with none; Map.MXBuildings.Sample tagged 0, with 0 faces in all, 0 with none; Map.MXBuildings.FillJ tagged 90, with 373 faces in all, 0 with none; Map.MXBuildings.FillC tagged 481, with 1924 faces in all, 0 with none; Map.MXBuildings.FillTW tagged 96, with 398 faces in all, 0 with none; Map.MXBuildings.FillTE tagged 96, with 398 faces in all, 0 with none; Map.MXBuildings.FillTN tagged 89, with 370 faces in all, 0 with none; Map.MXBuildings.FillNH tagged 237, with 948 faces in all, 0 with none; Map.MXBuildings.FillEW tagged 150, with 602 faces in all, 0 with none; Map.MXBuildings.FillEE tagged 156, with 627 faces in all, 0 with none; Map.MXBuildings.FillSK tagged 46, with 184 faces in all, 0 with none; Map.MXBuildings.Rural tagged 171, with 371 faces in all, 70 with none; Map.MXBuildings.StructNH tagged 53, with 208 faces in all, 1 with none; Map.MXBuildings.StructJ tagged 0, with 0 faces in all, 0 with none; Map.MXBuildings.DistrictNH tagged 160, with 607 faces in all, 0 with none
### breakables
Breakable: 15021 units (Bench 42, Cone 127, Crate 616, Fence 1342, Lamp 3032, Pole 67, Tree 9711, Umbrella 84); cleared 12700 old model tags
### west 75_map.lua apply
MX West adds: water 252 (204 in bands: 101 bands with land, 2 runs without; 48 round the shore), sand 48 (0 of the desert), urban 1, buildings 0, NeonHarbor (-13100, -1800); bounds x -19212 .. 15412, z -10312 .. 10712
UI.MapData: 76582 -> 76582 bytes; water 1120, sand 318, urban 155, buildings 807, shore points 26, bounds { -19212, -10312, 15412, 10712 } (the mainland's note on the line)
MT2Assets.MapOriginals.MapData: 75848 -> 75848 bytes; water 1120, sand 318, urban 148, buildings 807, shore points 26, bounds { -19212, -10312, 15412, 10712 } (the mainland's note on the line)
UI.MinimapPOI: 26015 -> 26015 bytes; this builder's row 1
MT2Assets.MapOriginals.MinimapPOI: 25461 -> 25461 bytes; this builder's row 1
UI.MapRoadNames: 18296 -> 20070 bytes; this builder's row 1
MT2Assets.MapOriginals.MapRoadNames: 18206 -> 19980 bytes; this builder's row 1
### east 75_map.lua apply
MX East adds: water 351 (303 in bands: 149 bands with land, 5 runs without; 48 round the shore), sand 48 (0 of the desert), urban 0, buildings 0, SummitCity (17300, 200); bounds x -19212 .. 24212, z -10312 .. 10712
UI.MapData: 76582 -> 76582 bytes; water 1120, sand 318, urban 155, buildings 807, shore points 26, bounds { -19212, -10312, 24212, 10712 } (the mainland's note on the line)
MT2Assets.MapOriginals.MapData: 75848 -> 75848 bytes; water 1120, sand 318, urban 148, buildings 807, shore points 26, bounds { -19212, -10312, 24212, 10712 } (the mainland's note on the line)
UI.MinimapPOI: 26015 -> 26015 bytes; this builder's row 1
MT2Assets.MapOriginals.MinimapPOI: 25461 -> 25461 bytes; this builder's row 1
UI.MapRoadNames: 20070 -> 20070 bytes; this builder's row 1
MT2Assets.MapOriginals.MapRoadNames: 19980 -> 19980 bytes; this builder's row 1
read back MapData: 76582 chars, saved 76582, compiles true bounds = { -19212, -10312, 24212, 10712 }
read back MinimapPOI: 26015 chars, saved 26015, compiles true 
read back MapRoadNames: 20070 chars, saved 20070, compiles true 
### west 72_district_NH.lua check
new chains laid: 45 of 45 (1797 instances)
pieces of this builder on a new deck: 0
terrain over a new deck: 0 of 1358 samples
gate over WDiagT1: its longest box deck 39.3 long at 0.0 from the layout's place
gate over WDiagT2: its longest box deck 38.7 long at 0.0 from the layout's place
gate over WDiagT3: its longest box deck 38.7 long at 0.0 from the layout's place
gate over WDiagT4: its longest box deck 39.3 long at 0.0 from the layout's place
gate over WDiagT5: its longest box deck 36.7 long at 0.0 from the layout's place
buildings standing: 160 of 160 (lights in them: 0)
the most within 1,024: 10331 parts at (-14200, -2200), 155 lights at (-14000, -2400) (the budget: 12,500 and 165)
RESULT: 0 things to look at
### west 67_quests_cities.lua check
CHECK (the modules as they stand)
650 checks, 4 failed; the new cities' 18 quests pay $138900 in first clears; a repeat round of them $34725; repeating all of them as often as Config.Repeat allows (once per 600 s each) = $208350 an hour at most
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
FAIL broadway: gate 2 faces 88 degrees off the deck under it
FAIL broadway: point 3 at (-14306, -839): no road under it
FAIL broadway: point 4 at (-14046, -982): no road under it
FAIL broadway: gate 5 faces 88 degrees off the deck under it
     BROADWAY (rings, OPAL): $7500, then $1875 once per 600 s; 6197 studs in straight lines, 165 s = 38 studs/s (31 % of a stock car's 120)
     LIGHTS OUT (escape, OPAL): $9000, then $2250 once per 600 s; 150 s counted, the police from stage 2 to 4 a stage every 45 s (stage 4 by the end), 10 s of grace
     highpass: its zone at (17300, 97.4, -326) on Workspace.Map.Roads.MXEast.ECrestN.Deck
     HIGH PASS (reach, BRAM): $5400, then $1350 once per 600 s; 1681 studs in straight lines, 55 s = 31 studs/s (25 % of a stock car's 120)
     HAIRPINS (rings, ELKE): $6600, then $1650 once per 600 s; 1890 studs in straight lines, 70 s = 27 studs/s (22 % of a stock car's 120)
     SNOWDRIFT (tokens, ELKE): $6000, then $1500 once per 600 s; 3339 studs in straight lines, 100 s = 33 studs/s (28 % of a stock car's 120)
     LONG HAUL (deliver, BRAM): $15000, then $3750 once per 600 s; 27019 studs in a straight line, no clock
     arc neon: 4 quests of 4 kinds, $27900 of first clears
     arc summit: 4 quests of 4 kinds, $33000 of first clears
Config outside the MX QUESTS 3 blocks: CHANGED since the last apply (66666:3470016515 -> 68990:4163314191): another session's edit, or a fault
Places outside the MX QUESTS 3 blocks: CHANGED since the last apply (50325:4234321813 -> 50667:2136411253): another session's edit, or a fault
Cast outside the MX QUESTS 3 blocks: CHANGED since the last apply (23200:535945167 -> 23867:2498927543): another session's edit, or a fault