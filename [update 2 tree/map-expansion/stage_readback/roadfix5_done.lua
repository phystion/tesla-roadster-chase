### south 60_world.lua net
RoadNetwork (net): 502202 -> 502199 bytes, 654 new nodes, 91 chains, WorldBounds max x 15412
### rural 60_world.lua net
RoadNetwork (net): 502199 -> 502202 bytes, 1797 new nodes, 27 chains, WorldBounds max x 24212
read back RoadNetwork: 502202 chars, compiles true RoadNetwork.WorldBounds = { min = V(-19212, -60, -10312), max = V(24212, 960, 10712) } -- MX RURAL: max was x 24212, z 1
### poles: 367 same, 0 set, 0 with no listed junction within 60
### G1: finished true error nil; cars 2522 tours 80 dropped 0 forcedTurns 0 cpu 16.01622200003476 attempt 5 emptyTours 3
read back MapData: 125978 chars from StarterPlayer.StarterPlayerScripts.UI.MapData
read back MinimapPOI: 26015 chars from StarterPlayer.StarterPlayerScripts.UI.MinimapPOI
read back MapRoadNames: 23344 chars from StarterPlayer.StarterPlayerScripts.UI.MapRoadNames
### 73 apply floors: finished true err nil
floors: 156 corners (526 triangles = 1052 wedges), 0 mouth strips; 2 notes
  C133|MXSKY_001 exit: the slip lane in the place is not where the road data puts it (1 of 1 edge segments): left; run "mouths" (the slip builder) first
  C133|MXSKY_001 merge: the slip lane in the place is not where the road data puts it (1 of 1 edge segments): left; run "mouths" (the slip builder) first
floors: 1050 parts laid in Map.Roads.RoadFixes.Floors; terrain at or over the paving's top at 0 probe points
### 73 apply ends: finished true err nil
ends undo: 150 laid pieces deleted, 48 things put back, 0 kept (their place stands again: a builder laid it anew), 0 kept (where they stood is gone)
ends: 2349 barrier pieces judged (0 of the old map left out: newOnly; 668 of other road folders only holding ends: allRoads judges them; 351 slip-builder lengths holding ends), 4698 ends: 26 at slip joins (the slip builder's), 4497 held (joints), 55 with no floor in front, 1 covered (no ray along the line meets the end face), 32 traffic side unclear
ends: to change: 8 gaps closed (6 of them across a corner, two ends at once), 6 steps tapered, 21 corner notches filled (two lines ending in each other), 46 ends flared, 2 short pieces turned whole, 0 short pieces shifted out; left: 0 too short, 4 with another barrier ending inside their last 16 studs (listed)
  gap Workspace.Map.Roads.City2.Halo0.Barrier@10555.3,41.5,-4744.7- at (10557, 42, -4752) gap 4.5
  gap Workspace.Map.Roads.City2.Halo1.Barrier@10577.8,41.5,-4783.7+ at (10573, 42, -4779) gap 4.5
  gap Workspace.Map.Roads.City2.Halo2.Barrier@11318.2,41.5,-4783.7- at (11323, 42, -4779) gap 4.5
  gap Workspace.Map.Roads.City2.Halo3.Barrier@11340.7,41.5,-4744.7+ at (11339, 42, -4752) gap 4.5
  gap Workspace.Map.Roads.City2.Halo4.Barrier@10970.5,41.5,-4103.5- at (10963, 42, -4102) gap 4.5
  gap Workspace.Map.Roads.City2.Halo5.Barrier@10925.5,41.5,-4103.5+ at (10933, 42, -4102) gap 4.5
  step Workspace.Map.Roads.City2.Halo0.Barrier@10561.1,41.5,-4327.5+ at (10565, 42, -4319) face out 0.40
  step Workspace.Map.Roads.City2.Halo1.Barrier@10942.0,41.5,-4987.3- at (10951, 42, -4988) face out 0.40
  step Workspace.Map.Roads.City2.Halo2.Barrier@10954.0,41.5,-4987.3+ at (10945, 42, -4988) face out 0.40
  step Workspace.Map.Roads.City2.Halo3.Barrier@11334.9,41.5,-4327.5- at (11331, 42, -4319) face out 0.40
  step Workspace.Map.Roads.City2.Halo4.Barrier@11328.9,41.5,-4317.2+ at (11334, 42, -4325) face out 0.40
  step Workspace.Map.Roads.City2.Halo5.Barrier@10567.1,41.5,-4317.2- at (10562, 42, -4325) face out 0.40
  gap Workspace.Map.Roads.City2.BeltN.Barrier@8964.0,1.5,-4632.4+ at (8964, 2, -4581) gap 1.8
  gap Workspace.Map.Roads.City2.BeltS.Barrier@8964.0,1.5,-4455.9- at (8964, 2, -4507) gap 1.8
  fill Workspace.Map.Roads.MXMain.Eastway.Barrier@7636.9,1.5,542.0- at (7641, 2, 542) face out 0.15
  fill Workspace.Map.Roads.MXMain.Eastway.Barrier@8360.5,1.5,542.0+ at (8321, 2, 542) face out 0.15
  fill Workspace.Map.Roads.MXMain.Eastway.Barrier@10970.0,1.5,610.0- at (10992, 2, 610) face out 0.15
  fill Workspace.Map.Roads.MXMain.Eastway.Barrier@11711.2,1.5,610.0+ at (11672, 2, 610) face out 0.15
  fill Workspace.Map.Roads.MXMain.HaloBridgeNorth.Barrier@8866.0,1.5,1658.9+ at (8866, 2, 1562) face out 0.40
  fill Workspace.Map.Roads.MXMain.HaloSpur.Barrier@10914.0,1.5,112.3- at (10914, 2, 77) face out 0.15
  fill Workspace.Map.Roads.MXMain.HaloSpur.Barrier@10914.0,1.5,-1311.8- at (10914, 2, -1377) face out 0.40
  fill Workspace.Map.Roads.MXMain.HaloSpur.Barrier@10914.0,1.5,-676.1+ at (10914, 2, -663) face out 0.15
  fill Workspace.Map.Roads.MXMain.HaloSpur.Barrier@10914.0,1.5,-2070.3+ at (10914, 2, -2057) face out 0.40
  fill Workspace.Map.Roads.MXMain.MesaRoad.Barrier@5010.1,1.5,-5368.5+ at (5043, 2, -5357) face out 0.40
  fill Workspace.Map.Roads.MXMain.MesaRoad.Barrier@3597.0,1.5,-5446.0- at (3529, 2, -5446) face out 0.15
  fill Workspace.Map.Roads.MXMain.MesaRoad.Barrier@3859.6,1.5,-5514.0- at (3777, 2, -5514) face out 0.15
  fill Workspace.Map.Roads.MXMain.MesaRoad.Barrier@2965.7,1.5,-5514.0+ at (3097, 2, -5514) face out 0.15
  fill Workspace.Map.Roads.MXMain.MesaRoad.Barrier@5735.4,1.5,-5107.4- at (5693, 2, -5123) face out 0.40
  fill Workspace.Map.Roads.MXMain.MesaRoad.Barrier@2414.6,1.5,-5446.0+ at (2549, 2, -5446) face out 0.15
  fill Workspace.Map.Roads.MXMain.NorthSpur.Barrier@-734.0,1.5,-6130.8- at (-734, 2, -6142) face out 0.15
  fill Workspace.Map.Roads.MXMain.NorthSpur.Barrier@326.0,1.5,-3125.5+ at (326, 2, -3051) face out 0.15
  fill Workspace.Map.Roads.MXMain.NorthSpur.Barrier@-734.0,1.5,-7224.9+ at (-734, 2, -7122) face out 0.15
  fill Workspace.Map.Roads.MXMain.NorthSpur.Barrier@326.0,1.5,-2217.8- at (326, 2, -2311) face out 0.15
  fill Workspace.Map.Roads.MXMain.Westway.Barrier@-3888.6,1.5,-447.6+ at (-3877, 2, -443) face out 0.15
  fill Workspace.Map.Roads.MXMain.Westway.Barrier@-3186.9,1.5,-151.9- at (-3250, 2, -178) face out 0.15
  flare Workspace.Map.Roads.City2.BeltS.Barrier@12864.0,1.5,-4463.8 at (12864, 2, -4514)
  flare Workspace.Map.Roads.City2.BeltS.Barrier@11552.7,1.5,-3104.0 at (11504, 2, -3104)
  flare Workspace.Map.Roads.City2.BeltN.Barrier@11398.8,1.5,-6136.0 at (11452, 2, -6136)
  flare Workspace.Map.Roads.City2.BeltS.Barrier@9032.0,1.5,-4459.4 at (9032, 2, -4514)
  flare Workspace.Map.Roads.MXWestZ.ZPier3.Barrier@-9852.2,1.5,-859.0 at (-9894, 2, -859)
  flare Workspace.Map.Roads.MXSky.SkyIsletSpur.Barrier@2106.5,1.5,3281.0 at (2180, 2, 3281)
  flare Workspace.Map.MXLand.RoadStuntssouth.longwall_1.Barrier@9139.0,1.5,7344.5 at (9084, 1, 7355)
  flare Workspace.Map.Roads.MXSky.SkyIsletSpur.Barrier@2106.5,1.5,3319.0 at (2180, 2, 3319)
  flare Workspace.Map.Roads.MXMain.MesaRoadStub0.Barrier@8906.5,1.5,-4510.0 at (8965, 2, -4510)
  flare Workspace.Map.Roads.MXMain.MesaRoadStub0.Barrier@8906.5,1.5,-4578.0 at (8965, 2, -4578)
  flare Workspace.Map.Roads.MXWestZ.ZPier1.Barrier@-9700.2,1.5,-2779.0 at (-9680, 2, -2779)
  flare Workspace.Map.MXLand.RoadStuntsmain.longwall_2.Barrier@34.8,1.5,-3689.7 at (-16, 1, -3715)
  flare Workspace.Map.Roads.MXSky.SkyRoadStub1.Barrier@2034.0,421.5,4227.8 at (2034, 421, 4276)
  flare Workspace.Map.Roads.City2.BeltS.Barrier@10497.2,1.5,-3104.0 at (10444, 2, -3104)
  flare Workspace.Map.Roads.Flyovers.Skyway.FlyBarrier@2927.5,4.0,-206.2 at (2932, 3, -193)
  flare Workspace.Map.Roads.City2.BeltS.Barrier@11398.8,1.5,-3104.0 at (11452, 2, -3104)
  flare Workspace.Map.Roads.MXMain.MesaRoadStub1.Barrier@1384.0,1.5,-5446.0 at (1318, 2, -5446)
  flare Workspace.Map.Roads.City2.BeltN.Barrier@10351.3,1.5,-6136.0 at (10392, 2, -6136)
  flare Workspace.Map.Roads.City2.BeltS.Barrier@10341.7,1.5,-3104.0 at (10392, 2, -3104)
  flare Workspace.Map.Roads.MXWestZ.ZPier3.Barrier@-9618.8,1.5,-859.0 at (-9594, 2, -859)
  flare Workspace.Map.MXLand.RoadStuntssouth.wave_1.Barrier@8675.0,1.5,4755.5 at (8730, 1, 4745)
  flare Workspace.Map.MXLand.RoadStuntswest.wave_1.Barrier@-13625.0,1.5,-3644.5 at (-13570, 1, -3655)
  flare Workspace.Map.MXLand.RoadStuntswest.longwall_1.Barrier@-13115.0,1.5,44.5 at (-13170, 1, 55)
  flare Workspace.Map.MXLand.RoadStuntssouth.longwall_2.Barrier@7159.0,1.5,7344.5 at (7104, 1, 7355)
  flare Workspace.Map.MXLand.RoadStuntssouth.kickwall_1.Barrier@8179.0,1.5,7344.5 at (8124, 1, 7355)
  flare Workspace.Map.MXLand.RoadStuntsmain.halftube_2.Barrier@6338.4,1.5,-4806.9 at (6283, 1, -4816)
  turn Workspace.Map.Roads.Bayline.Bayline.Barrier@3342.0,1.5,346.7 at (3335, 1, 345)
  flare Workspace.Map.Roads.MXSouth.CoastBridgeStub0.Barrier@3247.5,1.5,2116.0 at (3205, 1, 2116)
  flare Workspace.Map.MXLand.RoadStuntsmain.halftube_2.Barrier@5994.1,1.5,-5025.4 at (6050, 1, -5017)
  flare Workspace.Map.MXLand.RoadStuntsmain.kickwall_2.Barrier@-7408.6,1.5,-44.5 at (-7353, 1, -55)
  flare Workspace.Map.MXLand.RoadStuntsmain.wave_2.Barrier@-6494.6,1.5,-44.5 at (-6439, 1, -55)
  flare Workspace.Map.Roads.City2.BeltN.Barrier@9032.0,1.5,-4628.9 at (9032, 2, -4574)
  flare Workspace.Map.Roads.MXWestZ.ZPier1.Barrier@-9700.2,1.5,-2741.0 at (-9680, 2, -2741)
  flare Workspace.Map.MXLand.RoadStuntsmain.halftube_1.Barrier@-5089.9,1.5,-404.8 at (-5045, 1, -439)
  flare Workspace.Map.Roads.MXMain.WestwayStub0.Barrier@-1915.0,1.5,-76.0 at (-1905, 1, -76)
  flare Workspace.Map.MXLand.RoadStuntsmain.wave_1.Barrier@-444.1,1.5,-8161.7 at (-408, 1, -8204)
  flare Workspace.Map.Roads.MXMain.MesaRoadStub1.Barrier@1384.0,1.5,-5514.0 at (1318, 2, -5514)
  flare Workspace.Map.Roads.City2.BeltN.Barrier@11561.9,1.5,-6136.0 at (11504, 2, -6136)
  flare Workspace.Map.Roads.Bayline.Bayline.Barrier@3350.9,1.5,278.6 at (3335, 1, 274)
  flare Workspace.Map.MXLand.RoadStuntsmain.kickwall_1.Barrier@-3506.4,1.5,-371.7 at (-3451, 1, -360)
  flare Workspace.Map.Roads.MXWestZ.ZPier3.Barrier@-9618.8,1.5,-821.0 at (-9594, 2, -821)
  flare Workspace.Map.MXLand.RoadStuntsmain.halftube_1.Barrier@-4694.1,1.5,-503.2 at (-4739, 1, -469)
  flare Workspace.Map.Roads.MXSky.SkyRoadStub1.Barrier@1966.0,421.5,4227.8 at (1966, 421, 4276)
  flare Workspace.Map.MXLand.StuntBaysmain.loop_02.Barrier@8766.0,1.5,937.4 at (8866, 2, 872)
  flare Workspace.Map.Roads.City2.BeltN.Barrier@12864.0,1.5,-4617.2 at (12864, 2, -4574)
  flare Workspace.Map.MXLand.RoadStuntsmain.longwall_1.Barrier@4022.3,1.5,-5524.5 at (4077, 1, -5535)
  flare Workspace.Map.Roads.City2.BeltN.Barrier@10497.2,1.5,-6136.0 at (10444, 2, -6136)
  turn Workspace.Map.Roads.MXWestZ.ZHarborLine.Barrier@-11068.1,1.5,-892.9 at (-11065, 2, -889)
  left: Workspace.Map.Roads.SouthLink.SouthLink.Barrier@-1933.0,31.5,1286.0+: Workspace.Map.Roads.SouthLink.Joints.Barrier ends inside its last 16 studs (a flare would uncover that end)
  left: Workspace.Map.Roads.SouthLink.SouthLink.Barrier@-1933.0,31.5,1218.0+: Workspace.Map.Roads.SouthLink.Joints.Barrier ends inside its last 16 studs (a flare would uncover that end)
  left: Workspace.Map.Roads.MXSky.SkyIsletSpur.Barrier@2106.5,1.5,3281.0+: Workspace.Map.Roads.MXSky.SkyRoad.Barrier ends inside its last 16 studs (a flare would uncover that end)
  left: Workspace.Map.Roads.MXSky.SkyIsletSpur.Barrier@2106.5,1.5,3319.0+: Workspace.Map.Roads.MXSky.SkyRoad.Barrier ends inside its last 16 studs (a flare would uncover that end)
ends: 150 parts laid in Map.Roads.RoadFixes.Ends (cap 500), 0 changes over the cap left
### 73 apply lanes: finished true err nil
lanes: 0 barrier pieces across JSkyLink's lanes; 1 of 401 sign poles in a lane (1 can move, 0 of them to the nearest spot round their foot; 0 find no spot within 40); 0 roadside trees in a lane; 0 town kerb trees reaching a lane
  sign Workspace.Map.MXLand.StopSignsC.StopSign in CAv0 -> moved (5.5, 0.0)
lanes: 0 things moved away, 1 signs moved, 0 signs with no spot within 40 removed (kept), 0 kerb trees replaced by Tree3, 0 dropped
### 73 apply pads: finished true err nil
pads: 105 RaceBoost plates in Map.MXLand: 105 with their chevrons already (left as they are: the side roads' Models, the glide rows'; 0 of them with a corner off the deck to be moved onto it whole, 0 of those finding no spot), 0 loop entry pads (LoopEntryPad) to get their chevrons where they stand, 0 bare -> 0 pads (0 pairs merged onto a road's middle, 0 single), 0 moved across onto their highway 
pads: 0 done (0 new pads of 7 parts, 0 sets of 6 chevrons beside a loop entry pad, 0 game pads moved whole onto their deck)
### 73 check all: finished true err nil
mouths: SlipNose standing: 0 (0 wanted)
mouths: car boxes along each road's last 60 studs onto the highway and along both slip lanes: 5611 boxes, 0 blocked at 0 sides
floors: 12518 points inside the corners: 0 lower than 0.3 under the deck (worst 0.00); 0 steps over 0.05 between neighbours 1.5 apart
ends: 2347 barrier pieces (with my trimmed copies), 4694 ends: 26 at slip joins (the slip builder's), 4576 held (110 of them by my own pieces), 55 no floor in front, 1 covered, 32 unclear side; STILL TO FIX: 0 gaps, 0 steps, 0 corner notches, 0 free ends (0 short pieces to turn), left: 0 too short, 4 with another barrier ending inside their last 16 studs
  left: Workspace.Map.Roads.SouthLink.SouthLink.Barrier@-1933.0,31.5,1286.0+: Workspace.Map.Roads.SouthLink.Joints.Barrier ends inside its last 16 studs (a flare would uncover that end)
  left: Workspace.Map.Roads.SouthLink.SouthLink.Barrier@-1933.0,31.5,1218.0+: Workspace.Map.Roads.SouthLink.Joints.Barrier ends inside its last 16 studs (a flare would uncover that end)
  left: Workspace.Map.Roads.RoadFixes.Ends.Barrier@2098.5,1.5,3281.0+: Workspace.Map.Roads.MXSky.SkyRoad.Barrier ends inside its last 16 studs (a flare would uncover that end)
  left: Workspace.Map.Roads.RoadFixes.Ends.Barrier@2098.5,1.5,3319.0+: Workspace.Map.Roads.MXSky.SkyRoad.Barrier ends inside its last 16 studs (a flare would uncover that end)
ends: my pieces in Map.Roads.RoadFixes.Ends: 8 gap, 6 taper, 42 corner fill wedges, 46 flare, 46 trimmed copies, 2 turned whole, 0 shifted; flares steeper than 1 in 8 against their line (or with no copy): 0; turned pieces steeper than 1 in 6: 0
pads: 105 RaceBoost plates in Map.MXLand: 0 without their chevrons, 1 of F2's rule not inside / 0.03 .. 0.1 over their deck, 0 off-centre (a highway: its slot; a road up to 36 wide: its middle), 1 with a corner off any deck; not judged: 2 loop entry pads (74's), 6 glide-row pads (62's own arrows)
  Workspace.Map.MXLand.Funmain.Boosts: 40
  Workspace.Map.MXLand.Stopsmain.stop_04: 1
  Workspace.Map.MXLand.StuntBaysmain.pipe_04: 1
  Workspace.Map.MXLand.RoadStuntsmain.glide_1: 3
  Workspace.Map.MXLand.StuntBaysmain.loop_02: 1
  Workspace.Map.MXLand.Stopsmain.stop_05: 1
  Workspace.Map.MXLand.StuntBaysmain.tunnel_06: 1
  Workspace.Map.MXLand.RoadStuntsmain.glide_2: 3
  Workspace.Map.MXLand.Stopsmain.stop_01: 1
  Workspace.Map.MXLand.StuntBaysmain.tunnel_05: 1
  Workspace.Map.MXLand.Stopsmain.stop_03: 1
  Workspace.Map.MXLand.StuntBaysmain.pipe_03: 1
  Workspace.Map.MXLand.Stopsmain.stop_02: 1
  Workspace.Map.MXLand.StuntBaysmain.jump_07: 1
  Workspace.Map.MXLand.Rural.Boosts: 46
  Workspace.Map.MXLand.StuntBaysmain.jump_08: 1
  Workspace.Map.MXLand.StuntBaysmain.loop_01: 1
  Workspace.Map.MXLand.Rural.Boosts.Boost11.BoostPad at (-3808, 1876): a corner off its deck
lanes: barrier pieces across JSkyLink 0; sign poles in a lane 0 (of 401); roadside trees in a lane 0; town kerb trees reaching a lane 0
lanes: circus islands 3: lane boxes their bounding box meets 16, their true cylinder meets 0
### breakables
Breakable: 16506 units (Bench 115, Cone 127, Crate 644, Fence 1755, Lamp 3110, Pole 68, Tree 10584, Umbrella 103); cleared 13980 old model tags
### Workspace parts 226425 lights 3519