### 73_road_fixes apply floors
floors: 156 corners (526 triangles = 1052 wedges), 0 mouth strips; 2 notes
  C133|MXSKY_001 exit: the slip lane in the place is not where the road data puts it (1 of 1 edge segments): left; run "mouths" (the slip builder) first
  C133|MXSKY_001 merge: the slip lane in the place is not where the road data puts it (1 of 1 edge segments): left; run "mouths" (the slip builder) first
floors: 1050 parts laid in Map.Roads.RoadFixes.Floors; terrain at or over the paving's top at 0 probe points
### 73_road_fixes apply ends
ends: 2349 barrier pieces judged (0 of the old map left out: newOnly; 668 of other road folders only holding ends: allRoads judges them; 351 slip-builder lengths holding ends), 4698 ends: 26 at slip joins (the slip builder's), 4562 held (joints), 55 with no floor in front, 1 covered (no ray along the line meets the end face), 32 traffic side unclear
ends: to change: 0 gaps closed (0 of them across a corner, two ends at once), 0 steps tapered, 20 ends flared, 0 short pieces shifted out; 3 too short to flare (left, listed)
  flare Workspace.Map.MXLand.Stopsmain.stop_01.Barrier@-3849.8,1.5,-339.0 at (-3877, 2, -443)
  flare Workspace.Map.MXLand.StuntBaysmain.pipe_03.Barrier@-796.0,1.5,-6206.9 at (-734, 2, -6142)
  flare Workspace.Map.MXLand.StuntBaysmain.loop_01.Barrier@5665.3,1.5,-5238.9 at (5693, 2, -5123)
  flare Workspace.Map.MXLand.Stopsmain.stop_05.Barrier@11607.2,1.5,695.0 at (11672, 2, 610)
  flare Workspace.Map.MXLand.StuntBaysmain.loop_02.Barrier@8766.0,1.5,1497.4 at (8866, 2, 1562)
  flare Workspace.Map.MXLand.StuntBaysmain.pipe_04.Barrier@3464.0,1.5,-5384.0 at (3529, 2, -5446)
  flare Workspace.Map.MXLand.StuntBaysmain.pipe_03.Barrier@-796.0,1.5,-7056.9 at (-734, 2, -7122)
  flare Workspace.Map.MXLand.StuntBaysmain.pipe_04.Barrier@2614.0,1.5,-5384.0 at (2549, 2, -5446)
  flare Workspace.Map.MXLand.Stopsmain.stop_05.Barrier@11057.2,1.5,695.0 at (10992, 2, 610)
  flare Workspace.Map.MXLand.StuntBaysmain.tunnel_06.Barrier@10869.0,1.5,-597.7 at (10914, 2, -663)
  flare Workspace.Map.MXLand.Stopsmain.stop_01.Barrier@-3343.0,1.5,-125.4 at (-3250, 2, -179)
  flare Workspace.Map.MXLand.Stopsmain.stop_02.Barrier@10829.0,1.5,-1991.9 at (10914, 2, -2057)
  flare Workspace.Map.MXLand.Stopsmain.stop_02.Barrier@10829.0,1.5,-1441.9 at (10914, 2, -1377)
  flare Workspace.Map.MXLand.StuntBaysmain.tunnel_05.Barrier@281.0,1.5,-2375.8 at (326, 2, -2311)
  flare Workspace.Map.MXLand.Stopsmain.stop_04.Barrier@3162.5,1.5,-5599.0 at (3097, 2, -5514)
  flare Workspace.Map.MXLand.Stopsmain.stop_04.Barrier@3712.5,1.5,-5599.0 at (3777, 2, -5514)
  flare Workspace.Map.MXLand.StuntBaysmain.tunnel_05.Barrier@281.0,1.5,-2985.8 at (326, 2, -3051)
  flare Workspace.Map.MXLand.StuntBaysmain.loop_01.Barrier@5138.4,1.5,-5428.6 at (5043, 2, -5356)
  flare Workspace.Map.MXLand.Stopsmain.stop_03.Barrier@8255.8,1.5,457.0 at (8321, 2, 542)
  flare Workspace.Map.MXLand.StuntBaysmain.tunnel_06.Barrier@10869.0,1.5,12.3 at (10914, 2, 77)
ends undo: 152 laid pieces deleted, 68 things put back, 0 kept (their place stands again: a builder laid it anew), 0 kept (where they stood is gone)
ends: 152 parts laid in Map.Roads.RoadFixes.Ends (cap 500), 0 changes over the cap left
### 73_road_fixes check all
mouths: SlipNose standing: 0 (0 wanted)
mouths: car boxes along each road's last 60 studs onto the highway and along both slip lanes: 5611 boxes, 0 blocked at 0 sides
floors: 12518 points inside the corners: 0 lower than 0.3 under the deck (worst 0.00); 0 steps over 0.05 between neighbours 1.5 apart
ends: 2349 barrier pieces (with my trimmed copies), 4698 ends: 26 at slip joins (the slip builder's), 4562 held (94 of them by my own pieces), 55 no floor in front, 1 covered, 32 unclear side; STILL TO FIX: 0 gaps, 0 steps, 20 free ends (3 too short to flare)
  still to fix: flare Workspace.Map.MXLand.Stopsmain.stop_02.Barrier@10829.0,1.5,-1991.9 at (10914, 2, -2057)
  still to fix: flare Workspace.Map.MXLand.StuntBaysmain.pipe_03.Barrier@-796.0,1.5,-7056.9 at (-734, 2, -7122)
  still to fix: flare Workspace.Map.MXLand.StuntBaysmain.loop_02.Barrier@8766.0,1.5,1497.4 at (8866, 2, 1562)
  still to fix: flare Workspace.Map.MXLand.Stopsmain.stop_03.Barrier@8255.8,1.5,457.0 at (8321, 2, 542)
  still to fix: flare Workspace.Map.MXLand.Stopsmain.stop_02.Barrier@10829.0,1.5,-1441.9 at (10914, 2, -1377)
  still to fix: flare Workspace.Map.MXLand.Stopsmain.stop_04.Barrier@3162.5,1.5,-5599.0 at (3097, 2, -5514)
  still to fix: flare Workspace.Map.MXLand.StuntBaysmain.loop_01.Barrier@5138.4,1.5,-5428.6 at (5043, 2, -5356)
  still to fix: flare Workspace.Map.MXLand.StuntBaysmain.tunnel_06.Barrier@10869.0,1.5,-597.7 at (10914, 2, -663)
  still to fix: flare Workspace.Map.MXLand.Stopsmain.stop_05.Barrier@11057.2,1.5,695.0 at (10992, 2, 610)
  still to fix: flare Workspace.Map.MXLand.StuntBaysmain.pipe_03.Barrier@-796.0,1.5,-6206.9 at (-734, 2, -6142)
  still to fix: flare Workspace.Map.MXLand.StuntBaysmain.tunnel_05.Barrier@281.0,1.5,-2985.8 at (326, 2, -3051)
  still to fix: flare Workspace.Map.MXLand.Stopsmain.stop_01.Barrier@-3849.8,1.5,-339.0 at (-3877, 2, -443)
  still to fix: flare Workspace.Map.MXLand.StuntBaysmain.tunnel_06.Barrier@10869.0,1.5,12.3 at (10914, 2, 77)
  still to fix: flare Workspace.Map.MXLand.StuntBaysmain.pipe_04.Barrier@2614.0,1.5,-5384.0 at (2549, 2, -5446)
  still to fix: flare Workspace.Map.MXLand.StuntBaysmain.tunnel_05.Barrier@281.0,1.5,-2375.8 at (326, 2, -2311)
  still to fix: flare Workspace.Map.MXLand.Stopsmain.stop_04.Barrier@3712.5,1.5,-5599.0 at (3777, 2, -5514)
  still to fix: flare Workspace.Map.MXLand.Stopsmain.stop_05.Barrier@11607.2,1.5,695.0 at (11672, 2, 610)
  still to fix: flare Workspace.Map.MXLand.StuntBaysmain.pipe_04.Barrier@3464.0,1.5,-5384.0 at (3529, 2, -5446)
  still to fix: flare Workspace.Map.MXLand.Stopsmain.stop_01.Barrier@-3343.0,1.5,-125.4 at (-3250, 2, -179)
  still to fix: flare Workspace.Map.MXLand.StuntBaysmain.loop_01.Barrier@5665.3,1.5,-5238.9 at (5693, 2, -5123)
ends: my pieces in Map.Roads.RoadFixes.Ends: 8 gap, 6 taper, 70 flare, 68 trimmed copies, 0 shifted; flares steeper than 1 in 8 against their line (or with no copy): 0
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
lanes: barrier pieces across JSkyLink 0; sign poles in a lane 1 (of 377); roadside trees in a lane 0; town kerb trees reaching a lane 0
lanes: circus islands 3: lane boxes their bounding box meets 16, their true cylinder meets 0