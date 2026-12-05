### main 75_map.lua apply
MX Main adds: water 326 (254 in bands: 235 bands with land, 4 runs without; 72 round the shore), sand 133 (61 of the desert), urban 1, buildings 0, JackpotCity (500, -5800); bounds x -10712 .. 15412, z -10312 .. 10712
UI.MapData: 124919 -> 124919 bytes; water 1120, sand 318, urban 155, buildings 2419, shore points 26, bounds { -10712, -10312, 15412, 10712 } (the mainland's note on the line)
MT2Assets.MapOriginals.MapData: 124185 -> 124185 bytes; water 1120, sand 318, urban 148, buildings 2419, s
### east 75_map.lua apply
MX East adds: water 351 (303 in bands: 149 bands with land, 5 runs without; 48 round the shore), sand 48 (0 of the desert), urban 0, buildings 0, SummitCity (17300, 200); bounds x -19212 .. 24212, z -10312 .. 10712
UI.MapData: 124919 -> 124919 bytes; water 1120, sand 318, urban 155, buildings 2419, 
read back MapData: 124919 chars, compiles true
read back MinimapPOI: 26015 chars, compiles true
read back MapRoadNames: 25035 chars, compiles true
### ridewalls: err nil
ridewalls: 2457 buildings tagged (3 untagged), decoration off 0, 8819 sides with faces, 9213 faces, 997 sides without (no hits 272, short 560, holes 3, hidden 84, ceiling 78), 3347923 rays
RideWall tags 3838 -> 3838; City 2 buildings tagged 174, with 714 faces
### breakables
Breakable: 16899 units (Bench 171, Cone 203, Crate 735, Fence 1833, Lamp 3215, Pole 68, Tree 10571, Umbrella 103); cleared 14128 old model tags
### 73 check all
mouths: SlipNose standing: 0 (0 wanted)
mouths: car boxes along each road's last 60 studs onto the highway and along both slip lanes: 5611 boxes, 0 blocked at 0 sides
floors: 12518 points inside the corners: 0 lower than 0.3 under the deck (worst 0.00); 0 steps over 0.05 between neighbours 1.5 apart
ends: 2347 barrier pieces (with my trimmed copies), 4694 ends: 26 at slip joins (the slip builder's), 4576 held (110 of them by my own pieces), 55 no floor in front, 1 covered, 32 unclear side; STILL TO FIX: 0 gaps, 0 steps, 0 corner notches, 0 free ends (0 short pieces to turn), left: 0 too short, 4 with another barrier ending inside their last 16 studs
  left: Workspace.Map.Roads.SouthLink.SouthLink.Barrier@-1933.0,31.5,1286.0+: Workspace.Map.Roads.SouthLink.Joints.Barrier ends inside its last 16 studs (a flare would uncover that end)
  left: Workspace.Map.Roads.SouthLink.SouthLink.Barrier@-1933.0,31.5,1218.0+: Workspace.Map.Roads.SouthLink.Joints.Barrier ends inside its last 16 studs (a flare would uncover that end)
  left: Workspace.Map.Roads.RoadFixes.Ends.Barrier@2098.5,1.5,3281.0+: Workspace.Map.Roads.MXSky.SkyRoad.Barrier ends inside its last 16 studs (a flare would uncover that end)
  left: Workspace.Map.Roads.RoadFixes.Ends.Barrier@2098.5,1.5,3319.0+: Workspace.Map.Roads.MXSky.SkyRoad.Barrier ends inside its last 16 studs (a flare would uncover that end)
ends: my pieces in Map.Roads.RoadFixes.Ends: 8 gap, 6 taper, 42 corner fill wedges, 46 flare, 46 trimmed copies, 2 turned whole, 0 shifted; flares steeper than 1 in 8 against their line (or with no copy): 0; turned pieces steeper than 1 in 6: 0
pads: 110 RaceBoost plates in Map.MXLand: 0 without their chevrons, 6 of F2's rule not inside / 0.03 .. 0.1 over their deck, 0 off-centre (a highway: its slot; a road up to 36 wide: its middle), 1 with a corner off any deck; not judged: 2 loop entry pads (74's), 6 glide-row pads (62's own arrows)
  Workspace.Map.MXLand.Funmain.Boosts: 40
  Workspace.Map.MXLand.Stopsmain.stop_04: 1
  Workspace.Map.MXLand.StuntBaysmain.pipe_04: 1
  Workspace.Map.MXLand.RoadStuntsmain.glide_1: 3
  Workspace.Map.MXLand.StuntBaysmain.loop_02: 1
  Workspace.Map.MXLand.Activities.LABS_CANNON.Boosts: 3
  Workspace.Map.MXLand.Stopsmain.stop_05: 1
  Workspace.Map.MXLand.StuntBaysmain.tunnel_06: 1
  Workspace.Map.MXLand.Activities.LABS_MAGROLL.Boosts: 2
  Workspace.Map.MXLand.RoadStuntsmain.glide_2: 3
  Workspace.Map.MXLand.Stopsmain.stop_01: 1
  Workspace.Map.MXLand.StuntBaysmain.tunnel_
### main 79_tunnels.lua check
chains laid: 6 of 6 (226 parts)
the shell: 388 parts of 374; RideDoors true
LOOK: the shell has 388 parts, the specs 374
voxels read back: 6433 columns; ground in a cleared cell 0, water 0; the cell over a covered column not full 0
rays from inside the tubes and the hall: 392; meeting nothing 0, the ground 0, something not the shell's or a deck 0
LOOK: a car box on LoopSpiral at (1091, -30, -5736) meets the shell
LOOK: a car box on LoopSpiral at (1096, -29, -5740) meets the shell
LOOK: a car box on LoopSpiral at (1103, -29, -5745) meets the shell
LOOK: a car box on LoopSpiral at (1107, -28, -5749) meets the shell
LOOK: a car box on LoopSpiral at (1112, -27, -5755) meets the shell
car boxes along the lanes: 552, meeting the shell: 25
the decks' joints: the worst step over the grade between two rays 0.6 apart: 0.01 LoopSpiral's end at (1060, 0.00, -5720) (rule: 0.05; a tuck under a crossing deck is 0.05)
street lamps cut to Range 30: 2
RoadNetwork's TUNNELS block in: true
  within 1,024 of Starburst's densest (412, -5248): 11223 parts, 119 lights
  within 1,024 of THE VAULT (T1b): 9640 parts, 119 lights
  within 1,024 of THE SPIRAL (T1b): 6797 parts, 95 lights
  within 1,024 of (-400, -5720): 5806 parts, 72 lights
  within 1,024 of (-100, -5720): 7610 parts, 97 lights
  within 1,024 of (200, -5720): 9248 parts, 112 lights
  within 1,024 of (500, -5720): 9588 parts, 116 lights
  within 1,024 of (800, -5720): 8268 parts, 104 lights
  within 1,024 of (1100, -5720): 6691 parts, 89 lights
  within 1,024 of (1400, -5720): 4456 parts, 61 lights
the most within 1,024: 11223 parts at Starburst's densest (412, -5248), 119 lights at Starburst's densest (412, -5248) (Downtown's: 13,146 and 171)
RESULT: 6 things to look at
### 66_quests_mx.lua check
CHECK (the modules as they stand)
363 checks, 0 failed; this builder's 5 quests pay $33000 in first clears, the two arcs $78000; a repeat round of the two arcs $19500
     jackpot: chiprun -> hotstreak -> neonmile -> lon
### 67_quests_cities.lua check
CHECK (the modules as they stand)
651 checks, 0 failed; the new cities' 18 quests pay $138900 in first clears; a repeat round of them $34725; repeating all of them as often as Config.Repeat allows (once per 600 s each) =
### G1: finished true error nil; cars 2510 tours 79 dropped 0 forcedTurns 0 cpu 4.120649999880698 attempt 1
### Workspace parts 271282 lights 3642