### main 79_tunnels.lua dry
DRY RUN (THE LOOP's VAULT LINE, contract T1b): nothing written
  footprint the mouth on JAvEast: 0 things
  footprint the open cutting LoopWestGate: 0 things
  footprint the tube LoopWestTube (underground): 0 things
  footprint the mouth on JAvWest: 1 things
  footprint the east gate road: 1 things
  footprint the tube LoopEastTube (underground): 0 things
  footprint THE SPIRAL's shaft: 3 things
  footprint THE VAULT (underground): 0 things
to take by name: 1 (37 parts)
  TAKE Workspace.Map.MXBuildings.FillJ.J_030: the West Gate's cutting runs through its lot
to move (a movable kind where it stands): 0 (0 parts)
to cut (the part outside the footprint laid again): 11
  CUT Workspace.Map.MXLand.StructJ.SkywayPark.Paving at (77, -5725) 34 x 30, axis-aligned true (the open cutting LoopWestGate)
  CUT Workspace.Map.MXLand.StructJ.SkywayPark.Paving at (115, -5725) 34 x 30, axis-aligned true (the open cutting LoopWestGate)
  CUT Workspace.Map.MXLand.StructJ.SkywayPark.Paving at (39, -5725) 34 x 30, axis-aligned true (the open cutting LoopWestGate)
  CUT Workspace.Map.MXLand.StructJ.SkywayPark.Paving at (-37, -5725) 34 x 30, axis-aligned true (the open cutting LoopWestGate)
  CUT Workspace.Map.MXLand.StructJ.SkywayPark.Paving at (1, -5725) 34 x 30, axis-aligned true (the open cutting LoopWestGate)
  CUT Workspace.Map.MXLand.StructJ.SkywayPark.Paving at (-75, -5725) 34 x 30, axis-aligned true (the open cutting LoopWestGate)
  CUT Workspace.Map.MXLand.StructJ.CarPark.Paving at (976, -5812) 40 x 48, axis-aligned true (THE SPIRAL's shaft)
  CUT Workspace.Map.MXLand.StructJ.CarPark.Paving at (976, -5772) 40 x 48, axis-aligned true (THE SPIRAL's shaft)
  CUT Workspace.Map.MXLand.StructJ.CarPark.Paving at (976, -5732) 40 x 48, axis-aligned true (THE SPIRAL's shaft)
  CUT Workspace.Map.MXLand.SidewalksJ.Sidewalk at (1276, -5804) 12 x 596, axis-aligned true (the east gate road)
  CUT Workspace.Map.MXLand.SidewalksJ.Sidewalk at (-276, -5804) 12 x 596, axis-aligned true (the mouth on JAvWest)
the ground over the covered columns as it stands: 3829 columns, the cell over the cleared top not full: 0; the least ground over the cleared top 6.60
THE BUILDER'S OWN COUNT: 374 parts (Cutting 44, Portal 1, Shaft 172, Tubes 87, Vault 70), 4 lights, 52 SurfaceGuis; the road layer will lay about 228 deck pieces (and paint) on 6 chains
within 1,024 of Starburst's densest (412, -5248) now: 10630 parts, 101 lights (after: about 11195 parts, 105 lights: + the pilot's, less what it takes)
within 1,024 of THE VAULT (T1b) now: 9046 parts, 101 lights (after: about 9611 parts, 105 lights: + the pilot's, less what it takes)
within 1,024 of THE SPIRAL (T1b) now: 6219 parts, 77 lights (after: about 6784 parts, 81 lights: + the pilot's, less what it takes)
the piece's chains laid already: 0 of 6; Map.MXLand.Tunnels stands: false
### main 79_tunnels.lua clear
moved to ServerStorage.MXRemoved.Tunnels: 1 things (by name 1, movable kinds 0); cut 11 parts into 24 pieces laid again (tag T1Cut)
### main 79_tunnels.lua terrain
the carve: 6433 columns claimed, 35017 cells cleared (that held ground or water), 8 tiles written; the ground before kept as 14 TerrainRegions in MXRemoved.Tunnels
next: wait a few seconds before anything measures it (rays and queries do not see voxels written in the same step)
### main 79_tunnels.lua roads
laid: 6 chains (40_roads.lua "apply" each; the underground ones into Map.Roads.MXTunnels); failed: none
### main 60_world.lua net
RoadNetwork (net): 502202 -> 507331 bytes, 758 new nodes, 130 chains, WorldBounds max x 15412
### main 60_world.lua slip
RoadNetwork.SlipRoads: 12 sides
### rural 60_world.lua net
RoadNetwork (net): 507331 -> 507332 bytes, 1797 new nodes, 27 chains, WorldBounds max x 24212
RoadNetwork after net: 507332 chars, compiles true RoadNetwork.WorldBounds = { min = V(-19212, -60, -10312), max = V(24212, 960, 10712) } -- MX RURAL: max was x 
### poles: 367 same, 0 set, 0 with no listed junction within 60
### main 45_signals.lua apply
grid J: lights: 28 poles at 7 junctions (172 parts, 72 SurfaceGuis); stop signs: 21 (42 parts, 42 SurfaceGuis)
grid TW: lights: 0 poles at 0 junctions (0 parts, 0 SurfaceGuis); stop signs: 1 (2 parts, 2 SurfaceGuis)
grid TE: lights: 0 poles at 0 junctions (0 parts, 0 SurfaceGuis); stop signs: 1 (2 parts, 2 SurfaceGuis)
grid TN: lights: 0 poles at 0 junctions (0 parts, 0 SurfaceGuis); stop signs: 11 (22 parts, 22 SurfaceGuis)
### main 79_tunnels.lua apply
Map.MXLand.Tunnels: 374 parts (374 made), 4 lights, 52 SurfaceGuis (RideDoors on: never climbed); 2 street lamps' Range set to 30 (T1RangeWas); RoadNetwork 507332 -> 507868 bytes (the TUNNELS block in)
next: 75_map.lua for main, then the east's; 80_ridewalls.lua (no MORE row for the tunnels: never ride walls); breakables; 73_road_fixes; then this "check"
read back RoadNetwork: 507868 chars, compiles true, under edges 2