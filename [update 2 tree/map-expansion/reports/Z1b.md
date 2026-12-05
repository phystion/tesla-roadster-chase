# Z1b: Neon Harbor's south-west re-laid as a turned, bowed district, "Bowline" (contract Z1b, 2026-11-23)

Files only. Nothing has been run in any Studio. The plan pictures come first: `reports\Z1b_plan.png` (today beside the
re-laid district, one scale) and `reports\Z1b_plan_big.png` (the district alone, twice the scale: widths, block kinds,
footprints). Every name, number and choice here is mine (the subagent's), not the user's.

## 1. The district and why

**The south-west of the grid: 21 of its blocks**, inside these SEAMS (standing streets that stay): avenue 1 (the grid's
west edge) from street 4 to 11, street 11 (its south edge) from avenue 1 to 5, avenue 5 up to street 8, street 8 to
avenue 4, avenue 4 up to street 7, street 7 to avenue 3, avenue 3 up to street 4, street 4 back to avenue 1.

- It is the part Broadway already cuts (its whole south-west leg, A1 .. A4), so the turned grid takes Broadway's own
  angle, 28.86 degrees, and Broadway becomes its spine.
- It sits at the grid's west and south edges: it meets the ring road on two sides through the links that stay (W4, W6,
  W8 on the west; S2, S3, S5 on the south) and Z1's west band (Mercer and Bleeker Courts, Ash Crescent).
- Everything fixed stays outside: the bank `neon` (east of avenue 3, its door on avenue 3's east sidewalk, which
  stands), `neon1` (north of street 4), `neon2` (east of avenue 5), OPAL (avenue 4, north of street 7), NIKO, the park
  and the Commons, the Harbor Line, both stunt pieces, the ring and all its slip sides.
- Avenue 1 and street 11 stay as seams (not re-laid): re-laying them would touch the ring's links, the rural joins and
  Z1's west band for no gain in the plan.

## 2. What the plan is

- **Broadway, the spine:** 52 wide, 4 lanes with a painted double-yellow median (the road kinds have no two
  carriageways), from its old node on avenue 1 (MXWX_A1) to its old node on avenue 4 (MXWX_A4), 200 on its old line at
  each end (both joints as built), between them four straights turning 18 / 12 / 12 / 12 / 18 degrees: a bow of 147 to
  the north-west over 1,874. Five chains WDiagT1 .. 5.
- **Six long streets parallel to it, each bowed** (36): Rigging Row, Linden Row, Mill Street, Cooper Street, Wharf
  Street, Quay Street, plus the short Net Street. Each leaves its seam junction due west on its old street's line, then
  bends onto the turned grid. Sideways drift over the length: Linden Row 216, Mill Street 193, Cooper Street 234, Quay
  Street 135, Rigging Row 124, Wharf Street 138, Net Street 132 (the contract: 100 .. 250). Chords 1.6 .. 43.8.
- **Cross streets square to them** (36): Chandler Avenue (Mercer Court's partner, down to link S3), Grove Avenue (avenue 2's
  partner to the five-way, then avenue 3's on to Quay Street), Pier Lane (avenue 4's), Tackle Street (link S2's, up to
  Broadway).
- **Lanes (24) between the small blocks in the middle:** Rope Lane in three staggered pieces, Tar Lane, Net Lane, and Ash
  Lane (Ash Crescent's south end swung into Broadway).
- **The seam:** every standing street that met the district goes on into it and bends (no dead end, no new dead end):
  street 5 into Linden Row, street 6 into Mill Street, street 7 into Cooper Street, street 8 into Wharf Street, street 9
  into Quay Street, street 10 into Net Street, avenue 2 into Grove Avenue, avenue 3 into Grove Avenue's south half,
  avenue 4 into Pier Lane, link W6 into Rigging Row, Bleeker Court into Linden Row, link W8 into Mill Street, Ash Crescent
  into Cooper Street and Ash Lane, Mercer Court into Chandler Avenue, link S2 into Tackle Street, link S3 into Chandler
  Avenue, Garden Court into Net Street, Broadway's NE half into its re-laid SW half. Each leg at a seam is square to the
  seam road on the old line, so each seam junction keeps the deck geometry, stop line and controls it was built with.
- **The FIVE-WAY** at avenue 3 / street 7 (MXW_m13906_m1504, lit): avenue 3 north, street 7 east, Cooper Street west,
  Grove Avenue south, Grove Avenue north-north-west.
- **The triangular square** in that five-way's acute wedge (Grove Avenue, Mill Street, avenue 3), across avenue 3 from
  the bank: granite paving and trees.
- **Blocks:** 29 (the 21 grid blocks become 29): 10 courts (buildings round a paved court), 3 yards (small paved courts),
  7 car parks (asphalt, 265 painted bays), 6 gardens (grass, at most two buildings), 2 pocket parks, 1 triangular square.
  Small blocks 193 .. 240 across in the middle with the lanes between them; courts 467 .. 898 long at the edges. No two
  neighbouring blocks of one shape (checked).
- **Buildings: 160**, from 57_fill's catalogue (the pack's eight lighter models, 0.3 .. 0.8; none of the kit's prefabs:
  the parts budget), each turned to the street it fronts: 34 set to a corner first, then the frontages; heights 24 .. 72
  (corner buildings on Broadway up to 112), against the rest of Neon Harbor's 74 .. 290: Bowline is the low quarter under
  the towers, its walls terracotta, sand and brick red (W.Z1b.look). 142 trees (the gardens', the parks', the square's,
  a few in the courts).
- **Sidewalks** round every block: 534 pieces (14 wide along Broadway, 12 along streets, 8 along lanes), laid in chords
  along the bows (one box and at most two right-angled wedges each).
- **Lights and signs:** 64 street lamps (40_roads' own rule: every 240 on Broadway, 300 elsewhere, none in a junction's
  box); the lit seam junctions keep their lights (45_signals for the west sets their poles to the new legs; the five-way
  gets five); stop signs by RoadNetwork's rule at the district's own junctions (17 approaches) and at the seam where
  the rule gives them (the west's 45_signals run).

## 3. What goes, and where it is kept for undo

| What | Count | Kept |
|---|---|---|
| Grid streets (WSt5_1 .. WSt10_4 inside the seams) | 20 chains | their road folders moved to `ServerStorage.MXRemoved.DistrictNH` by 72 "clear" |
| Broadway's SW stretches WDiag1E, 2W, 2E, 3W, 3E, 4W | 6 chains | same |
| Z1's V lane (Grove Lane) ZLaneVA, ZLaneVB | 2 chains | same (Map.Roads.MXWestZ's folders) |
| Avenues 2, 3, 4 south of the seam | 16 segments | their whole folders moved, the shorter chains laid again |
| Fill buildings inside the seams | 129 in the place before Z1 (8,254 parts, 23 lights; Z1 already took some, e.g. NH_097's 17 lights) | MXRemoved.DistrictNH |
| Kerb palms, roadside trees, sidewalk pieces inside | 143 palms, 96 sidewalk parts (before Z1) | same |
| Z1's things inside (its unlit building at NH_097) | listed by 72 "dry" | same |
| The ground before | one TerrainRegion of the district's box, y -8 .. 8 | MXRemoved.DistrictNH.Ground |
| Lit junctions that no longer stand | MXW_m14443_m1800, MXW_m13906_m1208, MXW_m13906_m912, MXW_m13906_m616 | W.Signals (the layout copy); the poles go with the west's 45_signals run |

Counts from the place dump of 11-22 (before Z1); 72 "dry" gives the real ones.

## 4. The files

- `layouts\west_z1b.lua` (268,029 bytes, SHA-256 A0A57E4F0E411383149E64BA8D164D3557F3C7DF05A673B4CAB514BFB80428FB): a
  copy of `layouts\west.lua` as built (106,576 bytes, written 11-22 23:29:20Z, SHA-256
  3B098A37FEFCC0E074E665725185F731F9E8F6D8364EDE894CE1F61DEB68B7F9; not edited) with the block "CONTRACT Z1b" before
  "WHERE A DECK IS" and three small edits: W.height's grass in the gardens, and Bowline's spots and road names added to
  the maps after Z1's. The switch is its line `local ZB = { Traffic = false }`. Written by `tools\z1b_layout.py`,
  never by hand.
- `72_district_NH.lua` (738 lines): "dry" / "clear" / "terrain" / "roads" / "apply" / "check" / "undo" (its header).
- `71_structure_NH.lua`: "clear" now yields after every sidewalk piece and every ring barrier piece (Z1 is built, so it
  only changes a later run).
- `tools\z1b_geom.py` (flat geometry, 40_roads' deck and box rules, the layout's joint rule), `z1b_gen.py` (the streets,
  junctions, chains), `z1b_blocks.py` (blocks, sidewalks, pavings, buildings, trees), `z1b_layout.py` (writes the copy),
  `z1b_plan.py` (the two pictures), `z1b_check.py` (sections A .. G), `z1b_network.luau` (the road data on the real
  RoadNetwork); `tools\z1b_data\` (the design data the layout was written from); `tools\z1b_check_last.txt`,
  `tools\z1b_network_last.txt` (the last runs).

To make it all again (from map-expansion; Lune is `+1 Jump Verity\world2-work\tools\lune.exe` on this PC):
```
lune run tools/z1_layout_dump.luau layouts/west.lua <dir>/west_new.json
python -I tools/z1b_gen.py <dir>/west_new.json <dir>
python -I tools/z1b_blocks.py <dir> tools/z1b_data/catalogue.json
python -I tools/z1b_layout.py <dir> <dir>/west_new.json
lune run tools/z1_layout_dump.luau layouts/west_z1b.lua <dir>/west_z1b.json
python -I tools/z1b_check.py <dir>/west_new.json <dir>/west_z1b.json <place.json> <dir> tools/z1b_data/catalogue.json
lune run tools/z1b_network.luau
python -I tools/z1b_plan.py <dir>/west_new.json <place.json> <dir> reports
```
(`place.json` = `tools\z1_place_dump.py` of the main place, as for Z1.)

## 5. Every offline check, with its counts

**The layout loads** (Lune, the layout's own asserts, among them its last check: no two decks overlap but round a node
both chains use): 157 chains, 20 slip rows, 23 lit junctions. Compiles (`tools\z1_compile.luau`): west_z1b.lua,
72_district_NH.lua, 71_structure_NH.lua: 0 failed.

**`tools\z1b_check.py`: RESULT 0 failed.**
- A, the layout against the built one: 140 chains as built; 28 gone; 3 cut exactly at the seam (WAv2 at street 4, 4 of
  12 nodes kept; WAv3 at street 7, 7 of 12; WAv4 at street 8, 9 of 12; each deck 18 past its last node, as each ended at
  street 11); 109 unchanged point for point with every option; 0 changed; 45 new. Slip rows unchanged (20). Lit
  junctions 27 -> 23. Z1 outside: 22 of its 24 chains unchanged (the V lane's two gone), the Harbor Line's profile,
  bents, slips and mouths, its 49 lots, 16 pavings, 5 landmarks unchanged; its swap list loses NH_097 (inside).
- B, the new chains: 45 chains, 654 points, 15,775 studs; chords 1.6 .. 43.8; widths 52 = Broadway only, 36 = 11
  streets, 24 = 4 lanes; every seam leg square to its seam road on its old line; the bows above; 38 give-way starts, each
  0.05 lower and tucked 4.75 .. 31.00 under the road it meets (junction box -0.25 .. 28.50), every first chord longer
  than its tuck; Broadway's five stretches each with a box deck.
- C, the decks: no overlap but at a shared node (the layout's own check); every new node at y 0: steps 0 .. 0.05.
- D, the fixed things: the nearest new thing to the bank's frame 62, to `neon1` 920, to `neon2` 48, to NIKO 1,653, to
  OPAL 466 (each stands on a standing sidewalk with its road standing); new things in the stunt pieces' boxes: 0 and 0;
  the ring road (with MXWR_11 / 41 / 59, the rural joins) and its 20 links: unchanged.
- E, buildings: 160; out of their lot 0; within 8 of a deck 0 (the nearest 8.8: a lane's 8 of sidewalk and 0.8 more);
  on a sidewalk piece 0; closer than 2.5 to another 0. Trees 142: on or within 5 of a deck, on a sidewalk or within 6
  of a building: 0.
- F, sidewalks and pavings: 534 pieces and 175 paving triangles, on a deck (0.3 of play): 0 and 0 (at shallow T's 18
  pieces were pulled back off the deck that covers the minor road's first chord, 8 slivers left out: small gaps at those
  corners); 29 blocks, neighbouring blocks of one shape 0.
- G, parts and lights within 1,024: what goes, 9,115 parts and 108 lights of the place (before Z1); what comes, decks
  1,719 parts (a box chord one part, any other four wedges), 64 lamps (256 parts, 64 lights), sidewalks 1,560, pavings
  350, buildings 5,086, trees 426, signs ~104. **Where Z1's build measured the most (-14200, -2200: 10,405 parts, 167
  lights): +1,024 parts, -29 lights: 11,429 parts, 138 lights.** The most anywhere by a bound (the place before Z1, less
  what Z1b takes, plus what it lays, plus Z1's additions near with none of Z1's removals): 12,406 parts at
  (-14208, -2220), 160 lights at (-14080, -2476). The budget: 12,500 and 165. (Today's 167 lights over the budget come
  down to 138.)

**`tools\z1b_network.luau`: RESULT 0 failed.** The writer reproduces src's MX WEST block from the built layout (0 lines
differ); slip rows: the built layout's = src's = the re-laid one's. Nodes: 4,646 standing, 17 go (all inside the
district), 0 moved, 581 new. Edges: 4,970 standing, 4,926 stay unchanged, 44 go, 42 of them with AI traffic. Lights:
RoadNetwork.Signals 99 -> 95 (the four that no longer stand). Standing approaches checked: 9,852; control changed: 0
(outside the district and at the seam). The district's own junction approaches: 17 stop, 52 go on. Slip sides: 79 and
79, changed 0. Every new chain's two ends reached from Downtown (D1) and back. With the switch on: 255 new traffic edges
on Broadway, Mill Street, Quay Street and Chandler Avenue, every one continued at both ends.

## 6. AI traffic

- **The switch:** `W.Z1b.Traffic` (west_z1b.lua's line `local ZB = { Traffic = false }`), default false: no AI car on
  the district's streets. True: Broadway (WDiagT1 .. 5), Mill Street (TL6: street 6 <-> link W8), Quay Street (TL9:
  street 9 <-> Chandler Avenue <-> link S3) and Chandler Avenue (TC1a .. f) carry street traffic; every one of their 255
  edges is continued by another traffic edge at both ends (no dead end); their junctions are crossings and T's at near
  right angles (tucks 4.75 .. 31); the five-way is lit.
- **The standing routes that lose roads** (the 42 traffic edges that go): avenue 2 from street 4 to street 11 (8 edges),
  avenue 3 from street 7 to 11 (5), avenue 4 from street 8 to 11 (3), Broadway's six SW stretches (6), streets 5 .. 10
  inside the seams (20). Every AI tour that ran on any of them is planned again: the planner matches lanes again with
  its shared random numbers, so tours elsewhere shift too.
- **The planner gate must show** (tools/g1_traffic.lua, perTour + compare, as for Z1): 0 dropped cars, 0 forced turns,
  the car count as before (2,565) or the cap's reason if fewer, no tour on a removed edge; with the switch on, the
  tours on the four main streets and still 0 dropped / 0 forced turns. Run it with the switch off first (the build),
  then on (one "net" each).

(After the build the switch was tried in Studio and two tours dropped; the follow-up that fixes it, with the switch ON
in `layouts\west_z1b.lua`: section 14.)

## 7. BROADWAY (quest) and the other quests

The quest finds its gates itself: one over the middle of each chain named WDiag* in Map.Roads.MXWest, over its longest
box deck. After the re-lay: the park's four (WDiag6E, 7W, 7E, 8W) and the new five = **9 gates (least 8)**. **No edit to
`67_quests_cities.lua`'s data is needed** (prefix "WDiag", way, over, ringRadius and least all hold). The new gates, by
the same rule (each stretch's middle box chord made its longest, the five 340 .. 379 apart), every one over a level box
deck (top 0.4):

| Stretch | Gate (x, z) | Its box deck |
|---|---|---|
| WDiagT1 | (-14703.0, -673.2) | 39.3 long |
| WDiagT2 | (-14418.9, -924.6) | 38.7 |
| WDiagT3 | (-14090.4, -1110.2) | 38.7 |
| WDiagT4 | (-13767.6, -1216.4) | 39.3 |
| WDiagT5 | (-13417.2, -1329.2) | 36.7 (55 from avenue 4's node) |

Its clock is computed from OPAL's tour of the gates at "apply" (`pace 48, slack 1.25`), and the gates' places are
written into `Shared/Missions/Places` then: **so `67_quests_cities.lua` "apply" must run again after the re-lay**
(the build met it: "check" failed 4 until it did; then 651 / 0, the clock 155 s, was 165). CARGO SPILL (dock roads),
MARKET RUN (NIKO -> OPAL) and LIGHTS OUT (the ring) touch nothing of the district.

## 8. Big USA City's eight points, for Bowline

1. **Two grids meeting at an angle:** yes, 28.86 degrees (Broadway's), meeting along the seam in bends, wedge and
   trapezoid blocks along avenue 3 and avenue 5, a five-way, a triangular square.
2. **Streets that bow:** yes, the long streets drift 124 .. 234, Broadway 147.
3. **Unequal blocks:** yes, from 3,000-square pocket parks and 193 .. 240 small blocks with lanes in the middle to
   courts up to 898 long at the edges.
4. **A visible hierarchy:** Broadway 52 (painted median, 14 sidewalks), streets 36, lanes 24 (8 sidewalks).
5. **A civic spine across the boulevard:** in part: the triangular square at the five-way, the central garden north of
   Broadway between Cooper Street and Grove Avenue, the pocket park at Broadway's west end.
6. **Levels:** not here (the plain is level; Z1's Harbor Line and podium give the city its levels).
7. **A rail corridor as an edge:** not here (none in Neon Harbor); the ring road edges the district through its links.
8. **Big odd footprints:** made of the catalogue's boxes only: L's at the corners, rings and U's of buildings round 10
   courts, pairs facing across yards. No part-built odd bodies in this pilot.

## 9. Not 1:1 (one line each)

- The turned grid: not Big USA's (its west half turned beside an upright east half): here the turn is Broadway's own
  and every old street bends into a partner across the seam.
- The bows: concentric, all to the north-west, each peaking a third from the east seam (so each leaves the seam on its
  old line), not Big USA's long east-west arcs.
- The five-way and its triangular square: at the seam corner facing the bank, not a copy of any square there.
- Not Jackpot City's Old Town: no angled streets ending in courts inside one block; the turned streets run through.
- The blocks' kinds (court, yard, car park, garden, square) are this city's, picked so no two neighbours are alike.
- Bowline's look: low terracotta and sand quarter under the towers, Neon Harbor's own catalogue.

## 10. Run order (planning session; region west: `_G.MX_MAIN = true`, `_G.MX_REGION = "west"`; under the lock)

0. Keep the built layout: copy `layouts\west.lua` to `pre\Z1b\layouts\west.lua` (SHA-256 3B098A37...), then copy
   `layouts\west_z1b.lua` over `layouts\west.lua`.
1. `C.run("72_district_NH.lua", "dry")`: road folders 31 (28 + the 3 avenues), the fill buildings, palms and sidewalk
   pieces inside, Z1's things inside; "other things standing inside" must be looked at (never moved).
2. `C.run("72_district_NH.lua", "clear")` (yields every 25 moves).
3. `C.run("72_district_NH.lua", "terrain")` (keeps the ground first; one tile of 256 at a time, yielding).
4. `C.run("72_district_NH.lua", "roads")`: 48 chains, each `C.run("40_roads.lua", "apply", <chain>)` waited for (or run
   them by hand: W.Z1b.chains, then WAv2, WAv3, WAv4). **Do NOT use 40_roads "undo"**: it removes all of MXWest.
5. `C.run("60_world.lua", "net")` for the west; read RoadNetwork back to `src\`. **TRAP 1: the region's "net" writes its
   own, smaller world bounds: run the rural region's "net" again right after** (`_G.MX_REGION = "rural"`), read back,
   back to west.
6. `C.run("60_world.lua", "slip")` (no change expected: the 20 rows as they stand). `build\map\sliproads.lua` is not
   needed (79 slip sides unchanged; a dry run to see 0 changes is enough).
7. `C.run("45_signals.lua", "apply")` for the west: SignalsNH / StopSignsNH rebuilt (23 lit junctions, the five-way's 5
   poles, the seam legs' stop signs).
8. `C.run("72_district_NH.lua", "apply")`: read its report for NOT BUILT and FAILED lines.
9. Add `{ "MXBuildings", "DistrictNH" }` to `80_ridewalls.lua`'s MORE list, then `C.run("80_ridewalls.lua", "apply")`.
10. `build\map\breakables.lua` (the trees).
11. `C.run("75_map.lua", "apply")` for the west (Bowline's road names). **TRAP 2: then the east's "apply" again**
    (`_G.MX_REGION = "east"`: the west's apply writes its own smaller bounds), read back.
11b. **`C.run("67_quests_cities.lua", "apply")` again** (the build found it: the quest BROADWAY's gates are written
    into `Shared/Missions/Places` at "apply", so until it runs again they stand on the old straight diagonal and its
    "check" fails 4); read Places back.
12. `C.run("72_district_NH.lua", "check")`: expect `RESULT: 0 things to look at`; `67_quests_cities.lua` "check"
    (BROADWAY: 9 gates; as built: 651 / 0).
13. The traffic planner gate (section 6), switch off; later, if wanted, the switch on, "net" again (and trap 1), the gate.
14. Read back the changed scripts to `src\` (RoadNetwork, UI/MapRoadNames) and pack.

**A builder step that does not yield freezes Studio's bridge for minutes:** every long loop of 72 yields (moves every
25, sidewalks every 40, pavings every 4, buildings every 4, trees every 20, the ground per tile, the roads per chain,
the check per chain); 71's "clear" now yields per sidewalk piece.

## 11. Undo order

1. `C.run("72_district_NH.lua", "undo")`: its folders, StopSignsNHT, the 45 new road folders and the 3 shorter avenues
   gone; everything in MXRemoved.DistrictNH put back where it stood (the old road folders as they were laid: nothing is
   laid again); the ground pasted back. Safe to run twice.
2. Copy `pre\Z1b\layouts\west.lua` back over `layouts\west.lua`.
3. `60_world` "net" (west), **then the rural's "net" again (trap 1)**; "slip" (no change); read back.
4. `45_signals` "apply" (west).
5. `75_map` "apply" (west), **then the east's "apply" again (trap 2)**; read back.
6. Take `{ "MXBuildings", "DistrictNH" }` out of 80_ridewalls' MORE, run it; `breakables.lua`.
7. `67_quests_cities.lua` "apply" again (BROADWAY's gates back on the old stretches in `Shared/Missions/Places`), then
   its "check"; read Places back.

## 12. What cannot be checked offline

- How the buildings stand on the ground (kit.span, foundations) and look in Bowline's colours; whether any catalogue
  model is missing in the place (72 "dry" counts them).
- The decks 40_roads lays (its box / wedge parts, painted lines, stop lines, lamp spots at the junctions), the five-way's
  look and its five poles (45_signals' corner rule on a five-legged junction), the stop signs' spots.
- The ground written by "terrain" (voxel edges at the beds), terrain over the new decks (72 "check" samples it).
- The parts and lights as they will be (the bound above; 72 "check" measures them).
- The traffic planner's tours and AI driving through the five-way; the quest BROADWAY played.
- The 8 sidewalk slivers left out at shallow T's (small gaps at those corners) and how the pulled-back pieces look.
- Frame time over the curved streets (more deck wedges than the grid's boxes).

## 13. Choices I took (the recommended ones)

The south-west district; Broadway's angle; Broadway as the re-laid spine with its old ends; avenue 1 and street 11 kept
as seams; the five-way at avenue 3 / street 7 and the square in its wedge; traffic switch off with Broadway, Mill
Street, Quay Street and Chandler Avenue ready for it; lamps every 240 / 300; the pack's models only (no kit prefabs);
grass by terrain (no parts); names: Bowline and its streets.

**Left out:** part-built L / U bodies, benches and a fountain in the square, parked cars, 8 sidewalk slivers; the kit
data the grid builders read (W.Grids: never run 50_sidewalks or 57_fill for the west again while Bowline stands, as for
Z1).

## 14. Follow-up (2026-11-23, after the build): AI traffic with the switch ON

**What the gate showed in Studio** (the coordinator's runs of `tools\g1_traffic.lua run({ base = true })`): before
Bowline 2,565 cars, 88 tours, 0 dropped, 0 forced turns, attempt 3; as built with the switch off 2,564 / 75 tours / 0
dropped / attempt 8 (24 s of CPU, 4 empty tours); with the switch on 2,567 / 86 / **2 dropped** / attempt 3: tour 77
(Quay Street's own 589-stud round trip: "turn at MXWT_L9_18 x16; turn at MXWT_L9_32 x3; closing at MXWT_L9_18") and
tour 85 (a Summit City route that fitted before: the shared random numbers shifted).

**Why tour 77 dropped.** The planner builds lanes only on traffic edges longer than 4 studs (Traffic.lua, its lanes:
`e.traffic and e.len > 4`). Two of Quay Street's chords were 1.63 (MXWT_J13 .. L9_32) and 2.69 (L9_18 .. MXWT_J14)
long, where a junction had been put into a chord next to its vertex. No lane on them: the lanes either side end there,
turn round at L9_18 and L9_32, and make a 589-stud round trip the scheduler cannot close. Chandler Avenue's south piece
had two more (3.47 and 3.47, a short fillet arc at C1_55 .. 57).

**What changed in `layouts\west_z1b.lua` (data only; written by `tools\z1b_traffic_fix.py` + `z1b_layout.py`):**
1. Quay Street (TL9): MXWT_L9_32 and MXWT_L9_18 moved to the middle of their chords (J13 .. L9_31, L9_19 .. J14):
   chords 22.1 and 22.5; its line itself does not move (0.000 studs).
2. Chandler Avenue south of Broadway (TC1f): MXWT_C1_56 taken out (one chord of 6.93 for the two of 3.47); the line
   moves 0.025 studs at most.
3. Which chains carry traffic: Broadway (WDiagT1 .. 5), Mill Street (TL6), Quay Street (TL9) and Chandler Avenue SOUTH
   of Broadway only (TC1f: Broadway <-> Quay Street <-> link S3). Its north part (TC1a .. e, across Mill Street to Mercer
   Court) carries none now: two fewer junctions where traffic crosses traffic.
4. **The switch is ON in the file** (`local ZB = { Traffic = true }`). Speeds, lanes and widths as built (Broadway 55,
   the streets 45).

No deck needs laying again: the moved vertices lie on the lines as laid (40_roads would lay the same deck in other
pieces). Every road that gives way where Quay Street or Chandler Avenue runs through still starts wholly under its deck
(Tar Lane, Grove Avenue, Net Lane and Pier Lane at Quay Street; Wharf Street and Quay Street at Chandler Avenue: each
tuck as built 1.0 inside the new limit). Signals and stop signs do not change (the controls are the network's shape, not
its traffic). SHA-256 of the file: D619CC038CD562B5329ABA4045B7FCEDCDB9541BDE6A414E26D6028458CF77F6 (267,893 bytes).

**Checks of the file (offline):** it loads in Lune with all its asserts (157 chains, 20 slip rows, 23 lit junctions);
`tools\z1b_check.py` RESULT 0 failed; `tools\z1b_network.luau` (now against the network and layout before Bowline,
the planning session's backups) RESULT 0 failed: 17 standing nodes gone (all inside), 0 moved, 4,926 standing edges
unchanged, 0 standing controls changed, 79 slip sides unchanged; switch on: 209 new traffic edges on Broadway, Mill
Street, Quay Street and Chandler Avenue's south piece, every one continued at both ends.

**The planner offline** (`tools\z1b_traffic.luau`: the game's own `Traffic.build` on the RoadNetwork this layout
writes, in Lune through `tools\z2_harness.luau`). Its `Random` is a stand-in (xorshift), not Roblox's, so one seed's
counts are not Studio's (the as-built network gave 2,556 cars / 86 tours / attempt 2 here where Studio gave 2,564 / 75
/ 8). So each network was planned over many seeds and the odds compared. All evidence: `tools\z1b_traffic_last.txt`.

| Network | Seeds | Every tour scheduled | Every tour within 3 attempts |
|---|---|---|---|
| Before Bowline | 30 | 23 | 11 |
| Built, switch off | 10 | 10 | 3 |
| Built, switch on | 10 | **0** (Quay Street's round trip drops in every one) | 0 |
| **A (delivered): fixed, Chandler south only** | 30 | **28** | **18** |
| B: fixed, Chandler all | 30 | 22 | 12 |
| C: fixed, Chandler all, Broadway 40 | 10 | 8 | 6 |
| fixed, Chandler south only, Broadway 40 | 10 | 7 | 6 |

0 forced turns in every run. A's two runs with a drop lost a route elsewhere (the park's Broadway end at avenue 8;
Summit City's ring at MXE_R_18370_200), the same kind the network before Bowline loses in 7 of its 30 (avenue 3's
diagonal node, Summit City's ring at MXE_R_17270_200, ...). **Cars in A** (each road's cars at any moment, by its share
of its tours): Broadway about 6 (1.2 .. 1.3 a stretch), 3.1 .. 3.5 per 1,000 studs: the same as Broadway's standing
stretches in the park (3.5) and twice the grid's streets; Mill Street about 2.3, Quay Street 2.0, Chandler Avenue's
south piece 1.3 (1.5 .. 1.8 per 1,000: like the grid's streets 1.7 .. 1.8, avenues 2.2). A slower Broadway (40) did not
add cars here.

**What the coordinator runs (region west, under the lock):**
1. Copy `layouts\west_z1b.lua` over `layouts\west.lua` (the switch is ON in it).
2. `C.run("60_world.lua", "net")` for the west, read RoadNetwork back; **trap 1: the rural's "net" again**, read back.
   ("slip", 45_signals, 40_roads, 72: nothing changes for them.)
3. The planner gate: `tools\g1_traffic.lua` `run({ base = true })`. It must show 0 dropped, 0 forced turns, attempt 3
   or less, cars on WDiagT1 .. 5, TL6, TL9, TC1f.
4. If Studio's own random numbers still give a drop or a later attempt (A does it in 2 of 30 / 12 of 30 seeds here):
   try `tools\z1b_data\west_z1b_traffic_B.lua`, then `west_z1b_traffic_C.lua` (each: copy over `layouts\west.lua`,
   step 2, the gate). Back to no traffic in the district: the switch line `false` in the delivered file (its fixes stay
   harmless), or `tools\z1b_data\west_z1b_built.lua` = the file as built.
5. Read back RoadNetwork to `src\`.
