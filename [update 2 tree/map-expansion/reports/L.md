# Report L: the cities pulled in (contract `contracts\L_cities_closer.md`)

## STATE (2026-11-21 ~20:20Z: FINISHED; kept true through the work)
- **Finished and whole:** `layouts_v4\main.lua` (1,071 lines), `south.lua` (712), `west.lua` (1,007), `east.lua` (1,139).
  ASCII, LF. Each is written in one piece by a script from today's `layouts\` file (no hand edit, no half-written
  block). All four load and run to their last line in real Luau (Lune 0.10.5) with every assert passing; Luau's
  compiler and the block checker `luacheck.py` take them. The offline suite below was run on these final files (the
  last edits after the long runs were comments, map boxes and one guard: the four dumps were compared before / after
  and are identical).
- Nothing in `layouts\` or any builder was touched. No Studio / MCP call, no agent. No git write (one read-only
  `git status` slipped into a listing command; it changed nothing).
- **Not checked offline (lines are `layouts_v4\`):**
  - Anything in Studio. Every number below is the layout run in Lune, the game's own `Shared/RoadNetwork` and
    `Shared/Traffic` run offline (stand-in Random: car numbers differ from Studio's by some tens), today's
    `75_map.lua` and `50_sidewalks.lua` themselves run on stand-ins, and ports of `60_world.lua`'s text writing.
  - `20_terrain.lua` "reshape" itself was not run. `main.lua:141-144` (W.sdf capped while `W.ClearTo` is set) rests on
    reading `20_terrain.lua:43` and `..\city2\20_terrain.lua:38-45, 157-159`; `main.lua:703-718` (the seam's default)
    rests on City 2's terrain at x 11,422 being what `..\city2\layout.lua`'s height gives. The tile lists themselves
    were checked column by column (below).
  - `10_clear.lua`, `40_roads.lua` (the road layer), `70_border.lua`, `45_signals.lua`, `90_check.lua`,
    `94_map_check.lua`, `57_fill.lua`, `58_roadside.lua`, `build\map\sliproads.lua` were not run: the new bridges'
    decks, piers, lamps and the slip lanes at their landings are checked only as nodes, grades and slip-side numbers.
    The west's skew joints and the east's climbing roads were not mirrored again: their chains are the third
    layout's moved (proven point by point, below), so reports I and J stand for them.
  - The planner's numbers are offline ones; the gate is the planning session's.
- Helper scripts and outputs: session scratchpad, folder `L_closer\` (outside the project; `edit_*.py` regenerate the
  four files from `layouts\`).

## The three targets (the shortest way over the new road data's edges; the whole new `RoadNetwork` run offline)
| to | from | studs | limit | stock 120 | BOOST 162 | the way |
|---|---|---|---|---|---|---|
| NEON HARBOR's ring (MXWR_25) | C003 | **10,136** | 10,400 | 1 min 24 s | 1 min 03 s | Westway 6,491 > Westway bridge 3,645 |
| SUMMIT CITY's ring (MXER_128) | CO_HS | **11,963** | 12,100 | 1 min 40 s | 1 min 14 s | Bayline 1,537 > Midway 2,339 > Eastway 4,950 > Eastway bridge 3,137 |
| CORAL KEY's ring (MXCR_03), the Coast Bridge | C150 | **4,260** | 4,450 | 36 s | 26 s | Coast Bridge 4,260 |

For scale: Halo City's beltway from CO_HS 11,520 (1 min 36 s), unchanged. From Home (S_1): Neon Harbor 12,350,
Summit City 16,414, Coral Key 8,985. City middles from the same edges: Neon Harbor 13,893, Summit City's crest 14,267,
Coral Key 7,260. Farthest chain end from Downtown: MXE_E_19280_m1380, 21,303 studs (112 s at 190; it was 29,760).

## Per region
| | chains | studs (flat) | new nodes | slip rows | lights | third layout |
|---|---|---|---|---|---|---|
| south | 84 | 72,513 | 205 | 18 | 19 | 84 / 75,322 / 233 |
| main | 74 | 77,589 | 228 | 11 | 8 | 74 / 81,326 / 244 |
| west | 116 | 89,452 | 208 | 18 | 27 | 116 / 97,921 / 274 |
| east | 60 | 67,433 | 534 | 9 | 7 | 60 / 71,784 / 576 |

Whole road data after the four "net" + "slip" (ported text, the module run): **2,457 nodes, 2,740 edges, 95 junctions
with lights, 56 slip rows, all 56 resolved** (one cut short, C2BS_33 < MXHS_14 exit / merge 104: the same in today's
network), 223,491 bytes, WorldBounds x -19,212 .. 24,212, z -10,312 .. 10,712; all 366 chain ends reached from D1 and
back. Kit by the rules: south C 76 poles at 19 junctions + 8 stop signs; main J 30 / 8 + 3, towns 1 / 1 / 11; west NH
104 / 27 + 20; east 12 / 3 + 9, 12 / 3 + 8, ER 4 / 1 + 3 (as built). `50_sidewalks.lua` itself (stand-ins): south 180
parts, main 162, west 290, east 151; none on a deck, no overlaps.

**The designs are the third layout's, only moved** (`geo.luau`, chain by chain, every point and every option): south
77 chains = old + (-800, -1600), west 112 = old + (10400, 0), east 56 = old + (-6200, +2200), largest point difference
0.002; the only other chains are the bridges (redrawn) and each ring road, whose points are the old ones moved and
whose lamp gaps differ in the fourth decimal.

### MAIN (`main.lua`)
- Changed: land corners (`:111-114`; `LAND_V3` kept for the trim), Westway ends (-7950, 0) (`:416`), Eastway
  straight along z 576 to (11900, 576) (`:362`), `W.Reshape` (`:805-872`), W.sdf / the seam's default (`:134-144`,
  `:703-718`), `W.Map.over` (`:947-980`).
- **Proof that the rest is identical** (the dump of old against new, 539 lines: 52 differ): chains `Eastway` (nodes
  from MXEW_17 on), `EastwayStub1`, `Westway` (from MXWW_32 on), `WestwayStub1`, their four beds, `Land`, `Map`,
  `Reshape`. The other 70 chains, all 11 slip rows, 8 signals, 4 grids, border, bounds, slabs, spots: the same lines.
  **The Westway's last node is MXWW_36 (-7950, 0); the Eastway's is MXEW_20 (11900, 576).** MXEW_17 keeps its name
  but stands at (11215.3, 576) now (was 11148.3): the hand-edited `-- MX ROADBLOCK` lines name it.
- `_G.MX_MAIN_V3 = true` gives back the third layout: its dump equals `layouts\main.lua`'s but for `W.Reshape`.
- **Terrain: `W.Reshape` = 534 tiles** (west 250: x -9,984 .. -5,888, z -4,352 .. 2,464; east 275 + 9 of City 2's
  slab round the Eastway's old bend: x 10,912 .. 15,008, z -3,840 .. 2,464), clearTo 72 (the old ground there is at
  most 42.0 high); 271 of them held land and are all sea floor now. Checked on all 2,655 tiles of the two ends
  (9.6 M heights, the third layout's ground against the fourth's on the writer's 4-stud columns): every tile with a
  real difference is in the list; 29 listed tiles have none (written again for nothing); outside the list the
  largest difference is 0.000017 (float noise along the unchanged north-west shore), no material differs. With
  `W.ClearTo` set the writer sorts all 534 as "shaped". `W.Slabs` are as built (a build from nothing: 4,705 tiles,
  sea 2,211, shaped 2,494). The undo: `_G.MX_MAIN_V3 = true`, "reshape", `_G.MX_MAIN_V3 = nil` (the same 534
  tiles get the third layout's ground: 0 columns differ from `layouts\main.lua`'s), then the four chains laid again
  and "net" with the flag set.
- Border and bounds: as built (48 runs, 80,780 studs).

### SOUTH (`south.lua`)
- **The shift taken: (-800, -1600)** (`:58`). North by 1,600 is the limit: the shore's northmost point comes to
  z 3,900.6, its beach to 3,750.6, 6.6 inside this layout's slab edge z 3,744 (1,650 puts it out: asserted `:119`,
  mutation tried); sea to the old south shore 1,611 (`:125`). Ring box x 4,700 .. 10,200, z 4,800 .. 7,300.
- Coast Bridge (`:151`): (3000, 2150) > (3900, 2150) > (5700, 3900) > (5700, 4800): **4,258 studs** (4,260 along
  the deck; limit 4,300 asserted `:486`). Its turn at z 3,900, not the picture's 3,400: with the shift held to
  1,600 the picture's line is 4,430 long; 3,900 is the farthest south (whole hundreds) that still climbs to the full
  top (4,000 fails `:491`). Knots (along, y): (0, 0) (404.9, 0) (1829.9, 57) (1843.3, 57) (3268.3, 0) (4258.1, 0);
  top after the easing y 56.3; the island's shore 3,419 along; 46 nodes C150 .. MXCR_03; no dip.
- Halo Bridge (`:158`): (8900, 2050) > (8900, 2700) > (7450, 3700) > (7450, 4800): 3,414 studs (was 4,428). Knots
  (0, 0) (150, 0) (1264.7, 44.59) (2379.4, 0) (3414.4, 0): the ramps meet, top y 43.8, no dip; 38 nodes MXHB_01 ..
  MXCR_10 (the same ring node as built: avenue 6's).
- The profile rule (`:486-505`): top = min(57, what the two 4 % ramps reach); a dip only where the level top holds
  the whole of it (850 studs). **`NEAR = 12` (`:378`, `:523`): an easing's end within 12 of a line point gets no node.
  Found by the planner: without it the Halo Bridge had a deck piece 2.6 long and the offline planner turned its
  traffic round there and dropped 2 tours (8 attempts); with it 0 dropped.** Shortest piece now 13.
- Terrain: `W.Slabs` as built: 2,319 tiles (sea 1,467, shaped 852; it was 1,464 / 855). No reshape.
- The sample block: nothing to drop but a comment; `W.Map.buildings` stays (57_fill's buildings stand in that folder).
- Border, bounds: as built. **Flag: south's own `W.Border` is stage 1's open line; its piece (15400, 6400) >
  (11162, 3000) passes 299 off the moved island. Those pieces stand in `MXRemoved.MainBounds` since the mainland's
  border: never run south's `70_border.lua` "apply".**

### WEST (`west.lua`)
- Land `:124` (the third layout's corners + 10,400), ring box x -15,300 .. -10,900 (`:210`), bridge from **MXWW_36**
  (`:276-277`): (-7950, 0) > (-8500, 0) > (-10300, -1800) > (-10900, -1800): **3,643 studs** (was 12,114). Knots
  (0, 0) (150, 0) (1234.3, 43.37) (2318.5, 0) (3643.4, 0): top y 42.2, no dip; the west shore 2,469 along; 40 nodes
  MXWW_36 .. MXWR_25, pieces 30 .. 150. Dock road ends' names follow the shore (`MXWD_...`).
- Terrain: **new** `W.Slabs` x -19,968 .. -11,008, z -8,448 .. 5,120: 1,855 tiles (sea 836, shaped 1,019; was
  3,975). **Reshape** (`:176-201`): 155 of the mainland's tiles, x -11,008 .. -9,472, z -5,888 .. 2,976, clearTo 40
  (ground in them at most 19.0); none holds the mainland's shore (600+ asserted). Undo: `_G.MX_RESHAPE = "sea"`,
  "reshape", then `nil` (W.height is the sea floor: the same 155 tiles, all "shaped", at most -22).
- Border `:836` (asserted 600+ off both lands, `:845`): the mainland's line with (-10000, -2700) and (-10700, 300)
  replaced by (-11400, -7700) (-16600, -7300) (-19200, -3700) (-18900, 900) (-15400, 3900) (-10600, 3900) between the
  mainland's own corners (-7200, -4900) and (-9600, 3300): 24 corners, 61 runs, 100,833 studs; 42 runs are the
  mainland's (about 82 of their 84 pieces stand: the two sea walls at the changed corners are cut differently), 6 of
  the mainland's runs (12 pieces + those 2) go to `MXRemoved.WestBounds`, 19 runs are laid. Bounds x -19,212 .. 15,412.

### EAST (`east.lua`)
- Land `:135` = the contract's eight corners, unchanged (convex; every assert passes with them). Ring box x 15,000 ..
  19,600, z -1,700 .. 2,100 (`:325`); avenues 15,320 / 15,760 / 16,200 and 18,400 / 18,840 / 19,280; streets z -1,380 ..
  1,780, the boulevard z 200. **Ridge (`:231`): x 17,300, level crest z -1,900 .. 2,300** (200 past the ring's two
  sides: the cutting, 137 each side of the ring's line at its top, lies in the level crest), ends 900: north foot
  z -2,800 (215 inside the north shore), south foot z 3,200. Mine: the 200 and the feet.
- Asserts (`:175-176`, `:468`): sea 1,300+ to the mainland, 1,500+ to Coral Key; land 300+ outside the ring's deck,
  outside its embankment (120) on the south side and its cutting (104) on the north.
- Bridge from **MXEW_20** (`:671`, `:749`): (11900, 576) > (12500, 576) > (14400, 200) > (15000, 200): **3,136
  studs** (was 7,488). Knots (0, 0) (150, 0) (1013.4, 34.53) (1876.7, 0) (3136.0, 0): top y 33.9, no dip; the east
  shore 2,028 along; 33 nodes MXEW_20 .. MXER_128; 9 pier rows, the tallest 31.
- J's offline suite on the new file: `90_check` "road" 19,437 samples, 0 off level (worst 0.16); 187,762 terrain
  columns under decks at least 1.06 under the surface; lamps' feet -0.16 .. 0.10; ring 6.000 %, streets 12.264 %,
  switchback 7.501 % (as built). `W.Tunnels`: MXER_10 .. MXER_18.
- Terrain: **new** `W.Slabs` x 15,616 .. 25,088, z -5,472 .. 3,744 and x 16,384 .. 25,088, z 3,744 .. 6,048: 1,638
  tiles (sea 710, shaped 928; was 3,117). **Reshape** (`:197-221`): 196 tiles of the mainland's slabs 1, 4, 5 and
  south's slab 2, x 13,472 .. 16,384, z -2,816 .. 4,512, clearTo 40 (ground at most 11.4). Undo as the west's.
- Border `:974` (600+ off the east land, the mainland and Coral Key: `:985`): the west's line with (15000, 2900) and
  (15400, -2500) replaced by (16300, 5200) (21100, 5400) (24100, 2500) (24200, -2100) (21300, -4500) (16400, -3900)
  between south's corner (15400, 6400) and the mainland's (15400, -6200): 28 corners, 71 runs, 114,482 studs; 54 runs
  are the west's (about 106 of 108 pieces stand), 7 runs (14 pieces + 2) go to `MXRemoved.EastBounds`, 17 are laid.
  The nearest shore to the whole line: 699 (the mainland's north shore, as built). Bounds x -19,212 .. 24,212.

## The sea between neighbours
Mainland - west land **1,629** (across (-8408, 8)); mainland / Halo City's cape - east land **1,406** (across
(15416, -2280): **the least**); Coral Key - east land 2,492; Coral Key - the old south shore 1,611. (Third layout:
10,458 and 4,537.) The mainland's ground under both bridges' first pieces is level (-0.2: 0 over the plain).

## The planner, offline, on the whole new network
| MaxCars | cars | tours | dropped | forced turns |
|---|---|---|---|---|
| today's src (as built, for scale) | 1,746 | 63 | 0 | 0 |
| new south + main | 1,689 | 63 | 0 | 0 |
| + west | 2,177 | 80 | 0 | 0 |
| whole (cap 20,000) | **2,585** | 79 | 0 | 0 (2nd of 8 lane pairings) |
| whole at today's cap 2,000 | 2,000 (the cap) | 79 | 0 | 0 |

CRing 310, Coast Bridge 79 (was 114), Halo Bridge 64 (86), WRing 307, Westway bridge 25, Neon Harbor's streets 140,
ERing 325, Eastway bridge 22, Summit City's streets 77, Eastway 34, Westway 43. **`W.TrafficCap` rows are left as
they are and still fit: west `from` = the 2000 line that stands today, 2,600 holds its 2,177; east 2,600 > 3,000
holds 2,585.** Main's and south's rows describe what stands.

## The maps (`W.Map`): a change the contract did not name
The west and east lands now lie inside the mainland's bounds, the east land's corner inside south's, and
`75_map.lua` draws a box's sea wherever that layout's own land is not. So the boxes were cut: main `:947-980`
(begins at x -9,050; steps back east of x 14,760 / 13,350), south `:689` (east of x 14,000 from z 3,900), west
`:935-945` (to x -9,050), east `:1023-1037` (four boxes; no neighbour's land in them: asserted). Checked with today's
`75_map.lua` itself, "apply" in memory for south, main, west, east: all run; MapData 45,416 > 64,994 bytes, 1,120
water rects; a second apply gives the same text; **a raster every 24 studs outside the old map's box: 580,754 land
points, 0 under a water rect; 896,976 sea points, 0 undrawn.** Until the west's and east's own "apply" have run, the
strips the mainland and south leave out show as land on the maps.

## Builder changes needed
**None.** Optional and cleaner: `..\city2\20_terrain.lua:45` `if x >= W.MergeX and dmin > 190 then` >
`if x >= W.MergeX and dmin > 190 and not W.ClearTo then`; then `main.lua:141-144` could return the plain distance.

## Assumptions that need Studio, by line
- `main.lua:141-144`: "reshape" lays a far-sea tile voxel by voxel only because W.sdf says 190 there. If a "sea"
  line shows in the reshape's start message (sea > 0), stop: the old land would stay above the water.
- `main.lua:703-718`: the seam along x 11,424; a step of a few tenths between a rewritten tile and City 2's is
  possible. `:822` the tails' numbers (11348 = where the third layout's bend began).
- `main.lua:362, 416`: each tail lays its `EndWall` again at the new end; the west's / east's `10_clear` takes it.
- `south.lua:151`: the Coast Bridge's line leaves today's land at another angle east of x 3,900: `10_clear` "dry"
  says whether a tree or lamp stands in the new strip. `:523`: nodes are fewer by 2 .. 4 a bridge.
- `west.lua:173`, `east.lua:191`: nothing holds terrain in the new slabs ("count": 0). `west.lua:176`,
  `east.lua:197`: copies of the other layouts' slabs. `west.lua:133`, `east.lua:144, 150`: copies of their lands.
- `west.lua:276`, `east.lua:671`: the names MXWW_36 / MXEW_20 (from the new `main.lua`'s dump).
- `east.lua:231`: the ridge's ends near the north shore; `:468` the land round the ring.
- All four `W.Map`: the boxes; `94_map_check.lua` not run.

## THE EXACT ORDER TO RUN (state: west and east fully undone; south standing where first built with `FillC`;
the mainland standing with `Roadsidemain`, `RoadBlocks` and two hand lines in RoadNetwork). Swap `layouts_v4\` in
first: every step below takes the new files. Every builder "dry" first; one lock take a step.
**A. Take down what moves**
1. south (`_G.MX_REGION = nil`): `57_fill.lua` "undo", "C".
2. south: `50_sidewalks.lua` "undo"; `45_signals.lua` "undo".
3. `_G.SlipRevertOnly = true` + `build\map\sliproads.lua` (all 29 sides' lanes out, the trimmed barriers back).
4. south: `40_roads.lua` "undo"; `20_terrain.lua` "undo" (2,319 recorded tiles).
5. main: `58_roadside.lua` "undo".
Not to run: any "net-undo" / "slip-undo" (the mainland's block names south's MXHB_01: "net" again replaces a block
in place), south's `10_clear` "undo" (it would put two barrier pieces back where Halo City's beltway stood), any
`70_border` of south or main, main's `10_clear` "undo".
**B. South again**
6. `20_terrain` "count" (2,319: sea 1,467, shaped 852; 0 hold terrain) > "apply".
7. `10_clear` "dry" (0 barrier pieces; "apply" only if it lists a tree or lamp) .
8. `40_roads` "dry" > "apply" (84 chains).
9. `60_world` "net" (205 nodes; the WorldBounds line is south's until step 13) > "slip" (18 rows).
**C. The mainland's partial steps (`_G.MX_REGION = "main"`)**
10. `20_terrain` "reshape": 534 tiles, all shaped (poll `_G.MX_Terrain`).
11. `10_clear` "dry" ("apply" only if a bed of the four chains lists something).
12. `40_roads` "apply", "Westway"; then "WestwayStub1"; "Eastway"; "EastwayStub1" (each replaces its folder).
13. `60_world` "net" (228 nodes, 74 chains; the two `-- MX ROADBLOCK` lines go with the old block) > "slip" (11
    rows); delete `Map.MXLand.RoadBlocks`; read RoadNetwork back to `src\`, `pack.py`.
14. `build\map\sliproads.lua` (29 sides).
15. `75_map` "apply" (main), then south's; south's `45_signals` "apply" (76 poles, 8 signs), `50_sidewalks` "apply".
16. Gate (about 1,690 cars, 0 dropped; MaxCars stays 2,000); `90_check`; `tools\terrain_over_roads.lua`.
17. south `57_fill` "apply", "C"; main `58_roadside` "apply"; `build\map\breakables.lua`; `80_ridewalls` "apply".
**D. West (`_G.MX_REGION = "west"`)**: `20_terrain` "count" (1,855: sea 836, shaped 1,019; 0 hold) > "apply" >
"reshape" (155) > `10_clear` (the end wall `MXMain.WestwayStub1.EndWall`) > `40_roads` (116 chains) > `60_world`
"net", "slip" (18), read back, `sliproads.lua` (47 sides) > `70_border` (about 82 pieces standing) > gate, "traffic"
> `45_signals` (104 poles at 27, 20 signs), `50_sidewalks` (290), `75_map`, `58_roadside`, breakables, ride walls.
**E. East (`_G.MX_REGION = "east"`)**: the same: "count" (1,638: sea 710, shaped 928) > "apply" > "reshape" (196) >
`10_clear` (`EastwayStub1.EndWall`) > `40_roads` (60) > "net", "slip" (9; 56 sides) > `70_border` (about 106
standing; until it runs the west's border crosses the city at x 15,200) > gate, "traffic" > kit (28 poles, 20
signs, 151 sidewalk parts), `75_map`, `58_roadside`.
Between regions, later: undoing south's or the mainland's terrain while the west / east stand clears their land in
the reshaped tiles (run that region's "reshape" again after).

## Flags
- The Northern Causeway's contract names MXER_08 and MXWR_08: both names still exist, at the new places.
- A highway deck piece of a few studs breaks the planner (above): worth a rule for every later bridge.
