# Contract J - the east frame (SUMMIT CITY): report

## STATE AT STOP

Written at the planning session's stop order (2026-11-21), from the numbers already in hand. No check was started
after the order. True to `layouts\east.lua` as it stands: 1,002 lines, 59,411 bytes, ASCII, LF.

### Finished

- `layouts\east.lua` is whole and final. No edit was in progress when the order came: it reads from line 1 to its
  `return W` with no half-written block. After its last edit (a local renamed `cover`) it was loaded and run in real
  Luau offline (Lune 0.10.5, see "How it was checked"): it loads in about 0.4 s and every assert of its own passes
  (lines 927-1001), and the whole offline suite below was run again on this final file.
- It holds everything the contract lists: the land and its two terrain slabs, the ridge, the ring road (south side
  over the ridge, north side through a cutting), the two flank grids, the three streets over the ridge, the crest
  road, one switchback, the Eastway's sea bridge, the lights, the slip rows, the kit's grids, the border, the bounds,
  the spots, a map entry.
- I touched only `layouts\east.lua` and `reports\J.md`. No Studio / MCP call, no git, no agent.

### Not finished

- This report is shorter than planned (no prose on each choice's reasons beyond the lists below). The numbers in it
  are complete.
- Nothing else is unfinished in the layout.

### Not checked by my offline run (line numbers are `layouts\east.lua`)

- **Nothing was run in Studio.** Every number below comes from the layout run offline and from copies of the
  builders' arithmetic.
- **W.Map (902-925) was never run against `75_map.lua`, not even offline.** I had just opened the west agent's
  offline dry harness for it and had not run it. Its field names follow `layouts\west.lua`'s W.Map by reading.
- **Slip lanes themselves** (the 9 rows of W.Slips; `ringJunction` at 365, its LANE_EDGE assert at 368):
  `build\map\sliproads.lua` and the module's slip curves were not run. Only `RoadNetwork.slipSides`' numbers were:
  exit 110 / merge 110 / reach 80, uncut, on all 9.
- **`45_signals.lua` was not run**: its counts below are from its rules read by hand (lines 112-117, 147, 178-184,
  198 of `..\city2\45_signals.lua`).
- **`70_border.lua` was not run** on W.Border (865) / W.BorderClosed / W.Bounds (871) / W.OldBounds (872) /
  W.OldWalls (873): only the border's length and run count by my own count.
- **`10_clear.lua` was not run**: W.Beds (726), W.TallestInBeds (727), W.EndWalls (728).
- **`20_terrain.lua` was not run**: its tile count and 4-stud columns were copied (W.Slabs at 140, W.height from
  815). Smooth terrain between columns is not modelled.
- **The road layer was not run**: its sections, tilted boxes, bend wedges, lamp loop and terrain cap were copied.
- **AI traffic**: the game's own `Shared/Traffic` run offline with a stand-in Random, so car numbers differ from
  Studio's. Not the planning session's gate.
- **W.Tunnels (377)** only records the ring's stretch in the cutting (MXER_10 to MXER_18). I did not confirm at stop
  which builder, if any, reads it.
- **`%d` formats**: Lune does not refuse a fraction in `%d` (Studio does). Line 95 asserts whole studs for every
  node name (93-95); the other uses (346, 544, 681) take loop indexes, read by eye.

### Fields assumed from the west's layout

- **W.EndWalls, line 728**: `{ { "Roads", "MXMain", "EastwayStub1" } }`. Taken from `layouts\west.lua:678` and read
  by `10_clear.lua:252-260` (the west agent's addition, which may still change). It assumes the mainland's road layer
  left a part named `EndWall` in `Map.Roads.MXMain.EastwayStub1` (`..\city2\40_roads.lua:292-301`) and that the field
  is a list of paths under the map folder.
- **W.net.wasNote, line 18**: `" -- MX WEST: max was x 15412, z 10712"`, with `after = "-- MX WEST END\n"`,
  `name = "MX EAST"`, `prefix = "MXE_"`, `run = true`. Shape taken from `layouts\west.lua:14`. It assumes the west's
  "net" has been run first (so its END line is in `RoadNetwork` to write after) and that WorldBounds' max then is the
  west's (x 15412, z 10712: `layouts\west.lua:752`; today's line is `src\Shared\RoadNetwork.lua:2173`).
- Also the west's way: `W.OldShore = math.huge` (28), `W.MergeX = -math.huge` (by 140), `W.OldBounds` = the west's
  W.Bounds (872), `W.OldWalls = { folders = {}, boxes = {} }` (873), `W.Records` / `W.TerrainRecord` names
  ("EastBeds", "EastBounds", "EastWalls", "EastTerrain"), W.Map's `overBounds` / `over` / `convex` (902-925).

### Builder changes I found (none made)

1. `build\map\lib.lua:1042`, `limit(cx, cz, math.min(y, top) - c)` -> `limit(cx, cz, y - c)`. `top` is the piece's
   MIDDLE top, so under the upper half of a sloped piece the ground is capped to the middle's height, not to the deck
   above it: a dip under the deck's upper end of half the piece's length times its grade. Not needed for the layout
   to work: the layout keeps sloped pieces short instead (STEP at 167: streets 26, ring ramps 48, switchback legs
   60), which keeps the dip at the size City 2's climbing roads already show (about 1.3 to 1.6 studs).
2. `50_sidewalks.lua:142-155` lays level rectangles at ONE height per grid. So the ridge's roads get none: their
   grid entry (554, tag "ER") has no runs or crosses, only `roads`. Sidewalks along EOver1..3 / ECrest / ESwitchback
   would need a sloped-strip pass over `g.roads`.
3. `75_map.lua:388, 442-447` keeps a single "MXM bounds" note for every `overBounds` region. The west's report
   (`reports\I.md`) found undo breaks once more than one region uses it; the east is the third. A note per region is
   needed. The maps also have no snow kind: the east shows as ordinary land.
4. Nothing needed in `10_clear` / `20_terrain` / `40_roads` / `60_world` / `70_border` / `90_check` / `45_signals`
   as far as the offline runs show. Note only: the road layer never caps terrain under bend wedges or under decks
   whose top is over y 40 (`build\map\lib.lua:1025-1029`), so the ridge's upper roads rely wholly on W.height's bed
   (`deckAt`, from 745).

### What I would have done next

1. Run the west agent's offline `75_map.lua` dry harness on the east's W.Map (its `test_map.luau` takes the layout's
   name as its argument). Only opened, not run.
2. Write this report at full length. Nothing more was planned in the layout.

## How it was checked

No Python copy: the layout itself was run in Luau with Lune 0.10.5 at
`C:\Users\physt\Desktop\Roblox Games\+1 Jump Verity\world2-work\tools\lune.exe` (another project's tool, only
executed). Its Vector3 is 32-bit like Roblox's. Lune's CFrame.lookAt is wrong; the layout uses no CFrame.

Harness (mine, in the session's scratch folder, which a reboot may clear):
`C:\Users\physt\AppData\Local\Temp\claude\b07dc0221fa454cb\a97a133f-102d-4c53-ae8f-953c4e45b1e8\scratchpad\J_east\`

| file | what it copies or runs |
|---|---|
| `load.luau`, `t1.luau` | loads the layout; asserts ASCII and no CR |
| `stats.luau` | chains, studs, the road layer's lamp loop, terrain tiles, the border |
| `net.luau` | `60_world`'s emission; the block, lights and slip rows put into a copy of `src\Shared\RoadNetwork.lua` and RUN: paths, approachControl, slipSides, kit counts |
| `kit.luau` | the real `50_sidewalks.lua` with stand-ins, its parts caught |
| `decks.luau` | lib's sections and quads: `90_check` "road" samples; terrain columns under real footprints |
| `ground.luau` | banks, steps, the cutting |
| `feet.luau` | lamps' and barriers' feet, piers, heights' cost |
| `traffic.luau` | the game's `Shared/Traffic` through agent G's offline harness |

Mutation test: 8 of 8 deliberately broken variants were caught by the layout's own asserts.

## The numbers

Totals: **60 chains, 71,784 studs (3D), 576 new nodes** (plus the existing MXEW_31), 621 deck pieces, **7 junctions
with lights, 9 slip rows**, 493 lamps, **3,117 terrain tiles**.

| road | chains | studs | pieces | new nodes | steepest |
|---|---|---|---|---|---|
| ERing "Summit Loop", highway 66 wide, closed | 1 | 15,593.8 (flat 15,588.5) | 132 | 132, MXER_01..132 | 6.000 %, joint turn 3.00 % |
| EastwayBridge + Stub0 + Stub1 "Eastway", highway | 3 | 7,488.1 (150 + 7,188.1 + 150) | 74 | 73, MXEB_02..74 | 4.000 % |
| west flank: avenues EWAv1..3 | 3 | 9,480 | | 27, MXE_W_x_z | level |
| west flank: streets EWSt<k>_<i> | 18 | 7,920 | | | level |
| west flank: links EWLinkN, EWLink3/5/7 | 4 | 1,280 | | | level |
| east flank: the same (EE..., MXE_E_x_z) | 25 | 18,680 | | 27 | level |
| EOver1..3, the streets over the ridge | 3 | 6,626.5 (flat 6,600) | 252 | 249, MXE_R_x_z | 12.264 %, joint turn 2.60 % |
| ECrestN, ECrestS, the crest road | 2 | 2,370 | 3 | 1 | level at y 90 |
| ESwitchback | 1 | 2,345.7 (flat 2,343.5) | 68 | 67, MXES_nn | 7.501 %, joint turn 2.99 % |

By kind: "road" 56 chains, 48,702 studs; highway 2 chains, 15,744; raised highway 2 chains, 7,338.

Steepest grade per road kind: **ring (highway) 6.000 %** of a 6 % limit; **bridge (raised highway) 4.000 %** of 4 %;
**streets 12.264 %** of 12.5 % (the three over the ridge; every flank street is level); **switchback 7.501 %** of
8 %. The asserts are at 936 (tolerance 0.005 studs).

Lights (W.Signals, 7, all on the boulevard z -2000): MXE_W_21520_m2000, MXE_W_21960_m2000, MXE_W_22400_m2000,
MXE_R_23500_m2000 (crest road x boulevard), MXE_E_24600_m2000, MXE_E_25040_m2000, MXE_E_25480_m2000.

Slip rows (W.Slips, 9; ring node < the road that meets it): MXER_08 < MXE_W_21960_m3580; MXER_131 <
MXE_W_21520_m2790; MXER_128 < MXE_W_21520_m2000; MXER_125 < MXE_W_21520_m1210; MXER_20 < MXE_E_25040_m3580;
MXER_29 < MXE_E_25480_m2790; MXER_32 < MXE_E_25480_m2000; MXER_35 < MXE_E_25480_m1210; MXER_128 < road
EastwayBridgeStub1. In the real module all 9 resolve with exit 110 / merge 110 / reach 80 uncut, junction kind
"ramps"; no node comes out "bend" or "terminus".

Kit: signals by the rules 28 poles at 7 junctions (EW 12 at 3, EE 12 at 3, ER 4 at 1) and 20 stop signs (9 + 8 + 3).
The real `50_sidewalks.lua` offline: EW 75, EE 76, ER 0 = 151 parts, none on a deck, no overlaps, the longest 1,141.

Lamps 493: ring 119, west flank 63 + 54 + 4, east flank 63 + 54 + 4, over the ridge 48, crest 17, switchback 19,
bridge 48. Feet stand -0.16 .. +0.10 from the ground.

Tiles by kind: 3,117 (57 x 49 + 54 x 6): **sea 1,637, shaped 1,480**. Offline cost 0.03-0.08 s a shaped tile.

Land: 84.8 M square studs, highest 89.8; Snow 96.8 %, Ground 2.6 % (under decks), Sand 0.6 % (beach). Hills at most
29.2. All 256,990 sampled heights finite.

Border: 30 corners, 145,311 studs, 89 runs, closed.

RoadNetwork offline: the block is 576 nodes, 60 chains, 45,198 bytes, 0 name clashes; with it the module has 2,335
nodes and 2,531 edges. All 70 chain ends are reached from D1 and back; the farthest is MXER_35 at 29,082 studs.
Approaches: 28 under lights, 20 stop, 181 free.

Decks offline: 20,742 `90_check` "road" samples, 0 over its 0.3 (worst 0.16 on the switchback's hairpins, 0.07 ring,
0.06 bridge). 192,076 terrain columns under real deck footprints: the ground stands at least 1.06 under the surface
(`tools\terrain_over_roads.lua` flags within 0.25). 11,340 terrain rays, 0 over.

### The ring's profile (south side; s counted from (25100, -100) going west)

Knots (s, y): (0, 0) (1500, 90) (1700, 90) (3200, 0), that is x 25100 y 0, x 23600 y 90, x 23400 y 90, x 21900 y 0:
straight 6 % ramps (RING_GRADE, CREST at 283) eased over 60. Nodes: MXER_44 (25129.81, -103.36) y 0 on the corner
chord (332), MXER_45 x 25100 y 0.45, MXER_46 x 25070 y 1.80, a node every 48 on the ramps, MXER_78 x 23570 y 90,
MXER_80 (23500, 90, -100) the crest's middle, MXER_82 x 23430 y 90, MXER_115 x 21900 y 0.45, MXER_116 y 0.
North side, level at y 0 through the cutting: MXER_10 (22400, -3900), MXER_14 (23500, -3900), MXER_18 (24600, -3900).
The south embankment stands up to 34.4 high, sides 43 %. The cutting is 90 deep at the crest and 274 wide at its top
(a 14-stud shelf each side, then 1:1).

### The bridge's profile

Line (652): (14150, 120) (16500, -250) (20000, -2000) (21200, -2000), rounded. Knots (s, y): (0, 0) (150, 0)
(1575, 57) (2340, 57) (2765, 40) (3190, 57) (3717.9, 57) (5142.9, 0) (7485.3, 0), 4 % ramps. The mainland's shore is
at s 237.1, the east's at s 5,292.9; 2,342 studs run at y 0 on the east land. 31 pier rows, the tallest 77. It starts
at the mainland's MXEW_31 (574) and lands on the ring's west side at (21200, -2000) = MXER_128 (705).

### The switchback

From (24600, -2395), a 4-way with the east flank's street there, to (23500, -3025) on ECrestN. Level stubs of 60;
four bends of radius 70 turning 70 / 140 / 140 / 70 degrees in chords of 16; legs 570.9 / 569.5 / 570.9; 69 nodes.
It follows the hillside, capped at 7.5 % (SWITCH at 266): legs up to 4.2 %, hairpins 7.5 %, cut up to 2.8 and fill up
to 0.3 against the bare hill, banks 35 %. `traffic = false` (547): AI cars do not use it.

### AI traffic, offline (stand-in Random)

Today 1,772 cars on 63 tours. With the east at MaxCars 2,000: 2,000, the cap is hit (ring 220, bridge and streets
0). At a cap of 3,000: 2,233 cars, 72 tours, 0 dropped, 0 forced turns: ring 328, bridge 51, flank streets and links
58, over the ridge 13, crest 3, switchback 0; 28 older roads move by 1-5 cars. MaxCars must rise for the east to get
cars, and the west adds its own.

## Where I departed from the contract or chose

- **Node names** are MXE_W_x_z, MXE_E_x_z, MXE_R_x_z (and MXER_nn, MXEB_nn, MXES_nn), not one MXE_x_z. `45_signals`
  tells a grid's junctions by its prefix, so two grids sharing one prefix would build every light twice. W.net.prefix
  stays "MXE_".
- **Three W.Grids entries** (the loop at 395, and 554): the flanks "EW" and "EE" in the mainland's shape, and "ER"
  for the ridge's roads with no runs or crosses.
- **Two terrain slabs** (140), because south's slab already reaches x 16,384 south of z 3,744.
- **Ring**: the north side's two tangent points are not nodes (315-316) and each corner is 7 chords of 157, so the
  edge beside the north junctions is 216.5 and the slip lanes come out whole (they need 140). That edge lies 4.6
  degrees off the side's line.
- **Links to the ring**: the middle avenue north, and streets z -2790 / -2000 / -1210 west and east. None at the foot
  avenues (the cutting's mouth), none south.
- **Streets over the ridge** are level for 30 at each junction, nodes every 26 (STEP, 167).
- **Ground** (745-860): highway bench blend 120 (City 2 uses 70); the bed is taken from the nearest deck piece; a lip
  rule keeps the ground 0.6 under a deck's outer 5 studs; a chain's own end is square; hills fade up the ridge and
  near roads; the city's level ground is the ring's box plus 250.
- **Added though not asked**: W.Map (902), W.Profiles (504), W.Tunnels (377). No W.TrafficCap.

## Assumptions that need Studio, by line

| line | assumption |
|---|---|
| 18 | the west's block and END line are in `RoadNetwork` before the east's "net"; the wasNote's numbers are the west's max |
| 130, 657-660 | the mainland's shore from a COPY of main's LAND; the mainland is level at y 0 from MXEW_31 to its shore 237 along |
| 140 | nothing but sea stands in the two slabs: "count" must report 0 tiles holding terrain |
| 167 | the cap's dip under sloped pieces stays the size City 2 shows at these piece lengths |
| 374 | a closed highway chain of 132 pieces lays as City 2's closed chains do |
| 365-368 | slip lanes fit on the ring beside every junction; none built or seen |
| 492-497 | streets and the crest road meet level; lamps and stop lines sit right on climbing streets |
| 505-550 | bend wedges on a climbing hairpin (worst offline 0.16 of 0.3); its 4-way start gets no stop sign by the game's rule as my offline run gave it |
| 574, 728 | MXEW_31 is the mainland's Eastway stub end (`src\Shared\RoadNetwork.lua:1866`, chain at 2083); its end wall is where 728 says |
| 714-718 | the bridge's three pieces (stubs without traffic, piers, deck lamps, density 0.35) lay as south's and the west's do |
| 745-860 | smooth terrain between 4-stud columns keeps under the decks (at least 1.06 offline); `MATS.Snow` (`..\city2\20_terrain.lua:27`) looks right; the cutting and embankment sides hold |
| 865-873 | `70_border` keeps and removes the right pieces of the west's border; until then the old border crosses the bridge's line at about x 15,200 |
| 902-925 | W.Map: unchecked (see the top) |

## Order to run (runner `_G.MX_MAIN = true`, `_G.MX_REGION = "east"`, after the west)

1. `20_terrain` "count" (expect 3,117 tiles: sea 1,637, shaped 1,480; 0 holding terrain), then "apply".
2. `10_clear` "dry" (one end wall, `Map.Roads.MXMain.EastwayStub1.EndWall`; the bed EastwayBridge and its tallest
   terrain), then "apply".
3. `40_roads` "dry", then "apply".
4. `60_world` "dry", "net", "slip" (9 rows); read `RoadNetwork` back to `src\`; then `build\map\sliproads.lua`, dry
   first.
5. `70_border` "dry", then "apply".
6. `90_check` road / net / traffic / border / count; `tools\terrain_over_roads.lua`; the traffic gate, then the cap.
7. Later the kit (`45_signals`, `50_sidewalks`), `75_map`, breakables, `80_ridewalls`.

Undo runs backwards. Any other region's "net" rewrites WorldBounds: run the east's again after it. The mainland's
`40_roads` would lay the Eastway's end wall again.

## Not done, and flags

- Not verified in Studio at all. No Python mirror: the Luau run stands in for it.
- Node names are not literally MXE_x_z. No sidewalks on the ridge's roads with the kit as it is.
- The approved picture lands the Northern Causeway at (23500, -3900) = MXER_14, in the middle of the 90-deep
  cutting, and Bayshore East at (23500, -100) = MXER_80, on the crest, whose level stretch is 140 between its
  easings with ring edges of 35 there (slip lanes need 140 each side). Neither is built here; both need a decision.
- MaxCars must rise (2,233 offline with the east alone).
