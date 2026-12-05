# Report E: the mainland's frame and the region switch (contract `contracts\E_mainland_frame.md`)

Files only: no Studio or MCP call, no play test, no git, no agent. ASCII, LF. Every file I edited was first copied to
`pre\before_regions\` (this folder's eight) or `pre\city2_regions\` (City 2's three). `35_halo_move.lua`, `reports\D.md`,
`94_map_check.lua` and the kit's builders were not touched; `C.world()` still returns south's W when `_G.MX_REGION` is
unset (with the new region fields and the Halo Bridge change of section 6).
The geometry was checked offline with a Python mirror of `layouts\main.lua`'s road and land code (fillet, junction pins,
stubs, the Westway's fork, grids, joins, the three asserts, the tile classification, the reshape tiles) plus mirrors of
70_border's pieces and of RoadNetwork's Coast node numbering. They live in the session scratchpad (`mirror_main.py`,
`border_mirror.py`, `coast_nodes.py`, folder
`C:\Users\physt\AppData\Local\Temp\claude\b07dc0221fa454cb\a97a133f-102d-4c53-ae8f-953c4e45b1e8\scratchpad\`), not in the project.
(Revised once on the coordinator's word: the Westway now forks off the Coast highway at C003 on the ground; its first
version left the Coast's west side at C037, which is on the Western Viaduct, 30 up.)

## The files (two lines each)
- `layout.lua`: the region switch: runs `layouts\<_G.MX_REGION or "south">.lua` with this folder's C and returns its W
  with `W.region` set.
- `layouts\south.lua`: today's layout.lua, moved, with section 6 (the Halo Bridge starts at its own node MXHB_01) and the
  region's names (`W.root/label/tag/net/Records/TrafficCap/OldWalls/Grids/Spots/Beds`); every number as before.
- `layouts\main.lua`: the mainland as data: land polygon (rounded 600), slabs, the six rules of height and material,
  Eastway / Halo Bridge North / Halo Spur / Mesa Road / North Spur / Westway (a fork off the Coast at C003), Jackpot
  City, three towns, joins, beds, old walls, the closed border, the reshape tiles; asserts the junction rule, no
  overlaps, 40 from existing roads.
- `common.lua`: City 2's C past its guard, the record helpers, `C.city2`; then loads the region's layout once
  (`C.world()` with C passed on) and sets `C.region/rootName/label/tag` from it. Progress tables stay `_G.MX_*`.
- `10_clear.lua`: the region's beds (W.Beds): trees, lamps, (mainland) old wall parts in a bed, barrier + sound wall
  openings where a new road leaves an old highway (square on, or forking off its bend as south's Coast Bridge); to
  `MXRemoved.<W.Records.beds>`; dry lists the tallest terrain and thing over each bed's line (W.TallestInBeds).
- `20_terrain.lua`: count / apply / undo by City 2's tile writer (mainland: samples the seam first, merges held tiles);
  "reshape" (Halo's old ground, City 2's tiles, no record); "cut-dry" / "cut" / "cut-undo" (the cuttings, TerrainRegions in
  `MXRemoved.MainCuts`).
- `40_roads.lua`: City 2's road layer into `Map.Roads.<W.root>`; dry / apply / undo as before; "apply" takes an optional
  chain name (south's "HaloBridgeStub0").
- `60_world.lua`: net / net-undo through City 2's writer with `W.net`; slip / slip-undo rewrite only the region's own rows
  (south's bare, as before; the mainland's between `-- MX MAIN SLIP` lines); traffic only where `W.TrafficCap` (south).
- `70_border.lua`: lays the region's line (closed for the mainland), keeps pieces of any region standing exactly where a
  wanted one stands, takes other regions' off-line pieces and the old walls out (records), WorldMin / WorldMax.
- `90_check.lua`: road / net / traffic (City 2's), border (closed lines walked round), count (W.Spots: south's middle and
  ring corners; the mainland's Jackpot City and three towns).

## The numbers the mainland layout gives (Python mirror)
- **74 chains, 81,326 studs of road, 244 new nodes, 272 edges; 8 junctions with lights; 11 slip-road sides.** Every
  road is on the ground (y 0): nothing raised, no piers.
- Highways (36,962): Eastway 7,237 (3 chains, 31 nodes), Halo Bridge North 1,474 (1 chain, no AI traffic), Halo Spur
  3,646 (3), Mesa Road 7,857 (3), North Spur 8,807 (3, 56 nodes), Westway 7,941 (3, 41 nodes; its no-traffic first piece
  450 long). Every one but the Halo Bridge North has G1's no-traffic end chains (150, the Westway's first 450).
- The Westway's fork at C003: the Coast's outer barrier round its north-west bend crosses the Westway's deck for the
  first **205** studs (sqrt(334^2 - 266^2) + 3, south's construction), opened by 10_clear 35 each side of the line; the
  Westway's own barrier on that side starts at 205, no lamp before 265. **The bend's side, worked out from the geometry
  (the side the bend's centre (-1700, 190) lies on), is the Westway's left: the same side as south's Coast Bridge's**
  (in both the old highway turns left into its bend, seen from the fork's travel: west then south here, east then north
  at C150). The same formula on south's numbers (C150 (3000, 2150) heading east, centre (3000, 1850)) gives south's own
  hard-coded -1, so the sign follows the road layer's convention. The bend's outer barrier (2 wide, out to radius 335)
  runs over the Westway's deck from its right edge (within the first 37) to its left edge (about 202 along); the
  Westway's right barrier, 34 off its line, carries the Coast north leg's straight on.
- Streets (44,364): Jackpot City 20,800 (19 chains: 3 runs, 12 blocks, 4 links to the North Spur), west town 7,000 (11),
  east town 7,024 (11), north town 9,540 (17).
- Lights (8): MXJ_400_m4200, _m4840, _m5480, _m6120, _m6760, _m7400 (the Strip), MXJ_m300_m5480, MXJ_1300_m5480 (the WIDE
  cross street; the last also where the Mesa Road comes in).
- Slip sides (11): RN_N < NorthSpurStub0, C2BS_33 < HaloSpurStub1, MXEW_09 < HaloBridgeNorth, MXEW_16 < HaloSpurStub0,
  MXEW_05 < east town, MXWW_31 < west town, MXNS_08 < north town, MXNS_27 / 30 / 33 / 36 < the four Jackpot links. None at
  C003 (lanes that run straight on need none) and none at C2JW (the Mesa Road arrives as the Midway did). South keeps 18:
  its C2BS_33 row goes.
- Asserts: all pass in the mirror (junctions 50+ from every bend; no deck overlaps another but round a shared node). The
  nearest approaches to existing lines (deck edge to line): the Coast's north-west bend **43.1** (the Westway at MXWW_02,
  225 along, where the bend's line has curved 76 off the Westway's; the fork's own first 225, where the bend leaves the
  Westway's deck by design, is left out of the check as at every shared node), Ring / North boulevard / moved beltway /
  Midway 117, Coast north leg 192, Halo Bridge 262, Service road 427.
- Lamps: at most ~534 before gaps (lampStep 300 on highways, 240 on streets); the real count is lower.
- **Terrain tiles: 4,705 in 5 slabs (1,905 sea, 2,800 shaped)**; the reshape: 299 of City 2's tiles. Land polygon 229 M
  studs2 before rounding.
- Border: 20 corners, closed, 80,780 studs, 48 runs (each an unseen wall and a sea wall: 96 pieces); of south's 40
  pieces 28 stand on the new line and stay (15 unseen walls, 13 sea walls: the two sea walls at (-2312, 4600) and
  (15400, 6400) are mitred for south's turns there and are re-laid), 12 go to `MXRemoved.MainBounds`; the mainland
  lays 68.
- Section 6: south's Halo Bridge keeps every node place and name from MXHB_02 on (the same code with the same `start`
  computes them); its block gains `node("MXHB_01", 8900.00, 0.00, 2050.00)`; edge count unchanged.

## Options added to City 2's files (copies before in `pre\city2_regions\`)
- `city2\20_terrain.lua`: `W.MergeHeld` (nil for City 2 and south: `held and not W.MergeHeld` = "kept" exactly as the old
  `record and holds(t)`; no `listed`, no copies, no 6th record field, the undo loop runs y -40, -8, 24 as before);
  `W.ClearTo` (nil -> 0 in the max: the same `ny`). A record row may carry a 6th field (the top written); undo clears to
  `t[6] or 56`. Count / report texts are unchanged when MergeHeld is unset. Any mode but undo / count writes (so
  "reshape" works and names the waypoints).
- `city2\40_roads.lua`: chain option `endWall` (no City 2 or south chain sets it).
- `city2\60_world.lua`: with `C.netBlock`, own junction names already in Signals keep their place and only new ones are
  appended (south today: its names are last, so the list comes out byte for byte the same; City 2 without netBlock: as
  before); `NB.run` (only the mainland sets it): the new module is run (pcall) before it is written.
- `common.lua` / `layout.lua` / `90_check.lua` of City 2: not changed (this folder's common overrides `C.world`).

## Assumptions not checked without Studio (file:line)
- `layouts\main.lua:156, 352-354`: RN_N is RoadNetwork's pin at (360, 0, -1150) on the Ring's level north straight (read
  from `src\Shared\RoadNetwork.lua` 253); the North boulevard meets it from the inside.
- `layouts\main.lua:156, 355-362`: C003 = (-1700, 0, -110), where the Coast's north leg begins its bend south round
  (-1700, 190), radius 300, deck and barrier reaching 35 (RoadNetwork.CoastBounds; build\map\roads.lua; the coordinator
  measured the node and the level corridor west of it: Forest trees, the old west wall, the bend's own pieces).
- `10_clear.lua:144-148`: the Coast's barrier round that bend is the game's highway barrier (DP Barrier, 2 x 4.2) as at
  C150: its outer pieces between C003 and 205 along are cut, its inner ones (inside radius 300) stay; the Ring's barrier
  and SoundWall (0.4 x 5.4) at RN_N and the moved BeltS barrier at C2BS_33 likewise.
- `layouts\main.lua:324-325` (`trim0 = -HALF`): the Midway's laid deck ends at x 6,917 (City 2's layout trim1 33 at C2JW),
  flush with the Eastway's first piece; the Midway's own stop line (2.5 before its end) and barrier ends stay as laid.
- `layouts\main.lua:568`: south's HaloBridgeStub0 is level on land z 2,050 .. 2,200 (its nodes y 0 .. 0.3).
- `layouts\main.lua:663, 698-705`: City 2's ground today is what City 2's layout's W.height gives (the reshape keeps it
  from 380 off the old beltway and along the Midway); any hand edit there would meet a step.
- `layouts\main.lua:678`: City 2's woods stand 60+ from its old shore (city2\50_sides.lua 135), so fading its ground into
  this land's over z_old 2,230 .. 2,276 moves no moved tree's ground.
- `layouts\main.lua:731`: City 2 never wrote its old ground above 68 in the reshape tiles (hills <= 62, top + 6).
- `layouts\main.lua:117` + `city2\20_terrain.lua:54`: today's terrain = the old map's fill x -2,800 .. 4,000 and City 2's
  slab, both from z -2,400, plus backdrop mountains reaching over those edges; a new tile with any voxel in y -26 .. -18 is
  merged; one whose overhang is only higher up is written over (the overhang above the new ground becomes the seam's mound).
- `20_terrain.lua:34`: `C.groundY` 2 studs inside each old edge reads the old ground's top (the seam).
- `city2\20_terrain.lua:192`, `20_terrain.lua:168-175`: `Terrain:CopyRegion` takes a Region3int16 of cells with an
  inclusive max, `PasteRegion(region, minCell, true)` restores exactly, and TerrainRegions this large may be stored in
  ServerStorage (they are saved with the place).
- `20_terrain.lua:93-98, 131-133`: ReadVoxelChannels' arrays are [x][y][z] over `region.Size / 4` cells and may be
  changed in place and handed back to WriteVoxelChannels.
- `layouts\main.lua:757-765` / `70_border.lua`: every old wall part is a direct child (Part or Model) of Map.EdgeWall,
  EdgeWallNorth, EdgeBlock or Bounds inside those boxes; anything else in the folders stays and is not listed.
- `70_border.lua` (keep test 0.05 / 0.9999): south's pieces in the place match the pieces this file would build for the
  same runs (the same construction): the mirror finds 28.
- `60_world.lua` + `city2\60_world.lua:183`: before main's "net" RoadNetwork holds C2MW_61, C2JW, C2BS_33 where D's
  "data" put them and MXHB_01 (south's "net" again); else the run check refuses with the missing node.
- AI traffic on the new network (four trunks with stub ends, 11 joins, dead-end town streets, 8 lights) was not planned:
  the planning session's traffic gate. (At C003 the planner sees what it sees today: the Westway's first edge carries no
  traffic, so C003 stays the Coast's "bend".)

## Order to run (runner: `_G.MX_MAIN = true`, `_G.MX_REGION = "main"` for the mainland or `nil` for south, then
`local C = loadstring(game:GetService("HttpService"):GetAsync(BASE .. "common.lua", true))()`; `return C.run(file, mode[, arg])`)
1. main `20_terrain.lua` "count" -> "apply" (poll `_G.MX_Terrain`; the seam is read first, from today's old edges).
2. slip roads reverted (`_G.SlipRevertOnly = true` + `build\map\sliproads.lua`).
3. `35_halo_move.lua` "apply" + "data" (D's).
4. **south's change** (`_G.MX_REGION = nil`):
   a. `10_clear.lua` "undo" -> "apply": south's record then no longer holds the beltway opening it made for the Halo
      Bridge (D moved it to C2BS_33's new place); step 6 makes it again as the mainland's for the Halo Spur. (Leaving
      south's alone also works: the old opening is where the Halo Spur arrives, but it then belongs to south's record.)
   b. `40_roads.lua` "apply" "HaloBridgeStub0": its first deck piece from MXHB_01 at full width with both barriers.
   c. `60_world.lua` "net" (MXHB_01 in the block; this also repairs the block D left naming the moved C2BS_33) and
      "slip" (18 rows).
   d. `90_check.lua` "road" "HaloBridgeStub0", "net".
5. main `20_terrain.lua` "reshape" (poll `_G.MX_Terrain`).
6. main `10_clear.lua` "dry" (read the tallest-in-bed lines) -> "apply".
7. main `20_terrain.lua` "cut-dry" -> "cut" (poll `_G.MX_Cut`).
8. main `40_roads.lua` "dry" -> "apply" (poll `_G.MX_Roads`).
9. main `60_world.lua` "dry" -> "net" -> "slip"; then `build\map\sliproads.lua` (both regions' 29 sides).
10. main `70_border.lua` "dry" -> "apply".
11. main `90_check.lua` "road", "net", "traffic", "border", "count"; then the other passes (breakables, 80_ridewalls,
    75_map, the kit) once they know the mainland.
Undo, backwards: 70_border "undo", 60_world "slip-undo" (+ sliproads) and "net-undo", 40_roads "undo", 20_terrain
"cut-undo", 10_clear "undo", 20_terrain "undo" (merged tiles pasted back, the rest cleared to their recorded top). The
reshape has no record: its undo is City 2's own `20_terrain.lua` on City 2's layout (`_G.C2_PORT_MAIN = true`), after
the city is moved back. Undo south's change by `pre\before_regions\layout.lua` as layout.lua and the same south steps.
**Keep the order between regions:** south's "net" or "net-undo" rewrites the WorldBounds line with south's own, so after
either run the mainland's "net" again; south's 70_border "undo" while the mainland's border stands would remove the 28
south pieces the mainland's line uses (undo the mainland's first).

## Asked for and not done, or done differently, plainly
- **Westway:** it forks off the Coast at C003 on the ground (the coordinator's correction: the contract's join on the
  Coast's west side lands on the Western Viaduct, 30 up). Built as south's Coast Bridge's fork: the deck at C003 at the
  Coast's width, 0.05 under it, the bend's outer barrier opened and its own barrier on the bend's side from 205, no slip
  road at its start. South's widths table is left out: both widths are 66, so it would be all 66 (south's own stays as
  it was). The bend's side is worked out from the geometry and comes out the same as south's (left), not the opposite.
- **Eastway's first piece starts 33 before C2MW_61** (where the Midway's deck stops), not at the node: at the node there
  would be a 33-stud hole. The Midway's stop line there stays (removing it means re-laying the Midway, City 2's).
- **Mesa Road at C2JW: no slip road.** The contract asks both for slips wherever a road meets a highway and for the
  Midway's arrival there; I followed the specific one: trim 33, a stop line, the beltway's own 37-each-side opening.
- **"A tile that holds terrain today is kept whole":** the slabs stop at today's terrain's own edges (x -2,800, z -2,400,
  x 11,424) instead of the facts' 0-aligned tiles, and a new tile that still holds terrain (an overhanging mountain) is
  merged with it and kept for undo (W.MergeHeld). Kept whole, the tiles holding the old edges would have left strips with
  no ground (16 wide on the west, 160 deep on the north) and every overhang tile a hole.
- **Rule 2 is exact within 500 except south of the moved beltway,** where City 2's own ground reaches its old shore (a
  beach and sea inland after the move): there it fades into this land's over z_old 2,230 .. 2,276. Being exact, it also
  carries City 2's level strips along its old wall lines (x_old 11,150; z_old -1,540) and the bench of the Midway's old
  end beside the Mesa Road west of C2JW (the moved trees stand on them).
- **Rule 5 also fades** toward the shore (as City 2's), toward the moved beltway, and in from today's terrain's edge
  over 320 (so rule 6 meets it without a step). **Rule 6** applies to every new tile within 320 of the old land edges,
  not only those touching an old tile (else a step where its 320 cross into the next tile).
- **Reshape:** this layout's height near and inside the old beltway, City 2's own from 380 out and along the Midway
  (blended over 120 .. 380), so the reshaped tiles meet the ones left as they are; "east of x 6,400" = tiles whose west
  edge is at x 6,400 or more.
- **The cut** lowers the ground beside a deck but never raises it (the Ring's bed at RN_N stays under its deck). Its dry
  mode is "cut-dry". It runs only where a layout gives `W.Records.cuts` (the mainland, whose decks are all on the ground).
- **North town:** its main street runs east-west (z -2,950 as given, not the box's middle), so its residential streets
  run north-south every 200 (x 700 .. 1,900) and the streets along its long edges are east-west (z -3,500, -2,700).
- **W.Grids** for the towns carry `axis / runs / crosses` besides south's CityC fields (their grids are not full); the
  kit's builders (45 / 50 / 55, not mine) still read only south's W.CityC.
- **The existing-road check** uses eight lines (Ring north side, North boulevard, Service road, the Coast's north leg and
  its north-west bend, the Midway's end, the moved beltway, the Halo Bridge) read from RoadNetwork.lua / City 2's layout;
  the rest of the old network is far from the new decks and is left to the Studio dry run.
- **60_world "traffic"** refuses the mainland (no cap of its own, as the contract says). South's 70_border texts changed
  (the same pieces come out); everything else south does is as before.
- Not verified at all: anything in Studio.
