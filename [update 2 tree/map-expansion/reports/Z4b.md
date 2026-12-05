# Z4b: Summit City's ridge flank re-laid as terraces, "Highstep" (contract Zb / Z4b, 2026-11-23)

Files only. Nothing has been run in any Studio. The plan pictures first: `reports\Z4b_plan.png` (today beside the
re-laid district, one scale: standing in grey, new in colour) and `reports\Z4b_plan_big.png` (the district alone at
twice the scale: street classes, the terrace walls, every footprint, Bell Square). Every name, number and choice here
is mine (the subagent's), not the user's. The coordinator's two rules of 2026-11-23 (buildings at their own scale;
highways of four 15-wide lanes) are in: section 2 "Buildings" and section 6.

## 1. The district and why

**The west flank grid's east column and the ridge's west flank behind it**: x 15,760 (avenue 2, which stays) to 17,300
(the crest road, which stays); z -1,380 .. 1,780 in the column, -1,612 .. 1,924 on the flank (to the benches of the two
U-turns; the ring road's deck stays 60+ further out). Outline: `z4b_design.POLY` = `W.Z4b.ground.poly`.

- **A quarter of the city, contiguous, at a grid edge** (`tools\z4b_check.py` J, on the built layout): Summit City has
  32 grid blocks (the west grid EW and the east grid EE, 2 x 8 each) and 7 blocks on the ridge between them. Highstep
  takes the west grid's whole east column (8 of 32 grid blocks, 25 %) and the 2 ridge blocks of its west flank: **10 of
  39 (26 %)**, one piece, at the west grid's east edge where the ridge rises. (The 38 scraps of land between the grids'
  outer streets and the ring are no grid blocks; none is taken.)
- **Why here:** it is the one place the idea fits. Today the flank is bare ground rising 0 .. 90 over 1,100 studs,
  crossed by three straight streets at 12.3 %, and the column beside it is the plainest part of the grid. Terraces turn
  the city's one hill into its own quarter.
- **Fixed things: all outside, or kept.** The bank `summit` (15611.5, 160), `summit1` (15350, 522.5), `summit2` (18430,
  509), ELKE (18424, -400), the crest road (HIGH PASS), the switchback (HAIRPINS), the ring's cutting (SNOWDRIFT), the
  ring and every rural join (MXER_19 / 126 / 30 / 34) lie outside the outline. **BRAM (15784, 400) is inside, on avenue
  2's east sidewalk: that strip stays as it stands** (the seam's kept strips: avenue 2's east one and the inner ones of
  streets 1, 2, 5, 8, 9; `W.Z4b.keep`), with nothing new within 25 of him and avenue 2's deck 6 away.
