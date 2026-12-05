### east 72_district_E.lua dry
DRY RUN (Highstep, contract Z4b): nothing written
road folders to move: 8 (2221 instances) of the 8 (the 5 chains that go: EWAv3 EWSt3_2 EWSt4_2 EWSt6_2 EWSt7_2; the 3 streets over the ridge laid again whole: EOver1 EOver2 EOver3)
fill buildings inside the outline: 76; kerb pines: 46 (and 32 on the seam's kept strips stay); roadside trees: 11; sidewalk pieces: 20 (and 16 on the kept strips stay)
other things standing inside (never moved: look at each): 0
to lay: 26 chains (Map.Roads.MXEast), 101 terrace walls + 115 piers, 605 sidewalk pieces, 15 pavings, 48 bays, 384 buildings (35 catalogue; models missing: none), 311 trees (Pine1 true, Pine2 true), 166 props
new chains laid already: 0 of 23; AI traffic: ZE.Traffic true, ZE.Streets 3
### east 72_district_E.lua clear
moved to ServerStorage.MXRemoved.DistrictE: 8 road folders, 76 fill buildings, 46 kerb pines, 11 roadside trees, 20 sidewalk pieces: 161 in all (kept where they stand: 32 pines and 16 sidewalk pieces on the seam's strips)
### east 72_district_E.lua terrain
the ground written: 330000 columns in 98 tiles of 256 (inside the outline only; outside each tile's columns written back as they were); tiles kept before writing: 98 now, 0 by an earlier run (MXRemoved.DistrictE.Ground)
### east 72_district_E.lua roads
laid: 26 chains (40_roads.lua "apply" each: the 23 new and the 3 streets over the ridge); failed: none
### east 60_world.lua net
RoadNetwork (net): 411214 -> 449824 bytes, 1127 new nodes, 78 chains, WorldBounds max x 24212
### east 60_world.lua slip
RoadNetwork.SlipRoads: 9 sides
### rural 60_world.lua net
RoadNetwork (net): 449824 -> 449825 bytes, 1797 new nodes, 27 chains, WorldBounds max x 24212
read back RoadNetwork: 449825 chars, saved 449825, compiles true RoadNetwork.WorldBounds = { min = V(-19212, -60, -10312), max = V(24212, 960, 10712) } -- MX RURAL: max was x 24212, z 1
### east 45_signals.lua apply
grid EW: lights: 12 poles at 3 junctions (72 parts, 30 SurfaceGuis); stop signs: 5 (10 parts, 10 SurfaceGuis)
grid EE: lights: 12 poles at 3 junctions (72 parts, 30 SurfaceGuis); stop signs: 8 (16 parts, 16 SurfaceGuis)
grid ER: lights: 4 poles at 1 junctions (24 parts, 10 SurfaceGuis); stop signs: 3 (6 parts, 6 SurfaceGuis)
grid ET: lights: 0 poles at 0 junctions (0 parts, 0 SurfaceGuis); stop signs: 12 (24 parts, 24 SurfaceGuis)
### east 72_district_E.lua apply
Highstep: terrace walls and piers 216 parts; sidewalks 1594 parts (1 pieces made thicker to reach the ground); pavings 44 parts, 48 bays painted; buildings 384 stood (349 of parts, 35 catalogue; 0 lights taken out); 311 pines; 392 fence panels, 60 props (4 lamps)
Map.MXBuildings.DistrictE: 4802 parts, 0 lights; Map.MXLand.DistrictE: 3006 parts, 4 lights
next: add { "MXBuildings", "DistrictE" } to 80_ridewalls.lua's MORE list and run it; then build/map/breakables.lua; then this builder's "check"
### east 75_map.lua apply
MX East adds: water 351 (303 in bands: 149 bands with land, 5 runs without; 48 round the shore), sand 48 (0 of the desert), urban 0, buildings 0, SummitCity (17300, 200); bounds x -19212 .. 24212, z -10312 .. 10712
UI.MapData: 76582 -> 76582 bytes; water 1120, sand 318, urban 155, buildings 807, shore points 26, bounds { -19212, -10312, 24212, 10712 } (the mainland's note on the line)
MT2Assets.MapOriginals.MapData: 75848 -> 75848 bytes; water 1120, sand 318, urban 148, buildings 807, shore points 26, bounds { -19212, -10312, 24212, 10712 } (the mainland's note on the line)
UI.MinimapPOI: 26015 -> 26015 bytes; this builder's row 1
MT2Assets.MapOriginals.MinimapPOI: 25461 -> 25461 bytes; this builder's row 1
UI.MapRoadNames: 20070 -> 20910 bytes; this builder's row 1
MT2Assets.MapOriginals.MapRoadNames: 19980 -> 20820 bytes; this builder's row 1
read back MapData: 76582 chars, saved 76582, compiles true bounds = { -19212, -10312, 24212, 10712 }
read back MinimapPOI: 26015 chars, saved 26015, compiles true 
read back MapRoadNames: 20910 chars, saved 20910, compiles true 
### east 80_ridewalls.lua apply
ridewalls: 2504 buildings tagged (3 untagged), decoration off 75, 9517 sides with faces, 9685 faces, 487 sides without (no hits 180, short 217, holes 2, hidden 24, ceiling 64), 3280906 rays
RideWall tags 2304 -> 2822; City 2 buildings tagged 174, with 714 faces in all, 0 with none; Summit Tunnel walls tagged 2; Map.MXBuildings.CityC tagged 0, with 0 faces in all, 0 with none; Map.MXBuildings.Sample tagged 0, with 0 faces in all, 0 with none; Map.MXBuildings.FillJ tagged 90, with 373 faces in all, 0 with none; Map.MXBuildings.FillC tagged 481, with 1924 faces in all, 0 with none; Map.MXBuildings.FillTW tagged 96, with 394 faces in all, 0 with none; Map.MXBuildings.FillTE tagged 96, with 394 faces in all, 0 with none; Map.MXBuildings.FillTN tagged 89, with 368 faces in all, 0 with none; Map.MXBuildings.FillNH tagged 237, with 948 faces in all, 0 with none; Map.MXBuildings.FillEW tagged 74, with 297 faces in all, 0 with none; Map.MXBuildings.FillEE tagged 156, with 627 faces in all, 0 with none; Map.MXBuildings.FillSK tagged 46, with 184 faces in all, 0 with none; Map.MXBuildings.Rural tagged 168, with 519 faces in all, 21 with none; Map.MXBuildings.StructNH tagged 53, with 208 faces in all, 1 with none; Map.MXBuildings.StructJ tagged 0, with 0 faces in all, 0 with none; Map.MXBuildings.DistrictNH tagged 160, with 610 faces in all, 0 with none; Map.MXBuildings.DistrictE tagged 385, with 1444 faces in all, 1 with none; Map.MXBuildings.DistrictJ tagged 0, with 0 faces in all, 0 with none; Map.MXBuildings.DistrictC tagged 0, with 0 faces in all, 0 with none
### breakables
Breakable: 15781 units (Bench 61, Cone 127, Crate 649, Fence 1761, Lamp 3087, Pole 68, Tree 9936, Umbrella 92); cleared 12770 old model tags
### east 72_district_E.lua check
chains laid: 26 of 26 (12572 instances)
EOver1 east of the crest: 65 parts as built, 65 now, 65 the same to 0.01
EOver2 east of the crest: 65 parts as built, 65 now, 65 the same to 0.01
EOver3 east of the crest: 65 parts as built, 65 now, 65 the same to 0.01
pieces of this builder on a deck: 0 of 7808
terrain over a deck: 0 of 1744 samples
the terrace walls: the ground off their faces between foot and top at 606 of 606 rays
props and trees: 772 units; parts not crashable: 0; over the ground by more than 0.3: 0 (the most 0.00); into it by more than 0.6 (pines' trunks stand 0.5 in): 0
BRAM (15784, 400): the nearest piece of this builder about 22.6 away; under him: Workspace.Map.MXLand.SidewalksEW.Sidewalk at 0.80
buildings standing: 385 (of 384 + the bell tower; lights in them: 0)
the scale rule: 35 catalogue buildings, under their scale 0; 350 part-built (and the bell tower), doors under 6.2: 0
the most within 1,024: 8503 parts at (16200, 400), 118 lights at (16200, 400) (the budget: 12,500 and 165)
RESULT: 0 things to look at
### east 67_quests_cities.lua check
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
### G1: finished true error nil; cars 2487 tours 80 dropped 2 forcedTurns 0 cpu 36.6 attempt 8 emptyTours 3
DROP tour 75: len 7346 express false blockers 44: turn at MXE_T_O2_16 x37; turn at MXE_T_O2_37 x8; turn at MXE_R_16230_200 x3 
DROP tour 13: len 7240 express false blockers 21: turn at C2S3_600 x48