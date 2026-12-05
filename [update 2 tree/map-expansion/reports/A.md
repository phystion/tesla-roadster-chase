# Report A: the frame of stage 1 (contract `contracts\A_frame_roads.md`)

Files only. Nothing was run in Studio: no Studio or MCP call, no play test, no git, no agent. Plain ASCII, LF.
The layout was checked offline: a line-by-line Python mirror of `layout.lua` against `tools\g1_network.json` ("south"),
and a replay of City 2's road layer (trims, junction boxes, stop lines, lamps) on its chains.

## The files (two lines each)
- `common.lua`: City 2's `C` (city2/common.lua, loaded past its own guard) with this folder's guard (main place with
  `_G.MX_MAIN = true`, or `mapx.rbxl`), `C.BASE`, `C.rootName` "MXSouth", `C.landRoot()` = Map.MXLand, `C.removed(name)`
  under ServerStorage.MXRemoved, `C.takeOut` / `C.putBack` (attribute MXParent), `C.job` "MX" / `C.label` "MX South", `C.city2(path, ...)`.
- `layout.lua`: stage 1 as data in City 2's shape: `W.TOP/SURF/SEA/FLOOR`, `W.Slabs`, `W.sdf` (island rounded r 500),
  `W.height`, `W.roadGap`, `W.Chains` (74), `W.Signals` (19), `W.Bounds`, `W.OldBounds`, `W.Existing`, `W.Border`, `W.CityC`, `W.Bridges` (for 10_clear).
- `10_clear.lua`: moves out of the bridges' beds on today's land: trees and lamps within 60 of a bridge's line, and the
  Coast bend's outer barrier / the beltway's south barrier inside a 52 opening (pieces cut, outside stretches re-laid as MX copies).
- `20_terrain.lua`: the south sea and the island by City 2's tile writer in its new-terrain mode: modes count / apply /
  undo; never writes a tile that holds terrain, records what it writes (ServerStorage.MXRemoved.Terrain.Tiles).
- `40_roads.lua`: dry / apply / undo; apply runs City 2's road layer on this layout into Map.Roads.MXSouth
  (bridges raised, piers every 160 on the sea floor, deck lamps every 300), ground-level decks without shadows.
- `60_world.lua`: net / net-undo (the `-- MX SOUTH BEGIN .. END` block after `-- CITY2 END`, WorldBounds, City C's
  signals appended; City 2's writer, compiled before written), traffic / traffic-undo (MaxCars 900 <-> 1600), dry.
- `70_border.lua`: dry / apply / undo: 20 runs along W.Border, each an unseen BoundaryWall (bounds.lua's) in Map.Bounds and
  a 6-thick concrete SeaWall in Map.EdgeWall (mitred corners, tops alternating 0.04); old south bound out; WorldMin / WorldMax.
- `90_check.lua`: road / net / traffic = City 2's checks on this layout (tolerance 0.3, car box 8 x 5 x 16); border (walk
  W.Border: widest uncovered stretch, short walls); count (per folder; within 1,024 of City C's middle and its ring corners).

## Numbers the layout gives (offline mirror)
- Network: 228 new nodes, 74 chains, 275 edges. Every one of G1's 166 node places is a node here; with the bridges'
  extra nodes collapsed the edges are G1's 211 exactly; W.Signals in G1's order. Streets are per block (contract), so
  their edges keep G1's order but carry block names (`CSt2_4` ...), which only Traffic's NoTrafficRoads reads.
- Coast Bridge: 6,054 long, deck from 223 along (computed, below), 66 nodes; profile knots (s, y): 423/0, 1,848/57,
  2,703/57, 3,128/40, 3,553/57, 3,641/57, 5,066/0 (island shore at 5,216). Stubs: C150 .. 450 and the last 150.
- Halo Bridge: 4,426 long, deck from 48 (the beltway's edge), 46 nodes; knots 248/0, 1,673/57, 1,819/51.15,
  1,966/57, 3,391/0 (island shore at 3,541). Grades never over 4 %, joints turn at most about 4 % (City 2's standard).
- Terrain: 2,319 tiles (1,463 sea, 856 shaped); no point inside the border is left without terrain.
- Road lamps: 489 (ring 131); within 1,024 of the worst block centre 90 lights, of the middle 93 (B budgets 110).

## Options added to City 2 files (each first copied to `pre\city2\`)
- `city2\common.lua`: chunk argument `guarded`. City 2's runner calls the chunk with none -> nil -> the same assert.
- `city2\40_roads.lua`: `C.job` / `C.label` (nil -> "C2" / "City 2": the same `_G.C2_Roads` and waypoint names);
  `C.noGroundShadows` (nil -> CastShadow left out of the deck props, as before); `ch.pierStep` (nil -> 72);
  `ch.seaPiers` (nil -> IgnoreWater false, the params' default); `ch.closed` (no City 2 chain sets it: the loop's joint
  is mitred like any other node instead of two square ends). Not asked by name, needed: the ring keeps G1's node order.
- `city2\60_world.lua`: `C.netBlock` = { name, by, after, prefix, wasNote } (nil -> City 2's markers, anchor, "C2"
  prefix and its own WorldBounds strings, byte for byte); a chain's `sidewalk` / `district` in its road options (no City 2
  chain has either -> "" -> the same text); `C.label` in the waypoints.
- `city2\20_terrain.lua`: `W.Slabs` (nil -> { W.Slab }; City 2's slab is whole tiles, so every tile is 256 as before);
  `W.TerrainRecord` (nil -> no voxel read, no record, City 2's undo and its "44 west of x 6,400" rule as before);
  `C.job` / `C.label`; progress fields `kept`, `report`.
- `city2\90_check.lua`: `C.roadTol` (nil -> 0.25), `C.carBox` (nil -> 8 x 5 x 9); the Bayline's two lines in "net"
  only when `W.EndX` exists (City 2's layout has it: printed as before; ours has not: they would error).
- Checked: the lamp culling (40_roads.lua:323-345) and the Joints line (40_roads.lua:317) are unchanged; see below.

## Assumptions not checked without Studio
- `layout.lua:82`: the Coast's SE bend is centre (3000, 1850), radius 300 (RoadNetwork.CoastBounds) and its deck +
  barrier reach 35 (roads.lua: 66 wide, barrier at 34); so the Coast Bridge's deck starts 223 along (not hard-coded).
- `layout.lua:67-71`: today's terrain ends with the row at z 3,580 west of x 4,000, at 3,744 for x 4,000 .. 11,424
  (City 2's slab) and has nothing east of 11,424; so no tile overlaps. "count" says how many hold terrain (0 expected):
  a held tile is skipped whole, which would leave a hole there.
- `city2\20_terrain.lua:46-47`: every terrain of the map has a solid or water voxel in the layer y -28 .. -16.
- `city2\40_roads.lua:266`: a pier ray starting inside the ground (the bridges' level ends, deck underside -1.6 under
  ground at -0.2 / -1.4) meets nothing, so no pier is made there.
- `city2\40_roads.lua:317`: Map.Roads.Bayline has no `Joints` in the main place (City 2's own run there removed any).
- `city2\40_roads.lua:323-345` culls nothing: after `10_clear` no lamp stands within 60 of a bridge's line on today's
  land; the Coast's lamps (roads.lua, poles from y 0) sit above the culling box (top y -1) where the bridge is level;
  City 2's beltway lamps near x 8,900 stand at x 8,769 / 8,989 (south) and 8,879 (north, outside the box) by its layout;
  the ring's lamps by the landings are kept out by the mouths (64 each side).
- `10_clear.lua:98`: barrier pieces are Parts 2 x 4.2 x length in "DP Barrier" with their length on LookVector
  (roads.lua's and City 2's L.beam). `10_clear.lua:16,77`: by a replay of roads.lua's lamp placement, the Coast has a
  lamp at about (3004, 2112), 38 from the bridge's line (moved) and STAGE1's "1 highway lamp" at about (3106, 2090),
  60.2 from it (stays: outside deck + 12, its arm points away). The Coast's beach piece C149-C150 reaches 2.1 into the
  opening and stays (`10_clear.lua:115`); 4 outer pieces go, one copy of 19 is laid; the beltway: 2 pieces, 2 copies of 81.
- `60_world.lua:15`: the WorldBounds line ends "} -- CITY2: max x was 3600" (src does); `60_world.lua:34`: the
  MaxCars line starts "\tMaxCars = 900, -- CITY2: was 700;" (src does).
- `70_border.lua:57`: the old south bound = the Map.Bounds pieces centred on z 2,962 (STAGE1 counts 7).
- `layout.lua:112`: lamp spacing 240 is mine (STAGE1 gives none for the grid); 160 would give about 150 lights round the middle.
- `layout.lua:448`: on the island, ground 1.2 lower and bare under every deck incl. the bridges' island stretch; B's
  outer sidewalks stand on Pavement (the paved box takes in the grid's outermost sidewalks).

## Order to run (runner: `_G.MX_MAIN = true`, then `local C = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/%5Bupdate%202%20tree/map-expansion/common.lua", true))()`, `return C.run(file, mode)`)
1. `10_clear.lua` "dry" -> "apply"
2. `20_terrain.lua` "count" -> "apply" (poll `_G.MX_Terrain`)
3. `40_roads.lua` "dry" -> "apply" (poll `_G.MX_Roads`)
4. `60_world.lua` "dry" -> "net" -> "traffic"
5. `70_border.lua` "dry" -> "apply"
6. B's builders (45_signals after "net", 50_sidewalks, 55_buildings, 80_ridewalls)
7. `90_check.lua` "road", "net", "traffic", "border", "count"
Undo, backwards: 70_border "undo", 60_world "traffic-undo" and "net-undo", 40_roads "undo", 20_terrain "undo" (poll), 10_clear "undo".

## Asked for and not done, or done differently, plainly
- `W.roadLevel` and `W.bench` are not made: nothing reads them (City 2's own W.height was their only reader); on the
  level island W.height uses `W.roadGap` for "under a deck".
- Halo Bridge: no room for the dip to y 40 at 4 % (293 studs between climb and descent): it dips to 51.15, and it has no
  level top at 57 (two eased crests, 56.4; nodes at 55.8). y 40 there would need grades of about 11.6 %.
- "Level for the first 200" is read from where the deck starts (C150's first 223 studs have no deck): else the Coast
  Bridge's deck would begin 1 stud above the Coast.
- The Coast junction: between the Coast's bend and the bridge's deck start (223) there is no deck, a triangle about 220 x
  96 of ground 0.6 under both decks (the contract places the deck start there). Not filled.
- No terrain cap under the bridges (contract): the first ~170 studs of each deck, level on today's land, lie 0.6 over
  today's ground; grass blades may show through.
- Terrain: an extra slab x 11,424 .. 12,192, z 2,976 .. 3,744 (STAGE1's area leaves a void inside the border's diagonal
  there), and the west / east boundary at x 4,000 (City 2's slab edge), not 4,096, so no tile overlaps City 2's sea.
- Nodes beyond G1's: the bridges carry 64 more (STAGE1's spacing: 150 / 80 / ease ends). The ring keeps G1's quirk (the
  first point of sides 2-4 left out by g1_network.py): same node places, so the same corners' last chords.
- 60_world has no separate "undo": its undos are "net-undo" / "traffic-undo" (as specified). 40_roads "undo" leaves the
  island's ground lowered under the decks (20_terrain "undo" clears it with the rest).
- 20_terrain's estimate times the heights only; the voxel writes are not timed (gate G2 times 20 tiles).
- City 2's road layer still overlaps barrier pieces 0.4 and deck pieces 0.02 at joints (its own construction, unchanged).
