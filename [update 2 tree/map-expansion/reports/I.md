# Report I: the west's frame (contract `contracts\I_west_frame.md`)

## STATE AT STOP (2026-11-21 ~16:25Z: stopped on the planning session's order, before my last pass over this report)
- **Finished, and whole top to bottom:** `layouts\west.lua` (905 lines: it parses and runs to its last line in a Luau
  VM, every assert passing) and `10_clear.lua` with the `W.EndWalls` option (it compiles; before: `pre\before_I\`).
  No half-written block, no TODO in either.
- **The checks below were run on the layout as it stands, but for one last comment-only edit** (a comment moved from
  line 606 to 672): after it only "loads and runs" (the same 116 chains, 97,921 studs, 274 nodes) and "compiles" were
  run again; the block checker `luacheck.py`, the mirror, the planner and the map runs were not repeated.
- **This report's body was written just before the stop.** Its line numbers into `layouts\west.lua` and
  `10_clear.lua` were corrected to the files as they are now; its numbers are the outputs of the runs named in "How
  it was checked". I did not get to re-read it once more against those outputs line by line. Line numbers into other
  agents' files (`layouts\east.lua`, `75_map.lua`, `50_sidewalks.lua`) are as I read them and may have moved.
- **Not finished / not checked by my mirror:**
  - `10_clear.lua:252-260` (the end-wall block) was never run: it compiles and was read; nothing stands in for
    Studio's instances.
  - The exit and merge lanes themselves (`build\map\sliproads.lua` is not mirrored): only that all 18 sides resolve
    in the game's RoadNetwork with their lengths uncut. Not checked: a lane against a deck, a lamp or the kit's
    sidewalks, notably where two roads share a ring node (MXWR_25: street 6's link and the bridge; MXWR_27: street
    8's link and the middle dock road: `layouts\west.lua:199, 213-222`).
  - The ground as voxels: only `W.height` / `W.sdf` were sampled (`:702-740`); the bridge's piers are counted as
    places (75), not against a sea floor; `20_terrain.lua` "count"'s held tiles, `90_check.lua` and the kit's own
    builders were not run (the sidewalk and signal numbers come from ports of their rules).
  - The skew joints rest on readings of the road layer, not on a run of it: `:321-326` (the tuck), `:417` and `:436`
    (`lowStart` + `trim0` + `junctions` at point 1), `:428` (the streets' extra 0.05).
  - The traffic numbers are the offline harness's (a stand-in Random), not Studio's.
  - Anything in Studio.
- **What I would have done next:** (1) the whole offline suite once more on the final file and this report re-read
  against its outputs; (2) a stand-in run of `10_clear.lua`'s new block; (3) a mirror of the slip lanes at the 18
  sides; (4) one more read of `layouts\west.lua` for comments that no longer match their code (none known).

Files only: no Studio or MCP call, no play test, no git, no agent. ASCII, LF. Written: `layouts\west.lua` (905 lines),
this report, and one option in `10_clear.lua` (first copied to `pre\before_I\10_clear.lua`). Nothing else was touched.

**How it was checked** (everything in the session scratchpad,
`C:\Users\physt\AppData\Local\Temp\claude\b07dc0221fa454cb\a97a133f-102d-4c53-ae8f-953c4e45b1e8\scratchpad\I_west\`, nothing in
the project):
- **The real Luau, not only a mirror.** A Luau runtime is on this PC after all: Lune 0.10.5, the one report G found
  (`C:\Users\physt\Desktop\Roblox Games\+1 Jump Verity\world2-work\tools\lune.exe`, another project's tool, only executed).
  `run_west.luau` loads `layouts\west.lua` itself with Roblox's Vector3 (32-bit, as Studio's) and runs it to its last
  line: it parses and every assert of the layout passes. `more_checks.luau`: Luau's compiler takes `layouts\west.lua`
  and `10_clear.lua` (and refuses a test line with an `end` after an if-expression). The coordinator's block checker
  `..\luacheck.py` passes both. Lune's Luau does NOT refuse `%d` with a fraction as Studio's does: every `%d` was
  checked by reading (below).
- **A mirror of the road layer** (`roadlayer.py`: written from `..\city2\40_roads.lua` and `build\map\lib.lua`'s
  sections / secPoint / quad, not from the layout) lays every chain of the layout's dump: decks as polygons with
  heights, the painted stretches, stop lines, lamps, barrier pieces, pier places (`mirror_west.py`).
- **The game's own road data and planner.** `test_traffic.luau` (on contract G's `..\harness.luau`) writes the west's
  block, lights and slip rows into `src\Shared\RoadNetwork.lua`'s text the way `..\city2\60_world.lua` "net" and
  `60_world.lua` "slip" do (ported), runs that module, then `Traffic.build` of `src\Shared\Traffic.lua`. The harness's
  Random is a stand-in: car numbers differ from Studio's by some tens.
- **Today's `75_map.lua` itself** ("dry", "apply", "undo", in memory, on the three UI scripts of `src\`, stand-ins for
  `game`: `test_map.luau`, `test_map_undo.luau`); `50_sidewalks.lua`'s algorithm and `..\city2\45_signals.lua`'s spots
  ported (`kit_mirror.py`); `70_border.lua`'s pieces ported (`border_mirror_west.py`: on the mainland's line it gives
  report E's 48 runs, 80,780 studs).
- Pictures of the mirror's laid decks, for my own look (they are not Studio): `west_city.png`, `west_landing.png`,
  `west_x_st10.png`, `west_x_av2.png`, `west_t_av1.png` there.

## The files (two lines each)
- `layouts\west.lua`: the west as data in south's and the mainland's shape: land (rounded 600), one slab, the ring road,
  the grid with the park, the diagonal, links, dock roads, the bridge with its profile, the ground, the closed border,
  `W.Grids` / `W.Spots` / `W.Map`; asserts the junction rule, the lanes' room, the diagonal's 90, the bridge's grade, no
  deck overlaps but round shared nodes.
- `10_clear.lua`: one option, `W.EndWalls` (below). With it unset (south, the mainland) the run and every printed line
  are as before.

## The numbers the layout gives (the real layout under Lune; the laid pieces by the mirror)
- **116 chains, 97,921 studs of road, 274 new nodes (+ the mainland's MXWW_41), 361 edges; 27 junctions with lights;
  18 slip sides; 3,975 terrain tiles.** After "net" (the module run offline): RoadNetwork 2,033 nodes, 2,271 edges, 88
  junctions with lights, 47 slip rows all resolved, every one of the west's 18 with exit 110 / merge 110 / reach 80 uncut.

| road | chains | studs | nodes it names first | notes |
|---|---|---|---|---|
| ring `WRing` [MXWR_01 .. 70] | 1 | 14,789 | 70 | closed; 18 barrier openings (14 inside, 4 outside); 93 lamps stand |
| avenues `WAv1` .. `WAv8` (`WAv5N`, `WAv5S`) | 9 | 22,496 | 85 grid + 7 of the diagonal | one chain each through every crossing |
| diagonal `WDiag1E, 2W, 2E, 3W, 3E, 4W, 6E, 7W, 7E, 8W` | 10 | 3,066 | 5 (its street crossings) | SW leg 1,839, NE leg 1,226 |
| streets `WSt<street>_<block>` | 76 | 38,135 | 0 | 71 blocks, 5 of them two chains (`...W` / `...E`) |
| links `WLinkN2, S2, N3, S3, N5, S5, N6, S6, W4, E4, W6, E6, W8, E8` | 14 | 4,480 | 0 | 320 each |
| dock roads `WDock1` .. `3` (north to south) | 3 | 2,841 | 3 [MXWD_] | 858, 977, 1,006 |
| bridge `WestwayBridgeStub0`, `WestwayBridge`, `WestwayBridgeStub1` | 3 | 12,114 | 104 [MXWB_002 .. 105] | 150 + 11,811 + 150 |

- By kind: highway 26,903 (ring + bridge), boulevards (52) 13,591 in 23 chains, streets (36) 57,427 in 89.
- Nodes by degree: 4 ends (3 dock roads' and the bridge's start), 162 through, 42 three-way, 67 four-way.
- **Lights (27):** avenue 3's eleven crossings, avenue 6's eleven, street 6's seven (avenues 1, 2, 3, 4 and 6, 7, 8), less
  the two counted twice: 104 approaches (poles). **Stop rule** (RoadNetwork.approachControl): 20 approaches at 20 T's of
  the grid (the kit's stop signs), and the diagonal's 4 ends (no sign: below). No junction with lights has all its
  approaches in one phase.
- **Slip sides (18)** at 15 ring nodes: avenues 2, 3, 5, 6 north (MXWR_02, 04, 08, 10) and south (48, 46, 42, 40),
  streets 4, 6, 8 west (62, 60, 58) and east (23, 25, 27), dock roads (21, 27, 29), the bridge (25). MXWR_25 has street
  6's link inside and the bridge outside (as south's MXCR_10); MXWR_27 street 8's link and the middle dock road.
- **Terrain tiles: 3,975 (75 x 53): sea 2,801, shaped 1,174.** Land 66.2 M studs2 before rounding (convex). On a
  64-stud grid of the land: Grass 12,630, Pavement 2,801, Ground 630, Sand 95 points; highest ground 27.4. Largest
  step between ground points 4 apart outside road beds: 0.92 (the sea floor's slope off the beach). Every node on the
  west land has the bed (plain - 1.2, Ground) under it.
- **Border:** 25 corners, 72 runs, 120,810 studs, 144 pieces. Of the mainland's 96 pieces 74 stand where this line wants
  one and stay; 22 go to `MXRemoved.WestBounds` (10 unseen walls, 12 sea walls); the west lays 70 (34 + 36). Longest
  piece 1,963. The line keeps 748 or more off the west land's corner polygon (the beach ends 150 off the shore).
- **Lamps (one light each): 591** (street 420, ring 93, on the bridge's barriers 78). Within 1,024 of the city's middle
  79; of a ring corner 42 .. 47; of the bridge's landing 69 (Downtown: 228). None stands on or within a stud of a deck.
- **Parts, estimated:** decks 493, barrier pieces 350, lamps 591 x 3, the bridge's 75 pier places (2 piers + a cap where
  the deck is 4+ over the ground): about 2,800, before the slip lanes.
- **AI traffic, offline** (default seed; the same harness gives today's network 1,772 cars where Studio has 1,781):
  **2,331 cars, 80 tours, 0 dropped, 0 forced turns**; on the west's roads 548: ring 315 (two bands), bridge 87 (at
  0.35), streets 66, avenues 56, links 13, the diagonal 10, dock roads 1. **0 car-box overlaps inside the ring's box
  over 120 s at 0.25 s steps.** Six other seeds: 2,305 .. 2,325 cars, 0 dropped and 0 forced every time; the planner
  needed 4, 5, 5, 1, 2, 2 lane pairings of its 8 (today's network alone with the same seeds: 2, 2, 3, 1, 2, 1; the west
  with no AI traffic on the diagonal: 3, 1, 4, 2, 4, 2: so a first pairing fails more often with a second city in, the
  diagonal or not). **With today's MaxCars 2,000 the west gets 217 cars on its ring and none anywhere else:** the cap
  has to rise to about 2,400 (`W.TrafficCap` is nil: the planning session's, after its gate).
- **The maps** (`75_map.lua` "dry" on `src\`): water 252 (204 in bands, 48 round the shore), sand 48, urban 1,
  NeonHarbor (-23500, -1800); MapData 45,416 -> 54,544 bytes; its own checks pass.

## The diagonal avenue
**The line:** from avenue 1 at (-25380, -468), half a block north of the grid's south-west corner, to avenue 8 at
(-21620, -2540), between streets 3 and 4; it climbs one street's gap per avenue's gap (28.86 degrees off the streets,
61.14 off the avenues). So every junction lies in the middle of a block: **148 from the nearest grid node on an avenue,
268 on a street** (asked: 90; asserted `layouts\west.lua:332, 341`), 306 .. 307 apart along it. Of the straight lines
from avenue 1's southmost block to avenue 8, only this family (27 to 30 degrees, ending between streets 3 and 4) keeps
90 from every grid node at every crossing; the others that do run level inside one row of blocks (`diag_search2.py`).
Its middle was taken. It is cut at the park: the south-west leg stops on avenue 4 at (-23769, -1355.8), the north-east
leg starts on avenue 6 at (-22694, -1948.2), both inside the park's span (asserted `:351-352`).

**Its 12 junctions:** 4 T's on avenues (its two ends, the park's two) and 8 four-way crossings of its own:

| node | at | roads | kind |
|---|---|---|---|
| MXWX_A1 | (-25380, -468) | avenue 1, `WDiag1E` | T (its south-west end) |
| MXWX_S10 | (-25111.4, -616) | `WDiag1E` + `WDiag2W`, `WSt10_1W`, `WSt10_1E` | crossing, 28.9 degrees |
| MXWX_A2 | (-24843, -763.9) | avenue 2, `WDiag2W`, `WDiag2E` | crossing, 61.1 |
| MXWX_S9 | (-24574.3, -912) | `WDiag2E` + `WDiag3W`, `WSt9_2W`, `WSt9_2E` | crossing, 28.9 |
| MXWX_A3 | (-24306, -1059.8) | avenue 3 (boulevard), `WDiag3W`, `WDiag3E` | crossing, 61.1 |
| MXWX_S8 | (-24037.1, -1208) | `WDiag3E` + `WDiag4W`, `WSt8_3W`, `WSt8_3E` | crossing, 28.9 |
| MXWX_A4 | (-23769, -1355.8) | avenue 4, `WDiag4W` | T (the park's west edge) |
| MXWX_A6 | (-22694, -1948.2) | avenue 6 (boulevard), `WDiag6E` | T (the park's east edge) |
| MXWX_S5 | (-22425.7, -2096) | `WDiag6E` + `WDiag7W`, `WSt5_6W`, `WSt5_6E` | crossing, 28.9 |
| MXWX_A7 | (-22157, -2244.1) | avenue 7, `WDiag7W`, `WDiag7E` | crossing, 61.1 |
| MXWX_S4 | (-21888.6, -2392) | `WDiag7E` + `WDiag8W`, `WSt4_7W`, `WSt4_7E` | crossing, 28.9 |
| MXWX_A8 | (-21620, -2540) | avenue 8, `WDiag8W` | T (its north-east end) |

**Can the road layer lay a skew crossing cleanly? Written City 2's way, no; with one more of its own options, yes.**
City 2's layout has no skew crossing to copy: its hexagon rings cross the spokes square, and its slanted boulevards
(`Radial1` ..) are bent to meet the Outer Avenue square on. Its way of writing a crossing (one road's chain through
with a junction box, the other cut into chains that end at the node, trimmed back with a stop line) does not carry
over as it stands: the layer cuts a deck square to its own line, so a deck trimmed clear of a road it meets at an
angle leaves a three-cornered hole of bare ground 0.6 under the road: 36 x 65 studs at each street end, 52 x 29 at
each end of the diagonal.

**How each is laid instead** (`layouts\west.lua:292-326`; nothing but options the layer has: `lowStart`, `trim0`,
`junctions`): the minor road's two decks START at the node, 0.05 lower (`lowStart`, as the Bayline starts under the
Coast highway and the Westway under the Coast's bend), pushed under the through deck just far enough that their square
end lies wholly under it (a stud deeper than needed). The road with room for the other's end runs through: **every
avenue over the diagonal, the diagonal over every street** (the diagonal's end would reach 46 across a 36 street). So
the avenues stay one chain each with one more junction, and the diagonal is cut into ten chains: each stretch between
two avenues is two chains that start under their avenues and meet end to end on the street between them.

| joint | through | the minor deck starts | minor: paint from / stop line (from the node) | through: box half / stop lines (from the node) |
|---|---|---|---|---|
| street (36) x diagonal, 28.9 degrees: S10, S9, S8, S5, S4 | the diagonal's two chains, end to end | the street's, 20.2 along, 0.10 lower | 86.5 / 89.0 | 84.5 / 88.5 |
| avenue (36) x diagonal, 61.1: A1, A2, A4, A7, A8 | the avenue | the diagonal's, 5.2 along, 0.05 lower | 34.9 / 37.4 | 39.6 / 43.6 |
| boulevard (52) x diagonal, 61.1: A3, A6 | the avenue | the diagonal's, 14.4 along, 0.05 lower | 44.0 / 46.5 | 44.0 / 48.0 |

Stop lines are square to their own road (the layer's), so each sits behind the whole skew box. The streets' pieces
start 0.05 lower again (`UNDER`, `:428, 436`): the diagonal's own decks over them are on their way up from under their
avenues, so with `lowStart` alone the two tops would be 0.02 apart at the far tip of the overlap.

**What the mirror finds at the 12 joints:** no road point on no deck (a 0.5-stud grid over each joint's footprint:
64,689 .. 103,705 points each); 30 overlaps of deck pieces, all a tucked start under its through deck, 83 .. 1,212
studs2, the two tops **0.043 .. 0.091 apart** everywhere on them (the game's rule: 0.04); no paint under or level with
another deck (241,786 sample points); none of the 344 stop lines touches another chain's deck; no lamp on a deck.
**What the planner does there** (offline): above: 0 dropped, 0 forced turns, 0 overlaps; the four ends are under the
stop rule, the eight crossings free (as the grid's own crossings of two streets).

**Not verified without Studio:** how it looks: the lip along the through deck's edge where the minor deck comes out
from under it (0.04 .. 0.09), whether an overlap's far tip flickers at a distance, the long box of a 29-degree
crossing (stop lines 89 from the node), AI cars turning 29 or 151 degrees.

**What I did NOT do for it, and why: no lights, signs or sidewalk breaks on the diagonal.** The contract asks lights
where a WIDE road is involved; the diagonal's 12 junctions have none, and their names carry no grid prefix (MXWX_), so
the kit builds nothing at them:
1. **Lights on its five street crossings break the planner:** tried offline with all 12 lit: 2 tours left empty
   ("signal at MXWX_S10"), 8 pairings used. `RoadNetwork.signalPhase` (`src\Shared\RoadNetwork.lua:2526`) gives an
   approach phase 0 when it lies within 45.6 degrees of the first neighbour's axis: at 28.9 both roads get one phase;
   and `Traffic.pullBack` (`src\Shared\Traffic.lua:383`) stops a car `half width + 9.5` from the node, which at 28.9
   degrees is inside the other road's lanes (they reach 86 along).
2. **Lights on its seven avenue joints work for the planner** (offline: 0 dropped, 3 pairings; 61.1 degrees keeps the
   phases apart) **but the kit would stand its poles wrong:** `..\city2\45_signals.lua:147` puts a pole
   `cross + 3.5` ahead and `side + 3.5` right of the node: by that rule 10 of the 24 poles there stand on a deck, and
   all 4 stop signs of its ends (`:198`). (The grid's own 104 poles and 20 stop signs: none on a deck.)
   To light them: (a) in `45_signals.lua:147` the corner is where this road's right edge line (+3.5) meets the far
   edge line (+3.5) of the road that crosses: `s = ((hb + 3.5) + (side + 3.5) * r:Dot(n)) / h:Dot(n)` along `h`, with
   `n` the crossing road's unit normal on its far side and `hb` its half width (at a square corner this is today's
   `cross + 3.5`); the same for the stop sign at `:198`; (b) the names then need the grid's prefix (rename MXWX_A<i> to
   MXW_XA<i> in `layouts\west.lua:334`) and a place in `W.Signals` (`:489-495`).
3. **Sidewalks:** `50_sidewalks.lua` as it stands lays the grid 270 parts (none on any deck of the grid, the park's
   T's and the links included) but 20 strips run across the diagonal (30 strip / chain overlaps, 20,410 studs2). The
   layout hands it the cuts: `W.Grids[1].diagonal.cuts` (20 rows: per grid line and side, the stretch its strip must
   leave out). Three lines after `50_sidewalks.lua:119` read them:
   ```lua
   for _, c in (if g.diagonal then g.diagonal.cuts else {}) do
       if c.ew == l.ew and math.abs(c.at - l.at) < EPS and c.side == s and c.lo >= l.lo and c.hi <= l.hi then table.insert(cuts, { c.lo, c.hi }) end
   end
   ```
   With them: 290 parts, none on a deck (`kit_mirror.py`). **Do not run `50_sidewalks.lua` on the west before that.**
   The diagonal gets no sidewalk of its own (the kit lays rectangles along x or z).

**If the tuck is not wanted, the best alternative:** keep the line and these chains, and add to the road layer one
chain option (a deck's first or last section cut along a given direction instead of square: in
`..\city2\40_roads.lua` after line 91, the end section's `r` and `m` set from that direction) so the minor decks end
flush along the through deck's edge. I did not change the layer (not my file).

## The bridge's profile (`layouts\west.lua:498-679`; south's rule and code)
Line: (-9400, 0) -> (-12000, 0) -> (-19500, -1800) -> (-21300, -1800), two bends of radius 600: 12,111.5 studs. It
leaves the mainland's shore 328.0 along and reaches the west land's shore 11,119.2 along (992.3 before the ring).
Knots (studs along, height), each change of grade eased over 60:

| along | y | at |
|---|---|---|
| 0 | 0 | (-9400, 0): MXWW_41 |
| 150 | 0 | (-9550, 0): the first piece's end |
| 1,575.0 | 57 | (-10975, 0) |
| 5,298.6 | 57 | (-14625, -630) |
| 5,723.6 | 40 | (-15038, -729): the middle of the crossing |
| 6,148.6 | 57 | (-15451, -828) |
| 9,544.2 | 57 | (-18753, -1621) |
| 10,969.2 | 0 | (-20158, -1800): 150 before the west shore |
| 12,111.5 | 0 | (-21300, -1800): MXWR_25 |

106 nodes on its line (30 .. 150 apart); steepest segment 0.0400 (asserted `:655-659`); the deck is 7.1 up over the
mainland's shore and at 0 over the west's. `WestwayBridgeStub0` (MXWW_41, MXWB_002, 003: no traffic, on the ground),
`WestwayBridge` (MXWB_003 .. 105: `density = 0.35`), `WestwayBridgeStub1` (MXWB_105, MXWR_25: no traffic). One dip, as
south's: a bridge three times as long could take more (more knots in `:623`); not asked, not done.

## `10_clear.lua`: the end-wall option
`W.EndWalls = { { "Roads", "MXMain", "WestwayStub1" } }` (`layouts\west.lua:678`): a list of road folders by their path
under Map (as a bed's `leaves`). `10_clear.lua:252-260` picks, in each, every part named "EndWall" with attribute
MXEnd (what `..\city2\40_roads.lua:292-301` lays for a chain's `endWall`); "dry" lists it as `end wall <path> at ...`,
"apply" moves it to `MXRemoved.<beds>` with the rest, "undo" puts it back. Its count has its own words in the summary
line only when the layout has the field (`:293-296`). It asserts the folder exists (the mainland's roads must stand).
The east's layout already uses the same field (`layouts\east.lua`, its `W.EndWalls`).

## Assumptions not checked without Studio (file:line)
- `layouts\west.lua:14`: the block goes right after `-- MX MAIN END`; `wasNote` is the note on today's WorldBounds
  line. Checked against `src\Shared\RoadNetwork.lua:2173` (the line "net-undo" would write stands there byte for byte);
  not checked: that Studio's script equals `src\` when it runs. The east's `wasNote` (`layouts\east.lua:18`) is what
  this layout's "net" writes.
- `:23` (`W.OldShore = math.huge`): `10_clear.lua`'s test for "past the shore" is then never true: it walks all of the
  one bed, which is given only to the mainland's shore (`:633, 637, 676`; the test: `10_clear.lua:171`).
- `:112-124`: the land's corners turned round (the contract lists them clockwise; `core` asserts the order); the
  mainland's shore is a copy of `layouts\main.lua:94-95`: if that land changes, `:121` must follow.
- `:129`: nothing stands west of x -11,008 (the contract's fact). "count" says how many tiles hold terrain: 0
  expected; one that does is kept as it is, not merged.
- `:141`: the avenues stand on whole studs (gaps 537, 537, 537, 538, 537, 537, 537) so `nodeName`'s `%d` gets
  integers. The other `%d`: `:87` (xs / zs, a link's and a dock road's ends: whole by `:30, 141, 142, 478`), `:262`,
  `:636`, `:432` (loop counts).
- `:203`: MXWW_41 is the Westway's last node at (-9400, 0, 0), last of chain WestwayStub1
  (`src\Shared\RoadNetwork.lua:2012, 2096`); the mainland's deck ends at that node at full width with its end wall a
  stud inside (`layouts\main.lua:269, 383`), so the bridge's first piece butts against it.
- `:228-260`: the ring's nodes: both ends of each straight side, every junction, at most 300 apart, and 6 points round
  each corner (7 chords of 157). South's CRing has 5 and leaves the sides' end points out (G1's quirk); here they are
  in. `closed`, `mouths`, `lampGaps` as south's chain (`:288`).
- `:321-326, 417, 436`: the skew joints rest on four readings of `..\city2\40_roads.lua`: `lowStart` lowers the
  chain's first point before `trim0` moves it along the (then sloping) first segment (`:70, 89`); a junction at point
  1 or at the last point is counted from the deck's own start / end and its bar off the deck is not painted
  (`:130-137, 216-221`); two chains ending at one node butt (each box 0.01 longer, as the pieces of one chain);
  `L.paintLine` paints on the topmost part under a stroke (`build\map\lib.lua:1287-1293`).
- `:428, 436`: a street piece's own first point is at y -0.05; its node keeps y 0 in the road data because the
  diagonal's chains come first (`:409-421`; `..\city2\60_world.lua:84-91` takes a node from the first chain that names
  it). `90_check.lua` "road" compares a deck with its own chain's points: within its 0.3.
- `:472-484`: a dock road's shore is found by halving `W.sdf` along its line; its end is the whole stud 60 or more
  short of it.
- `:604-679`: the bridge's first piece is a ground-level deck on the mainland (the layer caps the terrain under it);
  from 150 on it is `raised` and the mainland's grass stays under it (as under south's Halo Bridge on the old shore).
  `10_clear` "dry" prints the tallest terrain over the bed's line (`W.TallestInBeds`): by `layouts\main.lua`'s height
  rule the ground from the Westway's end to the shore is level to about 0.1.
- `:718-740`: the materials Grass, Sand, Ground, Pavement are in the tile writer's table (`..\city2\20_terrain.lua:27`).
- `:746-754`: no old wall to open (`W.OldWalls` with empty lists: `70_border.lua:57` and `10_clear.lua:156` loop over
  nothing).
- `:809-812`: `W.Grids[1]` in the mainland's shape (`axis = "z"`, `runs` = 9 avenue lines, `crosses` = 14 street lines:
  a line the park cuts is two); `park` has named fields like `paved`; `diagonal` is new (nobody reads it yet).
- `:841-853`: `W.Map`: `overBounds` as the mainland's (the only form `75_map.lua` takes from a region that is not
  south). See "the maps" below.
- `10_clear.lua:252-260`: the end wall is a direct child of `Map.Roads.MXMain.WestwayStub1` (the layer parents it to
  the chain's folder).
- AI traffic: everything above is the offline harness; Studio's Random, and so its pairings and car counts, differ.
- Not verified at all: anything in Studio.

## Order to run (runner: `_G.MX_MAIN = true`, `_G.MX_REGION = "west"`, then `common.lua`, `C.run(file, mode)`)
1. `20_terrain.lua` "count" (expect 3,975 tiles: sea 2,801, shaped 1,174; 0 hold terrain) -> "apply" (poll
   `_G.MX_Terrain`).
2. `10_clear.lua` "dry" (expect one `end wall ...MXMain.WestwayStub1.EndWall`, 0 trees and lamps, 0 barrier pieces,
   the bed `WestwayBridge`'s tallest terrain) -> "apply".
3. `40_roads.lua` "dry" -> "apply" (poll `_G.MX_Roads`): 116 chains into `Map.Roads.MXWest`.
4. `60_world.lua` "dry" -> "net" -> "slip" (18 rows between `-- MX WEST SLIP` lines); RoadNetwork read back to
   `src\`; then `build\map\sliproads.lua` (47 sides).
5. `70_border.lua` "dry" (expect 74 pieces standing already, 22 of another region off the line, 0 old pieces) ->
   "apply".
6. `90_check.lua` "road", "net", "traffic", "border", "count"; `tools\terrain_over_roads.lua`; the traffic gate, then
   the cap.
7. The kit: `45_signals.lua` (expect grid NH: 104 poles at 27 junctions, 20 stop signs); `50_sidewalks.lua` only after
   it reads the cuts; `75_map.lua`; the breakables pass; `80_ridewalls.lua`.

Undo, backwards: `70_border` "undo" (the mainland's 22 pieces come back), slip roads reverted + `60_world`
"slip-undo", "net-undo", `40_roads` "undo", `10_clear` "undo" (the end wall back), `20_terrain` "undo".
**Between regions:**
- The mainland's or south's "net" / "net-undo" rewrites the WorldBounds line: run the west's "net" again after it.
- The mainland's `70_border` "apply" after the west's would take the west's pieces off as another region's and close
  its own west run again: do not run it while the west's border stands. The east's line holds the west's.
- The mainland's `40_roads` "apply" lays the Westway's end wall again (`layouts\main.lua:383` still asks for it): run
  the west's `10_clear` "undo" before it and "apply" after it, or drop `endWall = true` there once the bridge stands.
- **The maps:** `75_map.lua` keeps one note for a region with `overBounds` (`--[[MXM bounds: under them ...]]`, lines
  388, 442-447). West "apply" (and again: the same text) is right: the line becomes
  `bounds = { -29612, -10312, 15412, 10712 }` with the mainland's note under it. But west **"undo" leaves
  `bounds = { -2300, -1550, 15412, 10712 }`**: south's numbers, the mainland's box gone (MapData 45,416 -> 45,359
  bytes instead of back to 45,416; MinimapPOI and MapRoadNames come back byte for byte). So after the west's map
  "undo" run the mainland's `75_map.lua` "apply" again; the same the other way round. A note per region (its own
  marks in the note's name) would cure it: `75_map.lua` is not mine.

## Asked for and not done, or done differently, plainly
- **Dock roads at z -2,760, -1,208 and -840, not -3,000, -1,200 and -500.** The ring's east side is straight only
  from z -2,900 to -700, and a junction needs 140 of straight ring on both sides for its 110-stud lanes (RoadNetwork
  caps a lane to 80 % of its edge less 2). Each stands at the nearest place that takes its lanes whole; the middle
  one shares street 8's node (two junctions 8 apart leave no room for either's lanes). They are straight, 60 or more
  short of the shore, dead ends.
- **No lights on the diagonal's junctions** (above): 27, not 39.
- **The skew joints are not City 2's plain way** (above): the tuck.
- **Links:** "every second other avenue" read as the 1st and 3rd of the avenues that can take one (2, 4, 5, 7): 2 and
  5, with the boulevards 3 and 6; streets 4, 6, 8. Avenues 4 and 7 north / south and streets 3, 5, 7, 9 west / east
  could take one too; avenues 1, 8 and streets 1, 2, 10, 11 lie in the ring's corners.
- **The level ground** reaches 250 off the ring road's outer edge (283 off its line). **The apron** is Pavement to the
  waterline (no sand strip on it); its west edge follows the ring. Its hills fade out toward the shore as the
  mainland's do.
- **Names I chose:** tag `NH` (folders `SignalsNH`, `StopSignsNH`, `SidewalksNH`), node prefixes `MXWX_` (the
  diagonal's junctions) and `MXWD_` (dock roads' ends), the bridge's nodes with three digits. The ring road has no
  name on the maps (a row in `W.Map.roads` gives it one); the bridge draws as "Westway".
- **The maps** draw the whole grid box as paving: the park is not told apart (`W.Grids[1].park` is there for it), the
  docks' apron and its dock roads' ground are not drawn.
- **Dock roads have no sidewalks** (they are not in `W.Grids`); a second grid entry in the mainland's towns' shape
  (`axis = "x"`, three runs with `join`) would give them some.
- **The mirror** is the real layout run in a Luau VM plus a Python mirror of the road layer, not a Python copy of the
  layout.
- Nothing for the underground level (every road is at y 0; nothing reserved, nothing in its way), no piers.
- Not verified at all: anything in Studio.
