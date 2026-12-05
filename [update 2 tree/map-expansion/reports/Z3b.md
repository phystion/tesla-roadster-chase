# Z3b: Coral Key's west re-laid as a shore fan, "Sea Fan" (contract Zb / Z3b, 2026-11-23), WITH ITS RELIEF (contract G1)

Files only. Nothing has been run in any Studio. **This is the revision for the relief rule** (`contracts\G1_relief_rule.md`,
the user's "roads with depth as in like not make every road flat. like make the city more complex"): the same district,
the same street plan, now on the ground of a shore rising to a dune ridge. The pictures come first:
`reports\Z3b_relief.png` (NEW: the plan coloured by height with contours, four street profiles with the under / over
crossing drawn, a section along Lagoon Way and the underpass at true scale with a car), `reports\Z3b_plan.png` (today
beside the re-laid district, one scale) and `reports\Z3b_plan_big.png` (the district alone, twice the scale: names,
widths, every junction's height, block kinds, footprints, the lagoon, the cutting's walls). Every name, number and choice
here is mine (the subagent's), not the user's. The flat version as delivered earlier today is kept whole in
`tools\z3b_data\flat\` (its layout `south_z3b_flat.lua`, SHA-256 60B177C4..., its data, checks and planner rows).

## 0. What changed from the flat design, and what stayed

**Changed (the relief):**
- Every new street has heights (the chains' points carry them; 40_roads lays the decks there): 0 .. 25. 58 % of the
  district's 13,306 studs of street is on a grade or a vertical curve; the streets span 25 studs.
- **Pearl Lane no longer meets Lagoon Way**: it passes over it on a level bridge at 25, Lagoon Way under it at 4 in a
  cutting between retaining walls (19.0 clear). The junction there is gone: 20 junctions became 19 (3 crossings, 16 T's),
  27 chains became 25 (the lane and the axis each one piece through the old crossing).
- The ground is the layout's own: `W.Z3b.grid` (every 4-stud voxel column of the district, packed into the layout),
  from `tools\z3b_ground.py`. The courts, yard and car parks are that ground, paved (terrain Cobblestone / Asphalt), so
  they slope with the land and cost no part (the flat design laid 56 part triangles at 0.6); the bays are painted on it.
- Buildings stand on PADS at their door's street level (84 now; the flat had 88: a few lots by the cutting, and
  fronts that would stand more than 2 off a climbing sidewalk, went); 68 of them on a foundation down to the ground.
- Sidewalks climb with their streets; 47 pieces are thicker than 2 (to 5.04: their lot falls away from them).
- New things: the cutting's 47 wall pieces and its 4 lamps, 6 run-out bars past the jump, 62 bridge walks' parapets
  (the lane's over the cutting with them).
- The square is RAISED (its plaza at 12, the crescent's crest); its east path is a ramp from avenue 3 (9.4 %).
- The three lagoon bridges are humped (Lagoon Way's to 10.5, Tarpon Way's to 6), Marlin Way's is a sharp crest (7.4).

**Stayed:** the plan (every street's line, width, angle; the blocks and their kinds; no two neighbours of one kind or
shape), the lagoon (its basin, water at the sea's level), the square's furniture, the lit junctions and their names
(the lights list: nothing moves), the slip rows, every standing node and edge (none moved, the joins level for 52),
link 14's stop at Beach Drive, the scale rule (Pack x0.62+, Prefab x0.9+), the highways' four lanes (untouched), the
budgets (11,362 parts and 133 lights at the most within 1,024; 12,500 and 165), the switch and variant B.

**Left flat, and why:** Beach Drive (0 all along: it is the shore road at the sea's level, it carries on the ring's five
links at their level (rule 5) and link 14's stop, and the lagoon's seaward bank is its side); avenue 3, the links and the
ring road (standing: rule 5); each junction's plateau (level by design: no deck meets another on a slope); the lagoon's
water; the verges toward the ring (they fall gently from the land to the ring at 0).

## 1. The district and why

**The grid's west third: 12 of Coral Key's 40 blocks (30 %), contiguous, at the grid's west edge**: between avenue 0
(x 5,020, the grid's west edge) and avenue 3 (x 6,478, the boulevard, which stays: the seam), streets 0 .. 4 (z 5,120 ..
6,980), with the verge from there out to the ring road. Its outline (the layout's `W.Z3b.seam`): avenue 3's middle line
on the east, 60 inside the ring road's middle line elsewhere, round the ring's two west corners.

- **No fixed thing stands inside.** The bank `coral` (its door at (7,329, 6,100)) is 878 from the nearest new thing, the
  store `coral1` 1,081, REEF 981, KAI 1,331, FINN 1,027; BEACH BALLS' 23 balls stand over the Strip east of avenue 3
  (548 away), ISLAND RECORD's 12 gates over the ring road (85), OVER THE TOP's zone on the Halo Bridge (2,641); both sea
  bridges' landings and the rural joins MXCR_60 / 62 / 26 / 28 are ring nodes that do not move; the four road stunt
  pieces on the ring's outer side have nothing new in their boxes; 57_fill's TAKEN lots of Coral Key are east of x 7,300.
- **It is the island's sea side:** the ring road and the shore curve round it on three sides, which is what a shore fan
  follows, and the land can rise from the shore inland; the Strip (street 2) runs into it from the east, so the fan's
  square stands where the Strip looks.

## 2. What the plan is

The fan's centre F = (6,428, 6,050): 50 west of avenue 3, on the Strip's line. Angles below are degrees from due west
round F, + north.

- **The spine, SEA FAN CRESCENT (52):** a half circle, radius 465 round F, from avenue 3 at street 1's old node
  (MXC_6478_5585) round to street 3's (MXC_6478_6515); 36 wide where it meets avenue 3, flaring to 52. 1,561 long.
- **CORAL CRESCENT (36):** radius 930, from avenue 3 at street 0's old node round to street 4's. 3,021 long.
- **PEARL LANE (24):** radius 700, between the two, from Ibis Way round to Egret Way. 1,393 long.
- **The short streets fan out toward the water, each at its own angle** (36 wide): inside IBIS WAY 62, PELICAN WAY 35,
  HERON WAY -29, EGRET WAY -52 and the axis LAGOON WAY 0; outside SANDPIPER WAY 40 (onto link 0's node), MARLIN WAY 20.0
  (over the lagoon, onto link 10's), LAGOON WAY (over the lagoon, on to link 12's), TARPON WAY -10.2 (over the lagoon,
  onto Beach Drive), PLOVER WAY -40 (onto link 1's). The two halves are not mirror images.
- **BEACH DRIVE (36):** on avenue 0's old line through the five links' inner nodes, its corners rounded with the ring
  road's, bowing 30 west between links 12 and 14, Tarpon Way's T at the bay's apex (4,990, 6,282.5). 2,596 long.
- **THE LAGOON (water by terrain):** a crescent basin round F between Coral Crescent and Beach Drive: its middle line the
  arc of radius 1,180, +-31 degrees, round caps; 150 across from bank top to bank top (sand banks from -0.2 at 75 from the
  middle line to -3 at 55, then down to its bed, -6). The land rises from its banks inland.
- **THREE BRIDGES**, each 150 from bank top to bank top, with 12-wide walks and parapets, three piers in a row near each
  bank (up to each deck's own underside), no lamp over the water.
- **SEA FAN SQUARE (raised, furnished):** a plaza (radius 74) at 12, a fountain with THE SEA FAN, a bandshell, five paths
  (four 12 wide from the crescent's sidewalks at 2.6 .. 1.1 %, one 16 wide up from avenue 3 at 9.4 %), 30 lamps and 40
  benches, palm avenues.
- **Junctions: 19** (3 crossings, 16 T's), 2 lit: Lagoon Way at the spine (MXC_5992_6050, 12) and at Coral Crescent
  (MXC_5506_6050, 4): they carry the names of the Strip's two lit crossings that go, so no light changes its timing.
- **Blocks: 17, plus 4 verges**: 3 courts, 2 garden courts, a terrace, a yard, 2 car parks, a garden, 2 lagoon parks, a
  waterfront, a lido, a hotel row, a resort, the square. 39,509 .. 367,099 square studs of kerb. No two neighbours of
  one kind or one shape (45 pairs; the closest, the verges either side of link 12, 6.2 % apart in area).
- **Buildings: 84, every one at its proper scale**: 74 Pack designs at x0.620 .. 0.717 (doors 6.2 .. 7.2), 10 small
  Prefabs at x0.903 .. 1.000 (doors 10.2 .. 11.3); 49 .. 128 tall; 2,894 parts; each turned to its street, ON ITS PAD
  (section 3). **8 groups:** a U round a paved court in B01 (15), B04 (4), B16 (3); a U round a garden in B05 (3), B07
  (7); pairs round pool decks (7); a pair round a yard (4); an L round a pool court (7).
- **Sidewalks:** 896 pieces (1,878 parts), 62 of them bridges' walks (the lagoon's three bridges and Pearl Lane's over
  the cutting) with their parapets; 0 left out; 8 pulled back off a deck at T's.
- **Block interiors:** 7 paved grounds (3 courts, a yard: Cobblestone; 3 car parks: Asphalt) with 109 painted bays, 11
  pool decks with pools at their hotel's pad, lawns, the lido's sand; 574 palms and 246 kerb palms; 16 umbrellas.
- **Lights and signs:** 54 street lamps by 40_roads' own rule, the underpass's 4 lamps; 45_signals stands 30 light
  poles and 18 stop signs in and at the district (each on the ground its own ray finds).

## 3. THE RELIEF (contract G1)

**The idea: a shore fan rising to a dune ridge.** The sea side (Beach Drive, the lagoon, the links) at the sea's level;
the land climbs inland to a ridge along Pearl Lane; the spine climbs round the raised square to its crest at Lagoon Way;
the short streets climb over the ridge and run down to the water; Lagoon Way cuts through the ridge UNDER Pearl Lane.

**The streets** (the node heights; the deck's top is 0.4 over them; `tools\z3b_gen.py`'s HEIGHTS):

| street | length | heights | steepest | on a grade |
|---|---|---|---|---|
| Sea Fan Crescent (spine, 52) | 1,561 | 0 .. 12 (avenue 3 0, Ibis 4, Pelican 9, Lagoon Way 12, Heron 10, Egret 6, avenue 3 0) | 4.4 % | 71 % |
| Coral Crescent (36) | 3,021 | 0 .. 8 (5, 8, 8, 6, 4, 5, 8, 8, 6 at its junctions) | 1.8 % | 70 % |
| Pearl Lane (24) | 1,393 | 13 .. 25 (Ibis 13, Pelican 17, over Lagoon Way 25, Heron 17, Egret 14) | 3.2 % | 77 % |
| Ibis / Pelican / Heron / Egret (36) | 465 each | 4 / 9 / 10 / 6 at the spine, 13 / 17 / 17 / 14 at the lane, 5 / 8 / 8 / 6 at the crescent | 7.2 / 6.8 / 6.8 / 6.1 % | 71 % |
| Lagoon Way (36) | 943 | 12 at the spine, 4 in its cutting and at the crescent, 10.5 over the lagoon, 0 at Beach Drive | 7.8 % | 57 % |
| Marlin Way (36) | 559 | 6 at the crescent, 3.5 at the banks, a crest of 7.4 over the water, 0 at link 10 | 8.0 % | 84 % |
| Tarpon Way (36) | 529 | 5 at the crescent, 2 at the banks, 6 over the water, 0 at Beach Drive | 4.7 % | 86 % |
| Sandpiper / Plover (36) | 423 each | 8 at the crescent, 0 at links 0 / 1 | 2.5 % | 79 % |
| Beach Drive (36) | 2,596 | 0 | 0 | 0 |

The rules each street keeps (checked from the layout's own chains, `tools\z3b_check.py` section J): every junction a
level plateau (the crossing street's width and sidewalks and 6 more each way), so no deck meets another on a slope;
between plateaus a ramp whose grade changes at most 3 % per 16 studs (vertical curves of 12-stud chords; at most 2.05 %
from chord to chord anywhere) up to a held grade within the street's limit (the boulevard 6 %, streets 8 %, the lane 10 %:
the steepest chord 8.00 %, Marlin Way's ramps to its crest); every standing node at 0 and level for 52 studs (40 asked);
no two parallel neighbours on one profile (the spine and the lane 13 apart at the most, the lane and the crescent 21, the
crescent and Beach Drive 8, the short streets 3.7 .. 5.0 from their neighbours).

**The relief pieces (9; 4 asked), each on a through street:**
1. **HILL STREETS** Ibis, Pelican, Heron, Egret Way: a climb from the crescent (4 .. 10) to a crest on the ridge at
   Pearl Lane (13 .. 17), a descent to Coral Crescent (5 .. 8): 6.1 .. 7.2 %.
2. **THE UNDERPASS:** Lagoon Way at 4 in a cutting under Pearl Lane's level bridge at 25: 19.0 clear over its deck, 18.6
   over its sidewalks; no junction (the two chains share no node; the network check confirms the crossing is not a
   junction). The cutting runs from the spine's plateau to the crescent's (about r 510 .. 890 from F) between retaining
   walls on the sidewalks' inner edges: solid stone 6.5 thick (the terrain's 4-stud step stands inside them), 4.1 .. 22.5
   high from the cutting's floor, 3.2 over the land beside (a parapet), up to the bridge deck's underside under it (its
   abutments); 4 lamps on the walls under the bridge (SurfaceLights, within the light budget).
3. **THE RAISED SQUARE:** the plaza at 12, the crescent's crest; a car drives up its east path from avenue 3, a ramp of
   9.4 % (12.2 up over 130), or in from the crescent's sidewalks.
4. **HUMPED BRIDGES:** Lagoon Way's over the lagoon to 10.5 (10.2 / 8.9 at the banks), Tarpon Way's to 6 (5.4 at both
   banks).
5. **THE JUMP:** Marlin Way's bridge: from 3.5 at the inner bank up 70 studs at 8 % to a sharp crest of 7.4 over the
   water, down 70 at 8 % (the grade turns from +8 % to -8 % at one point: the one place the 3 % rule is broken, on
   purpose). A car leaving the crest at 150 .. 200 studs a second comes down about 37 .. 65 past it; the run-out is marked
   by white bars across the deck 25, 40 and 55 past the crest each way.

**The ground** (`tools\z3b_ground.py`; `W.Z3b.grid`; 247,343 columns of the district, -6.0 .. 24.8): under every new deck
its bed (the node height - 1.4, inside the deck's slab), under every sidewalk 1.0 under its top, under every building its
pad, the plaza at 12 and its paths' ramps, the lagoon's basin, and outside the district (and within 6 of a slip lane) the
ground as it is; everything else (lawns, courts, banks, verges) RELAXED between them (Laplace's equation on the grid: no
step anywhere), the cutting's floor not pulling the land beside it. Under a bridge's span (the lagoon's, the cutting's)
nothing is fixed but a ceiling (the ground 0.2 under the underside at most). 45 % of the district stands over 2, 28 %
over 5, 12.5 % over 10, 5 % over 15. Steep banks between two pads close together are Rock (369 columns), the courts and
car parks Cobblestone / Asphalt, the lido and the banks sand, the rest grass.

**Lots and buildings (rule 4):** every building's base is its PAD: the node height of the street it fronts at its door
- 0.2 (the flat district's -0.2), level, the ground under it and 3 round it at the pad; so its door is at its street's
level. Where the street climbs past its front, the front's ends stand at most 1.97 off the sidewalk beside them (2.0
allowed: a candidate further off, or one within 4 of another street's sidewalk more than 2 off its pad, is not placed).
Where the ground under it and 3 round it is lower, the kit's foundation reaches 1 under the lowest (68 of 84). Pads
-0.2 .. 24.1: 41 over 5, 20 over 10, 12 over 15. A sidewalk whose lot falls away from its inner edge reaches down to 0.3
into the ground there (47 pieces, to 5.04 thick): its own retaining wall. The courts slope with the ground (paved banks).

**The car (rule 7):** the steepest chord on a street 8.0 %, the square's ramp 9.4 % (Highstep's ramps are 10.5 %; I did
not run the game's `world_reach` maths); no step at any sidewalk joint (877 joints, the largest 0.000: each piece is
level across its two mitred ends); the decks are 40_roads' continuous sections; a give-way start is 0.05 under the road
it meets (the city's rule).

**Not built of the pointers:** a street or boardwalk under the high bridge at the water's edge (the lagoon's banks stay
sand; under Lagoon Way's hump there is room for one later); Beach Drive split-level (it stays at the sea's level for the
links).

## 4. What goes, and where it is kept for undo

| What | Count (place dump of the main place's local copy, `tools\z3b_goes.py`) | Kept |
|---|---|---|
| Avenues 0, 1, 2 (CAv0, CAv1, CAv2) and the five streets' west pieces CSt0_0 .. CSt4_2 (the Strip's CSt2_0 .. 2 among them) | 18 chains (270 parts, 81 lights) | their road folders moved to `ServerStorage.MXRemoved.DistrictC` by 72 "clear" |
| Fill buildings inside the outline (FillC) | 144 (8,100 parts, 0 lights) | MXRemoved.DistrictC (attribute MXParent) |
| Kerb palms (PalmsC) | 208 (416 parts) | same |
| Sidewalk pieces (SidewalksC) | 56 parts | same |
| The ground before | one TerrainRegion of the district's box, **y -16 .. 40** | MXRemoved.DistrictC.Ground |
| Lit junctions MXC_5506_6050, MXC_5992_6050 (the Strip at avenues 1 and 2) | 2 | their names go on at the district's two lit junctions (W.Signals unchanged) |
| Light poles and stop signs at the junctions that go (SignalsC / StopSignsC) | 22 poles, 2 signs inside the outline | 45_signals' own folders: the south's "apply" builds them again |

## 5. The files

- `layouts\south_z3b.lua` (373,492 bytes, SHA-256 809426C752E59C790D12CF8019E250BA87E438E8A7D88FC79D24E975CF60274D,
  traffic variant B): a copy of `layouts\south.lua` as built (41,553 bytes, SHA-256
  907F5C2C839F3E946C9E4434734B36698B72A65E957562823CF189E1685FBC55; not edited) with the block "CONTRACT Z3b" before
  "WHERE A DECK IS" and two small edits: W.height asks the district's own ground first (`W.Z3b.ground`: the packed grid,
  bilinear between column middles, its materials as City 2's 20_terrain.lua knows them; `W.Z3b.groundFine` gives 72 the
  courts' Cobblestone and the car parks' Asphalt), and the district's places and road names join W.Spots / W.Map. It is
  bigger than the flat one (211,006) by the ground: about 165 KB of packed heights and materials, unpacked once when the
  layout loads (Lune: under a second). The switch is its line `local Z3 = { Traffic = true }`.
- The other traffic variants (only the `tr` flags and a comment line differ): `tools\z3b_data\south_z3b_traffic_A.lua`
  (SHA-256 5F04FD76B2381AE9DEA1C7B31F005426AB280F48267ACC26250B233175C756E6: the axis too), the fallbacks `_C.lua`
  (D15F30B248A99D2C822F85820F1C77D9CA3A25491EAC1DE028451D4B21C2817B) and `_D.lua`
  (3B46AAE437C8617A3113708ADFD64747FF517F05AF56742960FB530D371F8F38); `_B.lua` is the delivered layout byte for byte.
- `72_district_C.lua` (1,361 lines, 68,534 bytes, SHA-256 704FDDCD4EBA0994DC245D1F657F5FB67689BC0FFF395489F09D4E346D40CBB1):
  "dry" / "clear" / "terrain" / "roads" / "apply" / "check" / "undo" (its header). New for the relief: "terrain" writes y
  -16 .. 40 from `W.Z3b.groundFine`; "apply" lays the sidewalks at their heights (`walkPiece3`: a box climbing between
  two level ends and level end wedges, or two triangles), the parapets along the bridges' walks' slopes, the cutting's
  walls and lamps, the jump's bars (on the deck where a ray finds it), the bays (on the paved ground where a ray finds it),
  the pools at their hotel's pad, the raised square, the piers up to each bridge's underside, every building at its pad
  (foundation down to the lowest ground under it and 3 round it), the kerb palms at their sidewalk's top and the plaza's
  props at its top (both given by the layout: no ray at a part laid in the same run); "check" reads the ground under each
  deck at its own height, the underpass's clear height (18+), the walls, the lamps, the water under each bridge's own
  deck, and every building's door at its street's level (the sidewalk 3 .. 21 in front of its front's middle, 1.0 over its
  pad within 0.6).
- Tools (all `tools\z3b_*`): `z3b_geom.py`, `z3b_gen.py` (the streets, junctions, chains, THE HEIGHTS), `z3b_blocks.py`
  (blocks, sidewalks at their heights, pads, buildings, the square, props, piers, the jump's bars; THE CROSSING: the lane
  and the axis split at a plan node only, their sidewalks running straight through it), NEW `z3b_ground.py` (the ground,
  the walls, the lamps, the sidewalks' thickness), `z3b_layout.py` (the copy, the packed ground, the variants),
  `z3b_check.py` (sections A .. J), `z3b_network.luau`, `z3b_traffic.luau` + `z3b_harness.luau` (the planner offline),
  NEW `z3b_traffic_relief.sh` (the planner's 30 seeds for today's network, the flat district and the relief's B, C, D),
  `z3b_odds.py`, `z3b_plan.py` (the three pictures), NEW `z3b_builder_test.luau` (72 run offline on a fake world, every
  mode; its fake world is contract Z4b's `tools\z4b_builder_test.luau`'s, read only and copied), NEW `z3b_compile.luau`,
  NEW `z3b_relief_all.sh` (the whole chain in order), `z3b_goes.py`, `z3b_place_dump.py`, `z3b_layout_dump.luau`,
  `z3b_ground_dump.luau`, `z3b_rural_dump.luau`. `tools\z3b_data\`: the design data the layout was written from
  (`z3b_district.json`, `z3b_blocks.json`, `z3b_ground.json`), the dumps, the catalogue, 45_signals' spots, the
  planner's rows (`relief_traffic\`), the flat deliverable (`flat\`). Last outputs: `tools\z3b_check_last.txt`,
  `z3b_network_last.txt`, `z3b_odds_last.txt`, `z3b_builder_test_last.txt`.

To make it all again (from map-expansion; Lune is `+1 Jump Verity\world2-work\tools\lune.exe` on this PC; `<d>` any
folder; `<g>` = the built layout's ground: `lune run tools/z3b_ground_dump.luau layouts/south.lua <g> 4752 6488 4852 7248`):
```
sh tools/z3b_relief_all.sh <d> <d>/south_z3b_B.lua <g>          (gen, blocks, ground, layout, dumps, check)
python -I tools/z3b_layout.py <d> tools/z3b_data/south_built_dump.json             (layouts/south_z3b.lua, variant B)
python -I tools/z3b_layout.py <d> tools/z3b_data/south_built_dump.json tools/z3b_data/south_z3b_traffic_<v>.lua <v>
lune run tools/z3b_network.luau [layout]
lune run tools/z3b_builder_test.luau
sh tools/z3b_traffic_relief.sh ; python -I tools/z3b_odds.py tools/z3b_data/relief_traffic
python -I tools/z3b_plan.py <d> tools/z3b_data/south_built_dump.json <d>/z3b_dump.json tools/z3b_data/place_dump.json reports
```

## 6. Every offline check, with its counts

**Compiles** (`tools\z3b_compile.luau`, Lune's compiler): south_z3b.lua, the four variants, 72_district_C.lua and the
eight Luau tools: 14 of 14. **The layout loads** (Lune, its own asserts, the ground unpacking to its end): 91 chains,
18 slip rows, 19 lit junctions. **`tools\z3b_gen.py`: PROBLEMS 0** (every chord within its street's grade, every grade
change 3 % or less but the crest, every standing node at 0 and level for 40+, the junction heights agreeing).

**`tools\z3b_check.py`: RESULT 0 failed** (`tools\z3b_check_last.txt`):
- A: 84 chains as built; 18 gone; 25 new; the 66 that stay unchanged point for point; slip rows 18 unchanged; lit
  junctions 19 -> 19 in their places; W.Spots 5 -> 8; road names 7 -> 32.
- B: 25 chains, 503 points, 13,306 studs; chords 6.0 .. 155.0; 188 chords on bows, the longest 43.7; 22 give-way starts.
- C: 478 new deck pieces against 604 round them: 102 overlapping pairs, every one at a junction both chains use, or one
  deck over the other (8 pairs: Pearl Lane over Lagoon Way, 21.0 apart); the 19 junctions meet at 88.5 degrees or more.
- D, the fixed things: as in section 1.
- E: 84 buildings, out of their lot / on a deck / on a sidewalk / too close / at the lagoon: 0; scale: Pack 74 at
  x0.620 .. 0.717, Prefab 10 at x0.903 .. 1.000, under scale 0.
- F: 896 sidewalk pieces, on a deck at its level 0, left out 0; pavings 7 (paved ground), none in the lagoon; no two
  neighbouring blocks of one kind or shape.
- G, the ground voxel column by voxel column as 72's "terrain" writes it (the layout's own W.height dumped in Lune):
  259,966 columns in the box, every one that changes written (632 by a slip lane left as they are); the ground -6.0 ..
  24.8; water in 9,812 columns, all the lagoon's; within 4 of a deck that is not a bridge: 0; **under a deck, ground or
  water within 0.6 of its top: 0; a void under a deck that is not a bridge: 0; under the bridges' spans the water 5.0 or
  more under their undersides** (1.2 asked).
- H: 30 light poles, 18 stop signs: on a deck / in a building / in the lagoon 0.
- **J, the relief** (from the layout's own chains): the steepest chord 8.00 %, the grade's change at a point 2.05 % at
  the most (the crest apart); the joins with what stands at 0 and level for 40+; the 19 junctions level plateaus; 58 %
  of the street length on a grade, 25 studs of height; parallel neighbours 3.7 .. 21 apart; 9 relief pieces (section
  3); sidewalk joints 877, the largest step 0.000; every pad at its door's street level - 0.2, fronts within 1.97; the
  ground under every sidewalk inside its slab.
- I, parts and lights within 1,024: decks 1,310 parts (the curves' vertical-curve vertices add wedges: the flat had
  1,042), 54 street lamps, the walls, the 4 underpass lamps, 84 buildings (2,894 parts), 820 palms, 86 props. **The most
  anywhere: 11,362 parts at (6,500, 6,100), 133 lights at (6,700, 6,100)** (12,500 and 165). Today: 11,086 and 100.

**`tools\z3b_network.luau` on today's src: RESULT 0 failed** (`tools\z3b_network_last.txt`; src's RoadNetwork as it
stands at 07:50Z, 473,901 bytes). The writer reproduces src's MX SOUTH block from the built layout (0 lines differ but a
last digit); slip rows the built = src's = the re-laid (18). Nodes: 6,152 standing, 8 go (all inside), 0 moved, 457 new;
edges 6,504 standing, 6,477 unchanged, 27 go (all the grid's traffic streets); the shortest new edge 6.02 (none under 6).
Lights 95 -> 95, none changes its place in the list. Standing approaches 12,964: changed outside 0, at the seam 1 (link
14 now stops at Beach Drive, as before). The district's own 19 junctions: 15 approaches stop, 7 at lights, 38 go on (no
junction at the underpass). 79 slip sides unchanged. Every new chain's ends reached from Downtown and back. Variant B:
220 traffic edges on the spine, the crescent and Beach Drive, every one continued at both ends; A 254, C 138, D 55, each
RESULT 0 failed.

**`tools\z3b_builder_test.luau`: every mode of 72_district_C.lua runs to its end on the real layout and a fake world,
RESULT 0 modes failed** (`tools\z3b_builder_test_last.txt`): "dry" (18 road folders), "clear", "terrain" (247,172 columns
in 69 tiles, 19,624 water voxels, 171 by the fake slip lane left alone), "roads" (25), "apply" (1,880 sidewalk parts, 62
parapets, 47 walls, 4 lamps, 6 jump bars, 109 bays, 11 pools, 18 piers, the square, 84 buildings, 68 on a foundation,
574 palms, 246 kerb palms, 86 props: every part finite, sizes over 0), "check" (on the fake world: no piece on a deck,
no terrain over a deck (1,089 samples, the nearest ground 1.61 under a deck's top), walls 47 of 47 solid, lamps 4 of 4,
the lagoon's water under every bridge low enough, buildings 0 floating and 0 sunk, every door at its street's level
(within 0.03), 4 things to look at: three palms and a lamp just outside the round plaza but inside its square bounding
box, which the fake's rays take for the plaza's top), "undo" (every folder back as the clear found it). Its "check"
numbers are the fake world's (its rays see box shapes; up rays it cannot cast, so the underpass's clear height is
measured only in the place), not the place's.

## 7. AI traffic

- **The switch: `W.Z3b.Traffic`, DEFAULT TRUE, variant B** (Sea Fan Crescent, Coral Crescent and Beach Drive carry
  street traffic; Lagoon Way, the short streets and the lane are local). Kept, as asked: **the heights changed nothing.**
- **The planner offline, re-run on the heights** (contract G1 point 6; `tools\z3b_traffic.luau`, src's own
  `Traffic.build` in Lune, its `Random` a stand-in, so the measure is the odds over seeds 0 .. 29). All five networks in
  one batch on src as it stood at the batch's start (RoadNetwork 449,899 bytes: after Highstep and the C2 lights fix;
  Traffic.lua since the four highway lanes):

| network, seeds 0 .. 29 | every tour scheduled (0 dropped) | and within 3 attempts | forced turns | cars, mean (range) | tours, mean |
|---|---|---|---|---|---|
| today's (src) | 29 of 30 (97 %) | 21 (70 %) | 0 | 2,507 (2,483 .. 2,527) | 84.0 |
| Sea Fan FLAT, variant B (as delivered before) | 27 of 30 (90 %) | 12 (40 %) | 0 | 2,502 (2,475 .. 2,525) | 79.6 |
| **Sea Fan WITH ITS HEIGHTS, variant B (delivered)** | **27 of 30 (90 %)** | **12 (40 %)** | 0 | 2,502 (2,475 .. 2,525) | 79.6 |
| with its heights, fallback C (spine, Beach Drive) | 30 of 30 (100 %) | 19 (63 %) | 0 | 2,496 (2,476 .. 2,522) | 79.9 |
| with its heights, fallback D (Beach Drive) | 29 of 30 (97 %) | 19 (63 %) | 0 | 2,490 (2,469 .. 2,515) | 78.7 |

  **B with heights = B flat, seed for seed** (the same rows but for CPU time): the grades and the underpass plan as the
  flat streets did (the underpass is on no traffic street of B; Pearl Lane and Lagoon Way are local). No forced turn in
  any run. **But on today's src B is no longer at least as good as today's network:** 27 against 29 seeds, 12 against 21
  within 3 attempts (CPU at the server's start 159 s mean against 121), and one of its three drops turns at the
  district's own node MXC_FSP_01 (the spine's north leg off avenue 3, seed 20, a seed where today's network drops one
  too; the other two at Downtown's V1 and MXWT_BW_43, as before the district's). On the earlier src (before Highstep)
  the flat B scheduled 25 of 30 against today's 22 (`tools\z3b_data\flat\`). **C is now the strongest: 30 of 30, 19
  within 3 attempts; D 29.** My reading: keep B as asked (the heights did not change its result); if the coordinator
  wants the traffic proof to hold against today's network as it stands, C is the variant to deliver (a copy of
  `_C.lua` over the layout: no deck changes). The in-place gate decides either way (section 9, step 13).
- **Cars:** 5 fewer than today's on average with B (2,502), the district's streets as dense as Coral Key's others (the
  spine 3.51, the crescent 1.63, Beach Drive 1.53 cars per 1,000 studs; Coral Key's grid streets 2.03, avenues 2.14).
- **Junctions with a highway:** the district adds none and moves none (its five links and avenue 3's two meet the ring
  where they always did, slip sides unchanged); the open-mouth fix applies to them as to every other.

## 8. The quests

**No quest builder needs "apply" again**: BEACH BALLS' balls are over the Strip east of avenue 3 (548 away), ISLAND
RECORD's gates over the ring road (85), OVER THE TOP's zone on the Halo Bridge (2,641); REEF, KAI, FINN, the bank and the
store are 878 .. 1,331 away. Run `66_quests_mx.lua` "check" after the build.

## 9. Run order (planning session; region south: `_G.MX_MAIN = true`, `_G.MX_REGION` unset or "south"; under the lock)

0. Keep the built layout: copy `layouts\south.lua` to `pre\Z3b\layouts\south.lua` (SHA-256 907F5C2C...), then copy
   `layouts\south_z3b.lua` over `layouts\south.lua`.
1. `C.run("72_district_C.lua", "dry")`: 18 road folders, the fill buildings (about 144), kerb palms (about 208),
   sidewalk pieces; the 84 catalogue buildings (0 missing expected).
2. `C.run("72_district_C.lua", "clear")`.
3. `C.run("72_district_C.lua", "terrain")` (keeps the ground first, y -16 .. 40; tile by tile; writes the relief).
4. `C.run("72_district_C.lua", "roads")`: 25 chains at their heights. **Do NOT use 40_roads "undo"** (all of MXSouth).
5. `C.run("60_world.lua", "net")` for the south (the nodes at their heights); read RoadNetwork back to `src\`. **TRAP 1:
   then the rural region's "net" again** (`_G.MX_REGION = "rural"`), read back, back to south.
6. `C.run("60_world.lua", "slip")` (no change expected).
7. `C.run("45_signals.lua", "apply")` for the south (30 light poles, 18 stop signs in and at the district, each on the
   ground its ray finds: on the relief that is the sidewalk's ground at its junction's height).
8. `C.run("72_district_C.lua", "apply")`: read its report for NOT BUILT and FAILED lines.
9. `{ "MXBuildings", "DistrictC" }` in `80_ridewalls.lua`'s MORE list, then `C.run("80_ridewalls.lua", "apply")`.
10. `build\map\breakables.lua` (palms, lamps, benches, umbrellas).
11. `C.run("75_map.lua", "apply")` for the south. **TRAP 2: then the east's "apply" again**, read back.
12. `C.run("72_district_C.lua", "check")`: expect `RESULT: 0 things to look at` (chains laid 25 of 25, nothing on a new
    deck, no terrain at a deck's height, the underpass 18+ clear, walls 47 of 47 solid, lamps 4 of 4, the lagoon's water,
    props crashable and on the ground, buildings neither floating nor sunk, doors at their street's level, the most within
    1,024); then `66_quests_mx.lua` "check".
13. The traffic gate (`tools\g1_traffic.lua`), switch on as delivered (variant B); if it drops a tour, variant C then D
    (a copy over `layouts\south.lua`, "net" again, trap 1, the gate).
14. Read back the changed scripts to `src\` (`Shared/RoadNetwork`, `UI/MapData`, `UI/MinimapPOI`, `UI/MapRoadNames`) and
    pack; `verify_all`.

## 10. Undo order

1. `C.run("72_district_C.lua", "undo")`: its folders and the 25 new road folders gone; everything in MXRemoved.DistrictC
   put back; the ground pasted back (y -16 .. 40).
2. Copy `pre\Z3b\layouts\south.lua` back over `layouts\south.lua`.
3. `60_world` "net" (south), **then the rural's "net" again (trap 1)**; "slip"; read back.
4. `45_signals` "apply" (south). 5. `75_map` "apply" (south), **then the east's (trap 2)**; read back.
6. Take `{ "MXBuildings", "DistrictC" }` out of 80_ridewalls' MORE, run it; `breakables.lua`. 7. `66_quests_mx.lua` "check".

## 11. What cannot be checked offline

- How 40_roads lays the graded decks: chords on a bend are triangle wedges (the road layer's terrain cap does not reach
  them; "terrain" has already written the beds 1.8 under the tops), stop lines and lamps on slopes; the decks are read
  back by 72 "check" at their heights.
- How the climbs drive with a stock Roadster: 8 % on the hill streets and Marlin Way, 9.4 % up the square's ramp (the
  game's `world_reach` was not run); the jump's flight and landing; the underpass from a car.
- The ground as Studio writes it: the relaxed banks, the Rock banks between pads, the paved courts' and car parks'
  colours (the map's own terrain colours of Cobblestone and Asphalt), the walls' meeting with the terrain behind them.
- The buildings on their pads and foundations in Sea Fan's colours; the thick sidewalks' faces where lots fall away.
- 45_signals' poles at the two lit junctions on their plateaus; rays in the same run as the parts they would hit (the
  kerb palms and the plaza's props get their heights from the layout for that reason; lawn palms stand on the layout's
  ground).
- The planner with Roblox's Random; AI cars on the graded spine and crescent.
- Nothing of it has been seen or driven.

## 12. Choices I took

The heights (every number in `tools\z3b_gen.py`'s HEIGHTS: the junction heights, the ridge on Pearl Lane, the cutting at
4, the lane's bridge at 25, the humps 10.5 and 6, the crest 7.4 with 8 % each way, the plateau rule, vertical curves of
3 % per 16 studs on 12-stud chords, the joins level for 52); the underpass instead of a junction at Pearl Lane and Lagoon
Way; the cutting's walls 6.5 thick with a 3.2 parapet and four lamps; the square raised to the crescent's crest; pads at
the door's street level with fronts within 2.0 of their sidewalk; the courts and car parks as paved terrain (no part);
Rock on banks steeper than 0.8 : 1; sidewalks thickened down to their lot; Beach Drive left at the sea's level. From the
flat design: the west third, F, the radii, the angles, the lagoon, traffic variant B, lamps every 240 / 300, the
catalogue at its proper scales, the two lit junctions keeping the old names, the names.

**Left out:** the lagoon on the maps (75_map draws the sea only); a boardwalk under Lagoon Way's high bridge; Beach Drive
split-level; part-built odd footprints and the House; the lido's huts; corner buildings set into lots' corners where
none fitted; parked cars; boats; lamps on the bridges (lamps at both ends); the straights keep chords over 44 (one box
part each); never run 50_sidewalks or 57_fill for the south again while Sea Fan stands.