- **No junction with a highway is added or changed** (for the open-mouth fix at highway junctions): the ring and all
  its links (EWLinkN, EWLink3 / 5 / 7, the Eastway's landing) are outside and unchanged; the nearest, EWLinkN's at the
  ring, is 320 north of the outline. That fix can run before or after Highstep.

## 2. What the plan is (`tools\z4b_design.py` holds every number)

- **THE STEPS.** The flank becomes four levels: Foot Road at 0, the LOWER TERRACE at 30, the UPPER TERRACE at 60, the
  crest at 90. Between them three risers: each a sharp 8-wide step of the ground inside a **stone retaining wall** (16
  thick, 33.2 high: 2.2 under the lower shelf to 1 over the upper, Slate, solid; a pier 19 square at every joint and
  free end: no gap a wheel finds), and where a road climbs through, the step opens into a smooth 260-wide slope. Beyond
  the two U-turns the steps fade into the ridge's own slope. The ground is the layout's own: `W.height` inside the
  outline adds `W.Z4b.base` (the three risers) to the east's own beds and benches (`tools\z4b_layout.py`: one marked
  edit in W.height, one in WHERE A DECK IS: a chain's own bench width).
- **CONTOUR STREETS** (36, level, each its shelf's street): **Foot Road** (laid again where avenue 3 ran, 3,212 long,
  bowing west 30 / 70 / 100 / 40 between its corners and the stairs), the **Lower Terrace** (two chains, bowing west
  120 and 132 between the stairs), the **Upper Terrace** (64 and 92). The bows are the hillside's spurs: chords 44 at
  most (44.001 with the points' rounding); 67 % of the new streets' length runs more than 5 degrees off the grid's two
  directions.
- **THE BENDS:** at each end the two terraces meet in a climbing U-turn, the **North Bend** and the **South Bend** (36,
  6.3 % / 6.5 %).
- **SWITCHBACKS** (28: 24 + 4 for the hairpins): the **Goat Steps** and the **Bell Steps** climb from Foot Road to the
  Lower Terrace, each a Z with one hairpin (6.3 % / 6.1 %), split at a level landing. (The Bell Steps' first stub is 70,
  so their first leg climbs 50+ off Foot Road's east sidewalk where Foot Road bows back east.)
- **LANES between chalet rows** (24): on each terrace's uphill shelf a loop off the terrace with chalets on both sides:
  **Sledge Lane**, **Lantern Lane** (lower), **Larch Lane**, **Woodpile Lane** (upper).
- **THE LOWER TOWN** (the column): its four cross streets go on from the grid's streets 3, 4, 6, 7 and bend down into
  Foot Road: **Mill Row, Dairy Row, Tannery Row, Brewery Row** (36; up to 44 degrees off the grid).
- **THE STAIRS:** the three streets over the ridge (North Stair EOver1, **Grand Stair EOver2 = the spine, 52**, South
  Stair EOver3) are **laid again whole**: their west half climbs in three ramps (the steepest 10.4 / 10.5 / 10.3 %, was
  12.3 %) with a level crossing of each terrace; their **east half keeps every node**, and the west half's deck is
  exactly as long as before (the upper level stretch grown by 2.85 / 2.73 / 2.98; the arc to the crest 1,086.410890 =
  built), so every deck piece, lamp and dash east of the crest is laid where it stands (section 5).
- **THE HIERARCHY:** the spine 52 (the Grand Stair: the boulevard's line over the ridge), streets 36 (11 new chains and
  the North / South Stairs), switchbacks 28 (4 chains), lanes 24 (8 chains).
- **BELL SQUARE (furnished):** on the Lower Terrace's uphill shelf between its bow and Lantern Lane, 184 x 210, granite,
  where the Bell Steps arrive across the terrace. Its landmark of parts, the **bell tower** (74 tall: stone shaft,
  cornice, an open belfry on four posts with its bell, a pyramid roof of four corner wedges, a clock, a door); the
  **fountain** in its middle (16561, 795): an octagonal stone basin, its water, a column with a bronze **ibex** on it
  (column and ibex one crashable unit); 8 benches round the fountain, 4 lamps, 4 market stalls (an umbrella and a
  table each), 5 planters, a big pine; the **town hall** (north) and the **inn** (south) face each other across it.
- **BLOCKS:** 24 (the land between streets, sidewalks and walls; `tools\z4b_check.py` I lists each with its uses):
  46,000 .. 482,000 sq, 381 .. 1,146 long, 53 .. 434 deep; **no two neighbours of one shape** (length, mean depth and bow
  within 8 and area within 8 %: 0 pairs); every block deeper than one building has a court, car park, yard, garden,
  square, market or lookout (0 without). Uses: 6 courts, 7 car parks (48 painted bays), 7 gardens (fenced, pines, a
  bench), 3 yards (a barn, woodpiles, crates), 2 lookouts (benches on the wall's edge), groves, the market, the square.
- **L / U / PAIR GROUPS: 7:** U courts on Foot Road (S0a), Sledge Lane (U1a), Woodpile Lane (U2b) and in the lower town
  (C1), an L on the crest road (R3b), a pair round a court on Tannery Row (C6), and the hall and the inn across Bell
  Square.
- **BUILDINGS: 384 + the bell tower, every one at its own scale** (the coordinator's rule of 2026-11-23), each turned to
  its own street: **344 chalets of parts** (a stone ground storey 11 high, one or two dark timber storeys of 10, a
  snow-white gable roof facing the street, a balcony across the gable, a door 5 x 8, windows, a chimney: 10 .. 12
  parts, 30 .. 49 tall; 6 of them two-storey town houses where no catalogue design fits a lower-town lot, and the lower
  town's two court groups), the hall, the inn, 3 barns (door 14 x 15), and in the lower town **35 catalogue designs**
  (57_fill's Pack at **x0.62 .. x0.70**: 77 .. 177 across, 50 .. 117 tall, doors 6.2 .. 7.5, in Summit's colours, no
  light). No Pack under x0.62, no Prefab (none used), no door under 6.2: `z4b_check.py` E and the builder's "check" fail
  any. Every building stands level on its shelf (0 of 384 on ground not level within 0.75).
- **PINES, PROPS:** 311 pines (the game's Pine1 / Pine2: gardens, groves, courts, the square, the back land at 0.16),
  106 fences (built as panels of 12 at most: garden fences with gates; picket fences before every third chalet), 19
  benches, 15 crates, 9 woodpiles, 5 planters, 8 market stalls, 4 lamps: **every one a crashable unit** (Kind Fence /
  Crate / Bench / Umbrella / Lamp / Tree / Pole); none in a building, wall or pier, no pine on a sidewalk, by a fence
  or by another prop.
- **SIDEWALKS:** 605 pieces (1,594 parts): Foot Road's both sides, both terraces' both sides, the bends' straight parts,
  the rows, the crest road's west side; none on the lanes (chalets 7 back: front yards) or the switchbacks. Each piece
  0.8 over its street, 2 thick or down to 0.3 under the ground under it (5 pieces thicker, the most 2.48). Every corner
  closed by the band clipping (1 scrap of 16 sq studs left, between a kerb, a sidewalk's end and a wall).

## 3. What goes, and where it is kept for undo

`72_district_E.lua` "clear" moves to `ServerStorage.MXRemoved.DistrictE` (attribute MXParent; "undo" puts each back):
the road folders of the 5 chains that go (EWAv3, EWSt3_2, EWSt4_2, EWSt6_2, EWSt7_2) and of the 3 stairs (laid again
whole by "roads"), **76 fill buildings** (`FillEW`, 3,725 parts: toy-scale ones among them), **46 kerb pines**
(`PalmsEW`; the 32 on the kept strips stay), **11 roadside trees** (`Roadsideeast`), **20 sidewalk pieces**
(`SidewalksEW`; the 16 on the kept strips stay). (Counts from the place dump of 11-22 21:02Z,
`tools\z4b_data\place_east.json`: if the coordinator's re-scaling of FillEW has replaced buildings in the column since,
"dry" counts what stands; "clear" moves every building of any `Fill<tag>` folder whose middle stands inside the
outline, whatever its name.) "terrain" keeps every
256-stud tile of the ground it writes first (98 tiles, y -8 .. 104, `MXRemoved.DistrictE.Ground`, attribute Corner).
The east's signals and stop signs inside (SignalsEW / ER, StopSignsEW / ER) are 45_signals.lua's: it rebuilds them from
the new network.

## 4. The files

| file | what |
|---|---|
| `layouts\east_z4b.lua` | the east as built (SHA-256 FFCF2E3D...D176) + the block CONTRACT Z4b (W.Z4b) + 4 marked edits; switch `ZE.Traffic = true`, `ZE.Streets = 3` |
| `72_district_E.lua` | the builder: dry / clear / terrain / roads / apply / check / undo (region east) |
| `tools\z4b_data\east_z4b_traffic_B.lua`, `_C.lua` | the two fallbacks: the same layout with `ZE.Streets = 2` / `1` |
| `tools\z4b_design.py` | every number of the plan |
| `tools\z4b_gen.py` (+ `z4b_geom.py`, `z4b_paths.py`) | the roads, the stairs' tuned west halves, the junctions, the ground's risers -> `z4b_data\z4b_roads.json` |
| `tools\z4b_blocks.py` (+ `z4b_walks.py`) | sidewalks, walls, pavings, buildings, trees, props, the square -> `z4b_data\z4b_blocks.json` |
| `tools\z4b_layout.py` | writes the layout (and the variants) from the two JSON files |
| `tools\z4b_layout_dump.luau` | loads a layout in Lune, dumps chains, slips, signals and the ground (W.height) |
| `tools\z4b_check.py` | the offline checks A .. J (last run: `tools\z4b_check_last.txt`) |
| `tools\z4b_network.luau` | the road data on the real `Shared/RoadNetwork` (last run: `tools\z4b_network_run.log`) |
| `tools\z4b_roadlay.luau` | the stairs' east halves laid by the real road layer's arithmetic: as built |
| `tools\z4b_traffic.luau`, `z4b_traffic_table.py` | the game's own planner (`Traffic.build`) offline over 30 seeds (`z4b_data\traffic_*.txt`), and its table |
| `tools\z4b_builder_test.luau` | runs 72_district_E.lua's every mode on the real layout and a fake world (last run: `tools\z4b_builder_test_last.txt`) |
| `tools\z4b_compile.luau` | compiles the builder and the three layouts with Luau |
| `tools\z4b_plan.py`, `z4b_place_dump.py` | the two pictures; the place dump reader |

To make everything again: `z4b_gen.py` (needs `z4b_layout_dump.luau` of `layouts\east.lua`), `z4b_layout.py` (roads only),
the dump of that, `z4b_blocks.py`, `z4b_layout.py` (with the blocks; `3 nolights`, and `2` / `1` for the variants).

## 5. Every offline check, with its counts

**`tools\z4b_check.py` (RESULT: 0 failed):**
- **A. The layout against the built one:** 60 chains as built; 5 gone; the 3 stairs laid again whole, each with its 43
  east nodes and every option as built (west half 58 nodes, was 43); the other **52 chains unchanged point for point**
  with every option; slip rows unchanged (9); lit junctions 7 -> 7.
- **B. The new chains:** 23 chains, 17,476 studs (36: 11, 28: 4, 24: 8); the longest chord next to a bend 44.001; the
  switchbacks and bends at most 6.50 % (the contract: 8); every other new street level; the stairs' west halves at most
  10.42 / 10.52 / 10.27 % (built 12.26 %), level through both terrace crossings; the spine 52.
- **C. The decks and the ground** (W.height on its 4-stud grid, the voxels' columns "terrain" writes): 38,253 grid
  points under the district's decks, **0 within 0.55 of a deck's top** (the highest 1.19 under); sidewalks: the ground
  through a slab's top at **0 of 3,025** points; **101 wall stretches, 115 piers: 202 stretch ends, 0 without a pier**;
  the ground 10 off each face between the wall's foot and its top at **303 of 303** samples (on the two shelves' own
  levels at 302; the other where the South Bend's climbing bench meets a wall: 30.8 / 59.8, inside the wall's 33.2).
- **D. The fixed things:** the bank 201 from the nearest new thing, summit1 444, summit2 1,164, BRAM 25, ELKE 1,158,
  HIGH PASS's zone 33.5 (all but BRAM outside the outline); BRAM's strip kept, no new piece over it; the ring (with the
  rural joins), the crest road, the switchback, avenue 2 and streets 1, 2, 5, 8, 9 unchanged point for point; the
  nearest new thing 61 from the ring's deck edge; kerb pines outside 250 (never moved).
- **E. The buildings:** 384; closer than 8 to another 0; within 8 of a deck 0; on a sidewalk 0; on ground not level 0;
  within 3 of a wall 0; heights 30 .. 117; **the scale rule: 35 Pack designs at x0.62 .. x0.70, under x0.62: 0; Prefabs
  0; doors under 6.2: 0** (6 town houses of parts where no design fits); 6 court groups + the hall / inn pair.
- **F. Sidewalks and pavings:** 605 pieces (1,594 parts), on a deck (0.3) 0, overlapping (0.3) 0; 15 pavings on a deck
  0; 48 bays.
- **G. Parts and lights within 1,024** (today's place dump with the bank and the two stores added, less what goes, plus
  what the builder and the road layer lay, each thing at its real part count): **the most anywhere in Summit City 8,706
  parts at (16300, 100), 122 lights at (16100, 600)** (the budget: 12,500 and 165); at Highstep's middle 8,278 / 111.
- **H. Props and trees:** every kind crashable; trees planned off the ground 0; **props, trees and the square's
  structures on or within 0.5 of a deck: 0**; the square's furniture off its paving: 0; props or pines in a building,
  wall or pier: 0; pines on (or within 1 of) a sidewalk, within 2 of a fence's line or 2.5 of another prop: 0.
- **I. Blocks:** 24, 0 neighbours of one shape, 0 deep blocks with nothing in them (section 2).
- **J. The share of the city:** 10 of 39 (26 %); 8 of 32 grid blocks (25 %).

**`tools\z4b_network.luau`** (the real `Shared/RoadNetwork` as `src` has it now, 2026-11-22 23:36, four 15-wide
highway lanes; the MX EAST block written from the layout exactly as 60_world "net" / "slip" write it; RESULT: 0
failed): the writer reproduces src's MX EAST block from the built layout (0 lines differ but a last digit); slip rows
the same; **nodes 5,209 standing: 121 go (all inside the outline), 0 move, 714 new; edges 5,534 standing: 5,402
unchanged, 132 go** (the stairs' west halves 3 x 40, EWAv3 8, the four streets 1 each); lit junctions 95 -> 95;
**10,808 standing approaches: 0 changed outside the district, 0 on the seam**; the district's 20 junctions: 12 stop,
0 signal, 56 go on (the six terrace crossings go on both ways); slip sides 79 -> 79; every chain's nodes in the network;
every new chain's ends reached from Downtown and back; **Streets 3: 383 new traffic edges, each continued at both ends,
the shortest 8.00** (Streets 2: 319; Streets 1: 253; the same).

**`tools\z4b_roadlay.luau`** (the real road layer's arithmetic in Roblox's 32-bit floats): the three stairs' east halves
laid from the new layout against the built one: every deck piece 0.00000 apart, every lamp within 0.002, every lane
dash where it was (the west half's trimmed arc length = built to 1e-6). Run on the final layout
(`tools\z4b_roadlay_last.txt`): North / Grand / South Stair each: the arc at the crest 1,086.4109 built and re-laid
(diff at most 0.00003 in 32-bit floats), the whole 2,172.8218 both; every node from the crest on the same; 42 deck
pieces east of it, the worst corner 0.00000 apart; 8 of 8 lamps, the worst foot 0.00195 apart.

**`tools\z4b_builder_test.luau`** (72_district_E.lua run offline, every mode in order, on the real layout and a fake
world: Lune's real Vector3 / CFrame, stand-in instances, terrain voxels in memory, rays on the layout's ground):
**every mode ran to its end with no error (RESULT: 0 modes failed)**: "dry" (8 road folders; the fill, pines, trees and
sidewalk pieces inside; the kept strips' pieces and pines left; "other things" listed), "clear" (each moved to the
record), "dry" again (nothing left to move), "terrain" (330,000 columns in 98 tiles, each tile kept first; columns
outside the outline written back as read), "roads" (26 chains, the old folders refused while they stand), "apply"
(walls and piers 216 parts, sidewalks 1,594 parts, pavings 44, 48 bays, 384 buildings: 349 of parts and 35
catalogue with their lights taken out, 311 pines, 392 fence panels, 60 other props with 4 lamps), "check" (26 of 26
chains; the stairs' east halves part for part; 0 of 6,830 pieces on a deck; 0 of 1,744 terrain samples over a deck;
606 of 606 wall rays between foot and top; 772 prop and tree units, 0 not crashable, 0 over by 0.3, 0 into by 0.6;
BRAM's sidewalk under him; 0 lights in the buildings; the scale rule 0 under, 0 low doors; **RESULT: 0 things to look
at**), "undo" (every folder "clear" emptied back as it was, the 98 tiles pasted back). Along the way it found four
things the other checks then learnt to look for, all fixed: the square's furniture was centred on the mean of its
corners (the stalls stood on the terrace's deck: now its area centroid), a garden's pines drew x and z apart (now one
draw along and one across), a market stall stood in a catalogue building (now the stalls keep their room), a yard's
last crate stood half off its paving.

**`tools\z4b_compile.luau`:** 72_district_E.lua, `layouts\east_z4b.lua` and both variants compile (0 of 4 fail).

## 6. AI traffic

Foot Road, the Lower Terrace and the Upper Terrace carry AI traffic behind the switch `W.Z4b.Traffic` (**default
true**) and `W.Z4b.Streets` (3 = Foot Road and both terraces; 2 = Foot Road and the Lower Terrace; 1 = Foot Road
alone); the three stairs carry it as built; the bends, switchbacks, lanes and rows do not. Every traffic edge in the
district is continued at both ends and none is shorter than 8 studs (the planner builds no lane under 4; the contract:
none under 6). **No new traffic lights** (`ZE.signals = {}`): the terraces cross the stairs on the level and the
network's own rule (`RoadNetwork.approachControl`) lets both go on; 45_signals stands the district's stop signs (its
grid ET) where a lane, switchback or row meets its street.

**The planner's odds** (`tools\z4b_traffic.luau`: the game's own `Traffic.build` and RoadNetwork from `src` as they
stand since 2026-11-22 23:36 (the four 15-wide highway lanes: re-read, nothing copied), in Lune with the harness's
stand-in Random, 30 seeds each; a seed's numbers are not Studio's, the share over 30 seeds is the measure; "every tour"
= 0 dropped and 0 forced; `python -I tools\z4b_traffic_table.py`):

| network | seeds | every tour | every tour within 3 attempts | cars (least .. most, mean) | mean CPU s | seeds that dropped a tour |
|---|---|---|---|---|---|---|
| **today's network** (src as it stands since 2026-11-22 23:36) | 30 | **22** | **12** | 2,472 .. 2,531, 2,503 | 147 | 0, 8, 11, 13, 14, 17, 18, 21 |
| **Highstep, Streets 3** (the default: `layouts\east_z4b.lua`) | 30 | **25** | **13** | 2,468 .. 2,534, 2,510 | 155 | 8, 13, 14, 15, 27 |
| variant B, Streets 2 (Foot Road and the Lower Terrace) | 30 | 29 | 21 | 2,483 .. 2,527, 2,507 | 71 | 12 |
| variant C, Streets 1 (Foot Road alone) | 30 | 30 | 21 | 2,478 .. 2,525, 2,505 | 104 | none |
| (superseded: today, src before 23:36) | 30 | 22 | 12 | 2,522 .. 2,597, 2,566 | 108 | the same 8 seeds |
| (superseded: Highstep with lights at the Grand Stair's two crossings, src before 23:36) | 30 | 19 | 12 | 2,549 .. 2,596, 2,572 | 167 | 11 seeds |

**The default schedules every tour more often than today's network (25 of 30 against 22) and within three attempts as
often (13 against 12); B and C far more often (29 and 30).** Today's drops are the east's own (turns at the ridge's
MXE_R_17270_200 / 18370_200, two of them elsewhere); the default's are at the Grand Stair: its start at Foot Road
(MXE_W_16200_200, lit as built), its terrace crossings (MXE_T_X12 / X22) and a tour round both terraces. The cars
(about 2,500) follow `src`: the four-lane highways of 23:36 took about 60 off every network alike. **If the gate in
the place drops a tour with the default, B is the first fallback.**

**Fallbacks:** `tools\z4b_data\east_z4b_traffic_B.lua` (Streets 2) and `_C.lua` (Streets 1): the same layout with
fewer streets carrying traffic (only the traffic flags differ: the same chains, decks, nodes and buildings). To swap:
copy one over `layouts\east.lua`, run 60_world "net" for the east, then the rural's "net" (trap 1), read RoadNetwork
back, run the gate again. Nothing built changes.

**Lights at the two Grand Stair crossings were tried and dropped** (variant A, MXE_T_X12 / X22 lit, on the src before
23:36): every tour in 19 of 30 seeds against today's 22 of 30 then (its drops were cars closing at the lit crossings).

## 7. Quests

- **No quest builder's "apply" has to run again.** Summit City's quest places are written by `67_quests_cities.lua`
  "apply" from things Highstep does not move: HIGH PASS from the crest road's box deck nearest its planned point (ECrestN:
  unchanged point for point), HAIRPINS from the switchback's decks (ESwitchback: unchanged), SNOWDRIFT from the ring's
  box decks in the cutting (ERing: unchanged; the lights at z -1,686 .. -1,714; the district's ground ends at z -1,612
  and fades into the ridge's own from -1,450), LONG HAUL from BRAM's and NIKO's spots (unchanged). Its "check" must pass
  as it does today (run order 12).
- **Every point of `src\Shared\Missions\Places.lua` near Highstep** (16 in the box round it): one inside the outline,
  BRAM's spot (15784, 0.8, 400) on avenue 2's kept east strip; the HAIRPINS gates (x 17,324 .. 17,475), the HIGH PASS
  zone (17300, 97.4, -325.5: on the crest road, the outline's edge) and the SNOWDRIFT lights outside.
- **HIGH PASS's drive** (BRAM -> the crest road): avenue 2, the boulevard, the Grand Stair: the same length to the crest
  (its arc is tuned to the built one), gentler (10.5 % at most, was 12.3 %), across the two terraces on the level; its
  clock (from the straight-line distance) is unchanged.
- 66_quests_mx.lua: nothing in Summit City. The banks and stores: outside, untouched.

## 8. The contract's points, one by one

- Streets at an angle to the grid: 67 % of the new streets' length runs more than 5 degrees off the grid's two
  directions; the rows up to 44 degrees; the switchbacks and bends all round the compass.
- Bowing streets, chords 44 or less: Foot Road and both terraces bow 30 .. 132 between the stairs; the longest chord
  next to a bend 44.001 (points rounded to 0.001).
- Unequal blocks, no two neighbours alike: 24 blocks, 0 pairs of one shape.
- Hierarchy: the spine 52 (the Grand Stair), streets 36, switchbacks 28, lanes 24.
- Block interiors used: courts, car parks, gardens, yards, lookouts, groves, the market, the square (0 deep blocks bare).
- Buildings turned to their street: every footprint's front on its own street (the rows follow the bows piece by piece).
- One furnished square: Bell Square (landmark of parts: the bell tower; benches, lamps, the fountain and its ibex;
  every reachable prop crashable).
- At least six L / U / pair groups: 7.
- At least a quarter, contiguous, at a grid edge: 10 of 39 (26 %).
- AI traffic on by a default-true switch, the spine and three through streets, no edge under 6 (8.00 the shortest), two
  fallbacks: section 6.
- Quests: section 7. Traps: section 10. Yields: every long loop of the builder (moves every 25, the ground per tile, the
  roads per chain, walls and sidewalks every 40, pavings and buildings every 4, trees every 20, props every 25; the check
  every 1,500 parts, 8 chords, 20 walls, 400 props).
- Props on the ground the build wrote: every prop stands on `W.height` (the ground "terrain" wrote: never a ray at fresh
  terrain) or on its paving's top; fence panels follow the ground from end to end; the builder's "check" measures each
  (a panel at both ends and its middle) against 0.3 over / 0.6 into.
- No sidewalk slivers: the bands are clipped at every mouth and end (1 scrap of 16 sq studs).
- Buildings at their own scale (the rule of 2026-11-23): section 2.

## 9. Not 1:1 (the nearest things already in the game, and how Highstep differs)

- Halo City's terraced hill: hexagonal rings round a round hill; Highstep is one long hillside of contour streets behind
  stone walls, its streets bowing with the spurs, climbed by switchbacks and stairs.
- 68_rural_places' snow hamlets (scattered cottages on side roads): Highstep is a dense town of chalet rows on shelves
  with courts, a square and a lower town.
- ESwitchback (the east flank's switchback: one road with hairpins on open slope): the Goat / Bell Steps are short Z's
  between walled shelves, and the bends are U-turns joining two contour streets.
- Bowline (a turned, bowed grid on flat ground): Highstep has no grid on the flank at all: its streets follow heights.

## 10. Run order (planning session; region east: `_G.MX_MAIN = true`, `_G.MX_REGION = "east"`; under the lock)

0. Keep the built layout: copy `layouts\east.lua` to `pre\Z4b\layouts\east.lua` (SHA-256 FFCF2E3D...D176), then copy
   `layouts\east_z4b.lua` over `layouts\east.lua`.
1. `C.run("72_district_E.lua", "dry")`: road folders 8 (5 + the 3 stairs), the fill buildings inside (76 in the dump of
   11-22), kerb pines 46 (32 stay), roadside trees 11, sidewalk pieces 20 (16 stay); "other things standing inside" must
   be looked at (never moved); catalogue models missing: none expected.
2. `C.run("72_district_E.lua", "clear")` (yields every 25).
3. `C.run("72_district_E.lua", "terrain")` (keeps each tile first; 98 tiles of 256, one at a time, yielding).
4. `C.run("72_district_E.lua", "roads")`: 26 chains, each `C.run("40_roads.lua", "apply", <chain>)` waited for (the 23
   new, then EOver1 .. 3 whole). **Never 40_roads "undo"**: it removes all of MXEast.
5. `C.run("60_world.lua", "net")` for the east, then "slip" (the 9 rows as they stand; 0 changes expected); read
   RoadNetwork back. **TRAP 1, the east's answer: the RURAL region's "net" must follow** (`_G.MX_REGION = "rural"`,
   "net", read back, back to east): the east's "net" writes its own smaller world bounds, and the rural block's side
   roads join the east's ring at MXER_19 / 126 / 30 / 34.
6. `C.run("45_signals.lua", "apply")` for the east: the grids EW, EE, ER rebuilt from the new network and the new grid
   ET (`SignalsET` / `StopSignsET`): the district's stop signs.
7. `C.run("72_district_E.lua", "apply")`: read its report for NOT BUILT and FAILED lines.
8. `C.run("75_map.lua", "apply")` for the east (Highstep's 26 street names on the maps). **TRAP 2:** this is the east's
   own apply, the one every other region's must be followed by: nothing after it; if any region's 75_map "apply" runs
   later, the east's again.
9. Add `{ "MXBuildings", "DistrictE" }` to `80_ridewalls.lua`'s MORE list (the only shared-builder change asked for),
   then `C.run("80_ridewalls.lua", "apply")` (poll `_G.MX_RideWalls`).
10. `build\map\breakables.lua` (the pines, lamps, benches, umbrellas, the ibex's column; the single-part fences, crates,
    woodpiles, planters and stall tables are tagged by the builder and measured here).
11. `C.run("72_district_E.lua", "check")`: expect `RESULT: 0 things to look at` (26 of 26 chains laid; the stairs' east
    halves part for part as built; 0 on a deck; 0 terrain over a deck; the walls on their steps; props crashable and on
    the ground; BRAM; the bank and stores; buildings at their scale, doors 6.2+; the most within 1,024).
12. `C.run("67_quests_cities.lua", "check")` (no "apply": section 7).
13. The traffic gate: `tools\g1_traffic.lua` `run({ base = true })`; the coordinator's reading before: 2,567 cars, 88
    tours, 0 dropped, 0 forced, attempt 3 (on the src before the four-lane highways: compare with the gate's own reading
    of today's network on the current src). If a tour drops: variant B, then C (section 6).
14. Read back to `src\`: `Shared/RoadNetwork` (the MX EAST and MX RURAL blocks), `UI/MapRoadNames` (and `UI/MapData` if
    75_map wrote it); `verify_all`.

Never run `57_fill.lua`, `50_sidewalks.lua` or `58_roadside.lua` for the east again while Highstep stands (they would
lay the column's old pieces into it); the coordinator's re-scaling of `FillEW` must leave the district's outline alone
(after "clear" no fill building stands inside it).

## 11. Undo order

1. `C.run("72_district_E.lua", "undo")`: its folders and 45_signals' `SignalsET` / `StopSignsET` gone; the 23 new road
   folders gone, the 3 stairs' new folders gone (only when their old ones are kept); everything in MXRemoved.DistrictE
   put back where it stood (the old road folders as laid: nothing laid again); the ground tiles pasted back. Safe to run
   twice.
2. Copy `pre\Z4b\layouts\east.lua` back over `layouts\east.lua`.
3. `60_world` "net" and "slip" (east), **then the rural's "net" (trap 1)**; read back.
4. `45_signals` "apply" (east).
5. `75_map` "apply" (east); read back.
6. `80_ridewalls` "apply" (the DistrictE line may stay: its folder is gone); `breakables.lua`.
7. `67_quests_cities.lua` "check"; the traffic gate; read-backs; `verify_all`.

## 12. What cannot be checked offline

- The ground as Studio draws it: the 8-wide steps inside the walls (voxels of 4), the 260-wide slopes where roads climb,
  the fade beyond the bends; the road layer's own ground cap under the decks.
- The decks 40_roads lays on the stepped ground (its benches, the level crossings' boxes, the stop lines, the lamps), and
  the stairs' east halves in the place (72 "check" compares them part for part with the kept old folders).
- How the chalets look (the gable wedges, the snow roofs, the balconies), the bell tower's corner-wedge pyramid (its
  four wedges set as `+1 Dash Attack`'s proven pyramid), the ibex, the fountain's water; the catalogue designs on their
  shelves (kit.span / foundation).
- Ride walls on the chalets and the bell tower; breakables' measures of the props; the props' feet on the real terrain
  (72 "check" rays them).
- The planner in the place (Studio's Random); AI cars over the level crossings and the 10.5 % ramps; a player's car on
  the hairpins and the bends.
- The night look (the road layer's lamps and the square's 4); frame time on phones over 1,600 sidewalk parts and 349
  part-built houses.
- The fence panels' feet: offline each panel's two ends and middle against the exact sidewalks, pavings and ground (0
  out of 0.3 over / 0.6 into); in Studio the builder's "check" rays them (colliding parts and terrain only).

## 13. Choices I took

The column and the flank behind it (the one hill); four levels 0 / 30 / 60 / 90 (the stairs' arc length allows exactly
two level crossings); walls of solid stone parts with piers at every joint; bows 30 .. 132; two switchbacks, two bends,
four lanes; the stairs laid again whole with their east halves kept; the square on the lower terrace where the Bell
Steps arrive; chalets of parts on the terraces, the catalogue at x0.62+ only in the lower town (town houses of parts
where no design fits); snow roofs, Slate walls, Summit's colours; pines at 0.16 in the back land; no new traffic
lights; the Bell Steps' first stub 70; a car park inside the lower town's big block; back gardens on three deep shelves.
Names: Highstep and every street and place in it.

**Left out:** traffic lights at the terrace crossings (they lowered the planner's odds); AI traffic on the bends,
switchbacks, lanes and rows; parked cars; Prefabs (100 .. 225 parts each: the budget); a balcony on every storey;
moving water.
