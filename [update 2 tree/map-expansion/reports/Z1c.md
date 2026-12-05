# Contract Z1c: Bowline revised: real height, buildings at the game's scale (2026-11-23)

Files only. Pictures: **`reports\Z1c_plan.png`** (today's flat Bowline beside the revision, from above, one scale: lots
by kind, every building's outline, the optional tier outlined, walls black) and **`reports\Z1c_relief.png`** (the
revision coloured by height with contours every 2 studs, junction heights, four street profiles, a section across the
district with height x17 and THE CHANDLER BRIDGE at true scale with a Roadster on each road).

## 0. In short

- **Height:** 56 % of the district's 15,775 studs of street on a grade or a vertical curve; the streets span -5.5 .. 24
  (29.5 studs). North-west of Broadway THE BLUFF rises to a crest of 22 on Chandler Avenue at Linden Row; south-east of
  it THE BASIN dips to -5.5; **Broadway keeps its line and its level (0 all along)** and passes UNDER **THE CHANDLER
  BRIDGE** (Chandler Avenue at 24, 22.0 clear over Broadway's deck, no junction there any more); Chandler comes down from
  the bridge on THE CHANDLER RAMP (an embankment between walls) to Wharf Street; THE MARKET is a court sunk to -12 with
  a 125-stud ramp at 8.9 %; THE QUARTERDECK, the triangular square at the five-way, is raised to +6 with THE CAPSTAN.
- **Buildings:** the flat Bowline's 160 catalogue buildings at x0.30 .. 0.80 (129 of them under x0.62) become
  77 buildings at the game's scale: 45 Pack designs at x0.62 .. 0.80 and 32 city-kit buildings (look
  "harbor", x1, doors 7.5); 29 of them are an OPTIONAL tier the builder lays only where the place has room.
- **Budget:** the firm tier never adds a part to any circle of 1,024 over the flat Bowline's (the most: +0);
  with the optional tier the most a circle gains is +535; "apply" measures the place and drops in order. Lamps
  64 -> 64; no new Light instance.
- **Traffic:** the same four streets carry it (variant B); the network proof 0 failed; the planner offline over 30
  seeds: every tour scheduled on 27 of 30 seeds before and after, within 3 attempts 18 -> 22 of 30.

## 1. What changed from the flat Bowline, and what stayed

**Stayed:** the outline and every seam (the standing grid streets round it at 0; every seam leg level for 60 studs);
the street plan from above (the same 26 junctions, the same lines: every node of today's district in place in x and z;
new points only on the same lines); the street names; the 29 blocks and their kinds (10 courts, 7 car parks, 6
gardens, 3 yards, 2 pocket parks, the square); AI traffic variant B (Broadway, Mill Street, Quay Street, all of
Chandler Avenue); the lights list (95 lit junctions, the same order: no pole's timing moves); the 79 slip sides; the
bank `neon`, the stores `neon1` / `neon2`, NIKO and OPAL, the ring and the Harbor Line (all outside the seams: the
bank 40 studs from the seams' middle lines, `neon2` 32, OPAL 447, NIKO 1,635, nothing standing over 5 high within 60 of
the district's box); Broadway's points and nodes (so the quest BROADWAY's gates stand where they stand).

**Changed:** every street of the district has its own profile (43 chains: the flat's 45 less Chandler's three pieces
round the old crossing, TC1e1 / TC1e2 / TC1f, now one chain TC1e running over Broadway); 126 new nodes (the vertical
curves' and the ramps' points), 422 of today's nodes raised or lowered; the crossing MXWT_J01 is a plain node of
Broadway's (2 legs, no control); the ground is the layout's own (`W.Z1c.groundAt`); every lot levelled (one level or
two to four terraces) with 182 retaining-wall pieces in 46 runs, paved banks and thickened sidewalks where a lot meets
its street off by more than 1; the sidewalks climb with their streets (709 pieces: 150 thickened down to their lot, 2
on the bridge with parapets, 2 of Broadway's under it); the yard B07 is THE MARKET (sunk, two kit market halls); the
square is THE QUARTERDECK (raised, granite, the capstan); the buildings are re-planned in their lots (fewer, bigger, at
the game's scale); trees 142 -> 77; benches 0 -> 16; parking bays 265 -> 501.

## 2. THE RELIEF (contract G1)

| G1 | Bowline revised |
|---|---|
| 40 % of street length on a grade or a vertical curve | 8,787 of 15,775 studs = 55.7 % |
| 24+ studs of span | -5.5 .. 24.0 = 29.5 |
| no two parallel neighbours on one profile | Rigging Row 13.5, Linden Row 22, Mill Street 18, Cooper Street 16.2 (the bluff's four); Net Street -1.5, Wharf Street -5, Quay Street -5.5 (the basin's three): each its own climb, crest and junction heights |
| 4+ pieces, each on a through street | THE BLUFF (hill streets: Chandler Avenue, Mill Street, Linden Row, Cooper Street, Rigging Row, Grove Avenue north); THE CHANDLER BRIDGE (Broadway passes under Chandler Avenue: a junction-free crossing); THE CHANDLER RAMP (Chandler Avenue on an embankment from the bridge down to Wharf Street); THE BASIN (Quay Street, Wharf Street, Grove Avenue south dip to -5 / -5.5); THE MARKET (a court sunk to -12, a ramp from Grove Avenue); THE QUARTERDECK (a raised square at the five-way) |
| the ground the layout's own; no terrain over a deck; no void under a deck a car sees into but a railed bridge | `W.Z1c.groundAt` (section 4); 0 voxel cells within 0.3 of a deck's top (48,757 judged); the bridge has parapets 3.5 tall on its walks |
| everything follows the ground | sidewalks climb; lots levelled, walls / banks / thickened sidewalks: 0 lot edges more than 1 off with nothing between (11,228 samples); 0 buildings on uneven ground; trees and benches on the ground the layout writes |
| the edges stay | every seam leg level at 0 for 60 studs (the rule's 40); the kept places outside the seams; Broadway's line and level kept |
| AI traffic plans as flat | section 7 |
| the car | streets 7.8 % at most (TL4 7.83, TC1e 7.74, TC2Na 7.66, TL6 7.33), Broadway level, lanes under 10 %, the market's ramp 8.9 %; every grade change on a vertical curve (0.25 % a stud: at most 2.80 % between two chords of the layout, the rule's 3 %); no step at a deck joint (shared nodes); **no crest is meant as a jump**: the curves' radius is 400 studs, which would need 280 studs/s to lift a car |

**The junctions' heights** (each a level plateau the width of the crossing street plus its sidewalks and 6):
J03 22 (Linden Row x Chandler, the crest), J05 18 (Mill x Chandler), J07 15.8 (Cooper x Chandler), J08 13.5 (Rigging
Row x Chandler), J17 / J20 17, J22 / J21 16.2, J19 15.5 (the Rope Lanes on the bluff), J18 11, J04 10, J06 8, J10 2.5
(Grove Avenue north's climb), Broadway's J02 / J15 / J16 and J11 / J12 0, J25 -1.5, J24 / J23 -3, J14 / J26 -3.5,
J09 -5 (Wharf x Grove south), J13 -5.5 (Quay x Grove south, the basin's floor). The bridge's level stretch: 48 each side
of the crossing at 24.

## 3. THE CHANDLER BRIDGE

Chandler Avenue (TC1e, AI traffic) crosses Broadway (WDiagT3) at the old junction MXWT_J01, square to it (90 degrees),
its deck at 24 (top 24.4, 2 thick: underside 22.4): **22.0 clear over Broadway's deck, 21.6 over its sidewalks**. Under
it Broadway runs on at 0 with its sidewalks (two "under" pieces between the four corner blocks); the bridge's walks
(Chandler's, 12 wide, at 24.8, 2.4 thick) carry parapets 3.5 tall; an ABUTMENT each side (Slate, 6 thick behind
Broadway's walks' outer edge, from 1.4 under the ground to the deck's underside) closes the embankment's ends. The
ground under the bridge between the abutments' faces is Broadway's (its deck's bed, its walks' ground): the layout's
rule `ZC.underBridge`. No lamp under the bridge (lamp gaps 50 each side on both chains: the 64 lamps of the flat).
In the road data: no node shared at the crossing; `RoadNetwork.nearestOnRoad` puts a car on the deck on TC1e and a car
under it on WDiagT3 (the game's route finder starts from it).

## 4. Lots, walls and the ground

**Levels** (each block's lot: one level, or terraces cut square to its long axis): B01 0, B02 17, B03 6 (the
Quarterdeck), B04 19 / 12.75, B05 -1, B06 19, B07 -12 (the market), B08 11.5, B09 3.5, B10 6 / 14, B11 -1, B12 4.25 /
13.25, B13 16.5 / 1, B14 7.75 / 1, B15 -3, B16 0, B17 -1, B18 19 / 13.5 / 8.5 / 1, B19 -0.5, B20 0, B21 1 / 5.75 /
10 / 15.25, B22 1, B23 -1, B24 1, B25 1 / 19.25, B26 -1, B27 -2, B28 18.75 / 1, B29 1.

**Where a lot meets its street off by more than 1:** a paved bank (the lot higher by up to 3.5; as wide as 2.5 x its
rise, 4 at least): 5,407 studs of lot edge; the sidewalk thickened down to the lot (the lot lower by up to 3): 3,981
studs; else a RETAINING WALL (6 thick on the lot's side, solid, Sandstone; a lot higher: its top 1 over the lot, its
foot 1.2 under the street's ground; a street higher: its top 1 over the sidewalk, its foot 1.2 under the lot): 5,335
studs. Between two terraces more than 1 apart a wall (13 pieces, centred on the cut) or a bank. **182 wall pieces, 46
runs (each its own Model `Wall_<block>_<run>`), 7,705 studs, the tallest 28.2** (B26, the car park under Chandler's
embankment; B29 26.2, B25 21.4, B28 20.9: the embankment's walls).

**The ground** (`W.Z1c.groundAt`, mirrored in `tools\z1c_ground.py`), in order: (1) the near half of an abutment:
Broadway's walk's ground; (2) on a new deck its bed (node line - 1.4: the deck's top 1.8 over it), on a sidewalk its
surface **as the builder lays it** - 1.0 (the lowest where several), a thickened sidewalk's inner 3 studs its lot's
ground; under the bridge between its abutments Broadway's ground; (3) in a lot its terrace's level - 0.2, within 3 of a
walled edge the street's side (the step falls in the wall's middle: a 4-stud voxel's edge stays inside the wall), eased
across a bank, the market's ramp's surface - 1.0 on it, and **within 2.9 of a sidewalk's lot edge never higher than
0.15 under that sidewalk** (a 4-stud voxel column reaches 2 studs under the sidewalk: no terrain at its face); (4) within
40 of a new street off any standing deck, its bed or its walk's ground; else nothing (W.height's own rule outside).

**Sidewalk pieces** (the builder's `walkPiece3`, Sea Fan's): a box climbing with its kerb, level across, with a level
wedge at each end, where its inner side runs parallel to its kerb; **new for Z1c: a CLIMBING piece whose inner side
starts or ends more than 0.5 along from its kerb's ends is two triangles through its corners' heights** (a level-across
box would put its inner corners at other heights than its neighbours': up to a 1-stud step at a corner, found by the
checks); a corner whose inner edge closes to a point is a triangle.

## 5. Blocks and buildings (counts by kind and scale)

| | flat Bowline (this morning) | revised |
|---|---|---|
| buildings | 160, all the catalogue's Pack, x0.30 .. 0.80 (129 under x0.62: doors 3 .. 6) | 77: 45 Pack + 32 city kit; 29 optional |
| Pack | 160 | 45 (15 optional): building_01 6, building_02 3, building_03 8, building_04 10, building_07 9, building_09 2, building_12 7; by scale x0.62 16, x0.66 15, x0.70 9, x0.75 1, x0.80 4 (doors 6.2 .. 8); 1,383 parts |
| city kit (look "harbor", x1, doors 7.5) | 0 | 32 (14 optional): 3 storeys 13, 4 storeys 10, 5 storeys 9; walls from 30 x 30 to 75 x 52.5; 2,207 parts at their seeds (cap 75) |
| by block kind | | courts 10 blocks / 49 buildings, car parks 7 / 13, gardens 6 / 9, yards 3 / 6 (the market's two halls among them), pocket parks 2 / 0, the square 1 / 0 |
| doors | | 49 at their street's level (their lot within 1 of it); 28 on their terrace behind a wall or a bank (-8.8 .. +5.8 off their street) |
| trees / benches / bays | 142 / 0 / 265 | 77 / 16 / 501 |
| parts (the budget model's count) | buildings 4,766; all 9,027 | buildings 3,590 (the firm tier's 2,177); all 8,887 (the firm tier 7,474) |

Every building stands in its lot (0 outside), on one terrace (0 on two), on level ground (0 off its base by 0.2+;
15 have an outline's edge 0.05 .. 0.2 under their base where they stand by a sidewalk's lot edge), clear of
every other (0 overlapping, 4 apart at least), clear of walls and banks (they keep 7 off a wall's line, a bank's
width + 1.5 off a bank's, 1.5 off a thickened sidewalk's, and clear of the market's ramp),
none under the scale rule (Pack x0.62+, doors 6.2+; the kit's x1, doors 7.5). The kit buildings are planned by the
kit's own plan offline (`tools\z1c_kit.luau`: `Kit.plan` / `Kit.extent` at each one's seed: its real outline with
eaves, cornices and fire escapes fits its slot, re-seeded where not); the market's two halls are kit buildings. The
Pack's 05 and 08 (290 / 279 tall at x1) stay out of this low quarter. No plain part-built box anywhere.

## 6. The budget as the builder will measure it

**Offline** (`tools\z1c_budget.py`: the flat Bowline's parts and the revision's, each where it stands, summed within
1,024 of every point of a 128 grid over the district and 1,024 round it): the flat Bowline 9,027 parts (decks 1,734,
lamps 192, sidewalks 1,559, pavings 350, buildings 4,766, trees 426); the revision 8,887 parts (decks 1,943, lamps 192, sidewalks 2,161, walls 284, the ramp 48, pavings 390, buildings 3,590, trees 231, benches 48; the firm tier, the optional buildings left out: 7,474).
**The firm tier never adds parts to any circle (the most: +0):** wherever the place stood at or under 12,500
with the flat Bowline it stands there with the revision. The optional tier (29 buildings, 1,413 parts) adds at
most +535 to a circle. Lamps 64 -> 64 (the lights of the district's roads; in one circle +1, a lamp moved along
its street); apply lays no Light (the Pack's own are taken out of every copy; the kit has none).

**In the place** ("dry" forecasts it, "apply" decides it): the parts standing now (every BasePart under Workspace but
Terrain, binned by 64) with the flat Bowline's own counted out, plus the new roads (40_roads' own rule: a box chord 1
part, a curved one 4; a lamp 3 a lamp step), plus everything apply lays (its own pieces' counts, the Pack design's
parts, `Kit.estimate` at each kit building's cap), within 1,024 of every grid point; over 12,500 - 60 anywhere, apply
drops, **each drop within 1,024 of the circle that is over, in order: the courts' and yards' trees; a kit building's
part cap 75 -> 62 -> 52 (its detail); the optional buildings, smallest first; then the smallest buildings; last the
gardens' and the square's trees and benches**. Every drop is listed in apply's report (DROP / NOT BUILT lines). The
contract's figure: Neon Harbor's busiest circle holds about 12,440 (cap 12,500) and 148 .. 150 lights (cap 165): the
firm tier keeps every circle where it was; how much of the optional tier fits is the place's to say (the fake-world run
below, with a dense block of 9,500 parts beside the district, dropped 6 court trees, 15 kit caps to 62 and 15 to 52,
11 optional buildings and 1 of the smallest, and ended 20 under the line). "check" measures the most within 1,024 afterwards.

## 7. AI traffic

The same streets carry traffic as this morning (variant B: Broadway, Mill Street, Quay Street, all of Chandler Avenue;
`W.Z1c.Traffic = true`). The network (tools\z1c_network.luau, the real RoadNetwork with the block written as `60_world`
"net" writes it): 0 standing nodes outside the district moved or gone, 0 standing edges outside changed, the lights list
the same in the same order (0 signal offsets moved), 0 standing approaches' controls changed (14,070 checked), the 79
slip sides unchanged, the district's own approaches 17 stop / 0 signal / 48 go on, **the shortest traffic edge in the
district 6.10** (no edge under 6), every traffic edge continued at both ends, every chain end reached from Downtown (D1)
and back; traffic edges 3,076 -> 3,131 (the same streets cut finer by the curves' points).

The planner (src/Shared/Traffic.lua's `Traffic.build`, offline in Lune with the z2 harness: its `Random` is a stand-in,
so one seed's counts are not Studio's; the measure is the odds over many seeds), seeds 20261020 .. 20261049:

| | every tour scheduled | on attempt 1 | within 3 attempts | attempts (mean) | forced turns | cars (mean) | tours (mean) |
|---|---|---|---|---|---|---|---|
| today (src: the flat Bowline) | 27 / 30 | 9 | 18 | 3.13 | 0 | 2,508 | 80.9 |
| Bowline revised | 27 / 30 | 9 | 22 | 2.47 | 0 | 2,504 | 80.3 |

Cars per 1,000 studs on Bowline's four streets, before -> after: Broadway 3.39 -> 3.35, Mill Street 1.77 -> 1.72, Quay
Street 1.73 -> 1.66, Chandler Avenue 1.72 -> 1.67 (the grid's streets 1.82 -> 1.77). **In Studio (Roblox's own Random)
the config's seed 20261020 must be run with the gate** (`tools\g1_traffic.lua`): today it gives 2,510 cars, 79 tours,
0 dropped, attempt 1; if after the build it needs more than 2 attempts or drops a tour, search seeds base + k as the
session's rule says. Could carry traffic later (each a through street with level junction plateaus, its grades 8 % at
most): Grove Avenue north and south, Linden Row, Cooper Street, Wharf Street, Rigging Row; the lanes (Rope, Tar, Net,
Ash, Pier) better not.

## 8. BROADWAY (the quest) and the other quests

**Broadway keeps its line and its level** (my choice: the quest's five gates over WDiagT1..5 are written into
`Shared/Missions/Places` from the decks as they stand, the decks are laid again from the same points, so the gates stand
where they stand; the height went into the other streets, which carry more of it anyway: Broadway runs along the bluff's
foot, a level boulevard under the bridge). Its points and nodes are the built layout's (checked: equal), its decks are
laid again by "roads" with the same points (no junction marks now: the crossing is gone), the bridge 105 along Broadway
from the WDiagT3 gate and nothing over any gate. `67_quests_cities.lua` "check" after the build (expect 651 / 0); "apply"
again only if it fails. NIKO's and OPAL's spots, the bank and the two stores are outside the seams (section 1).

## 9. The files

- `layouts\west_z1c.lua`: today's `layouts\west.lua` (the flat Bowline, variant B; kept as `pre\Z1c\layouts\west.lua`,
  SHA-256 D51FA224...D799) with the block "CONTRACT Z1b" replaced by "CONTRACT Z1c" (written by `tools\z1c_layout.py`,
  never by hand): the seams and the old grid's removals as they were, `ZC.flat` (the flat's 45 chain names), the 43
  chains with their heights, the bridge, the junctions, the gates, the blocks with their terraces, the sidewalks, the
  lot edges' treatments, the walls, abutments, parapets, the ramp, pavings, bays, buildings, trees, benches, the
  capstan, Bowline's look and `ZC.groundAt`; `W.height` asks it first inside the seams; the layout's own deck check is
  told of the bridge (`ZC.overpasses`). It loads offline with every assert (155 chains, 20 slips, 23 signals).
  372,003 bytes, SHA-256 95EB170F...EAF53.
- `72_district_NH.lua` (revised; the one it started from: `pre\Z1c\72_district_NH.lua`, SHA-256 578F88B3...5ECD):
  modes dry / clear / terrain / roads / apply / **bays** / check / undo (section 11); 69,041 bytes, SHA-256
  E51303E9...47FB. Its record:
  `ServerStorage.MXRemoved.DistrictNHZ1c` (the flat Bowline's things; this morning's record `MXRemoved.DistrictNH`, the
  old grid's, is never touched).
- `tools\z1c_lib.py` (profiles, polygons), `z1c_roads.py` (the streets' heights), `z1c_blocks.py` + `z1c_levels.py`
  (blocks, sidewalks, levels, walls, the bridge's pieces, the ramp, pavings), `z1c_ground.py` (the ground in Python),
  `z1c_kit.luau` (the kit's own plan offline), `z1c_fill.py` (buildings, trees, benches, bays), `z1c_budget.py`,
  `z1c_layout.py`, `z1c_plan.py` (the pictures), `z1c_check.py`, `z1c_ground_dump.luau`, `z1c_network.luau`,
  `z1c_traffic.luau` + `z1c_traffic_all.sh` + `z1c_odds.py`, `z1c_builder_test.luau`; data in `tools\z1c_data\`; last
  outputs `tools\z1c_check_last.txt`, `z1c_network_last.txt`, `z1c_odds_last.txt`, `z1c_builder_test_last.txt`.

## 10. Every check, with its real counts

- **Compile** (`tools\z1_compile.luau`): 72_district_NH.lua, layouts/west_z1c.lua and the five z1c .luau tools: 0 failed.
- **The layout** loads in Lune with its own asserts (the deck-overlap check told of the bridge): 155 chains, 20 slips,
  23 signals.
- **`tools\z1c_check.py`** RESULT 0 problems. Streets: 43 chains, the steepest 7.83 % (TL4), the grade's change at a joint 2.80 % at most, 0 junction plateaus not level, 0 seam legs not level, Broadway's points and nodes as built, the bridge 22.00 clear (21.60 over Broadway's walks). The ground: the Lua (`W.height` on the layout, 208,532 columns) and the Python mirror equal at all 199,643 columns where both answer (the most apart 0.001); 0 voxel cells within 0.3 of a new deck's top (48,757 judged, the least gap 0.45), 0 over a sidewalk's top; 1,450 shared sidewalk corners, 0 steps over 0.2 (the most 0.18, where two streets' sidewalks meet at a corner, each at its own street's height). Lots: 11,228 edge samples, 0 off their street by more than 1 with nothing between, 0 with the wrong treatment. Walls: 182 pieces, 0 tops under their higher side + 0.5, 0 feet over their lower side - 0.5. Buildings: 77, 0 outside their lot, 0 on two terraces, 0 on uneven ground, 0 overlapping, 0 under the scale rule; trees 77 and benches 16, 0 off their ground. Budget: the firm tier +0 in every circle, all +535; lamps 64 -> 64.
- **`tools\z1c_network.luau`**: RESULT 0 failed (section 7).
- **The planner** (section 7): 30 seeds each way.
- **`tools\z1c_builder_test.luau`** (every mode on the real layout and a fake place: the flat Bowline standing as built,
  a dense block of 9,500 parts beside it, the kit's real plan): RESULT 0 modes failed. dry: the flat stands, unplanned things none, 0 Pack missing, the kit found; apply refused before "clear" and again before "roads"; clear: 49 moved (45 road folders, 4 folders); terrain: 208,532 columns in 67 tiles (-12.4 .. 23.8), every column full under its top; roads: 43 chains; apply: sidewalks 2,143 parts (150 thickened, 2 on the bridge), parapets 2, abutments 2, walls 46 runs / 280 parts, pavings 390, the ramp 48, buildings 65 of 77 (the dense block beside it: 48 drops, in order: 6 court trees, 15 kit caps to 62 and 15 to 52, 11 optional buildings, 1 of the smallest; the most within 1,024 then 20 under the line), trees 71, benches 16, the capstan 7, 0 lights; its bays not painted (the fake's rays, like Studio's in one step, did not see the new pavings: apply said so), then "bays" as its own step: 501 of 501, twice; clear refused while the revision stands; check: 43 of 43 chains, 0 pieces on a deck, 0 terrain over a deck (1,387 samples), the bridge 21.60 clear, abutments 2 of 2 solid, walls 280 of 280 solid, 87 props 0 not crashable, 0 floating or sunk, buildings 0 floating, sunk or under the scale rule; its 4 LOOK lines are the fake's own (its stand-in decks are one box a chord, so three of BROADWAY's gates find another longest box; its stand-in flat roads hold no lamps); undo: every folder as "clear" found it, the flat's building back.

## 11. Run order (planning session; region west: `_G.MX_MAIN = true`, `_G.MX_REGION = "west"`; under the lock)

0. Keep today's layout: `layouts\west.lua` is already kept as `pre\Z1c\layouts\west.lua` (SHA-256 D51FA224...D799:
   check it is still the same file); copy `layouts\west_z1c.lua` over `layouts\west.lua`.
1. `C.run("72_district_NH.lua", "dry")`: 45 road folders, the flat's buildings / land folders and its stop signs to move;
   **"unplanned things in the district's footprints" must say none** (else look at each: "clear" refuses); 0 Pack
   missing, the kit found; the budget forecast.
2. `C.run("72_district_NH.lua", "clear")` (yields every 25).
3. `C.run("72_district_NH.lua", "terrain")` (keeps the ground first, y -28 .. 40, then writes it tile by tile).
4. `C.run("72_district_NH.lua", "roads")`: 43 chains at their heights, each `40_roads.lua` "apply" waited for. **Do NOT
   use 40_roads "undo"** (it removes all of MXWest).
5. `C.run("60_world.lua", "net")` for the west; read RoadNetwork back to `src\`. **TRAP 1: then the rural region's "net"
   again** (`_G.MX_REGION = "rural"`), read back, back to west. **Then the pole sync `_G.MXSYNCPOLES()`** (no lit
   junction is added or dropped: expect 0 set).
6. `C.run("60_world.lua", "slip")` (no change expected).
7. `C.run("45_signals.lua", "apply")` for the west; then `73_road_fixes.lua` "apply" "lanes" and its "check" "lanes"
   (45_signals puts the stop signs 73 moved off the lanes back in them).
8. `C.run("72_district_NH.lua", "apply")`: read its report for DROP, NOT BUILT, BAYS NOT PAINTED and FAILED lines. If it
   says the bays were not painted: `C.run("72_district_NH.lua", "bays")` as its own step.
9. `C.run("80_ridewalls.lua", "apply")` (`{ "MXBuildings", "DistrictNH" }` is in its MORE list already: the buildings,
   the 46 wall runs, the bridge, the ramp, the capstan).
10. `build\map\breakables.lua` (trees, benches).
11. `C.run("75_map.lua", "apply")` for the west. **TRAP 2: then the east's "apply" again** (`_G.MX_REGION = "east"`),
    read back.
12. `C.run("72_district_NH.lua", "check")`: expect `RESULT: 0 things to look at` (43 of 43 chains, nothing on a new
    deck, no terrain at a deck's height, the bridge 18+ clear (21.6 expected over the walks), abutments 2 of 2 solid,
    walls all standing and solid, props crashable and on the ground, buildings neither floating nor sunk, 0 under the
    scale rule, BROADWAY's five gates over their box decks with nothing over them, the district's lights no more than the
    flat's, the most within 1,024 under 12,500 / 165); then `67_quests_cities.lua` "check" (651 / 0 expected; if it
    fails, "apply" then "check").
13. The traffic gate (`tools\g1_traffic.lua`, the config's seed 20261020): today 2,510 cars, 79 tours, 0 dropped,
    attempt 1. If it drops a tour or needs more than 2 attempts: the seed search (base + k).
14. Read back the changed scripts to `src\` (`Shared/RoadNetwork`, `UI/MapRoadNames`, `UI/MapData` if 75 changed it)
    and pack; `verify_all`.

Every loop of the builder yields (moves every 25, sidewalks every 40, walls every 40, pavings every 2, buildings
every 3, trees every 10, bays every 50, the ground per tile, the roads per chain, the budget's sums every 200 points and
per drop, the check per chain).

## 12. Undo order

1. `C.run("72_district_NH.lua", "undo")`: its folders, StopSignsNHT / SignalsNHT where the record holds the flat's, the
   43 new road folders (Broadway's five only while the flat's are in the record) gone; everything in
   `MXRemoved.DistrictNHZ1c` put back where it stood (the flat Bowline as it was laid: nothing laid again); the ground
   pasted back. Safe to run twice.
2. Copy `pre\Z1c\layouts\west.lua` back over `layouts\west.lua`.
3. `60_world` "net" (west), **then the rural's "net" again (trap 1)**, the pole sync; "slip"; read back.
4. `45_signals` "apply" (west); `73_road_fixes.lua` "apply" "lanes". 5. `75_map` "apply" (west), **then the east's
   (trap 2)**; read back. 6. `80_ridewalls.lua` "apply"; `breakables.lua`. 7. `67_quests_cities.lua` "check".
8. The traffic gate.

## 13. What only the place or a play test shows

- How 40_roads lays the graded decks (chords on bends as triangle wedges, stop lines and lamps on slopes, the bridge's
  deck and the embankment's), and the decks' real part count (the budget forecast counts them by 40_roads' rule).
- Driving: Chandler Avenue's climb to the crest (7.7 % at most) and down the embankment, the bridge (no jump: the curves
  are too gentle to lift a car), the market's ramp at 8.9 %, the camera under the bridge on Broadway, AI cars and police
  on the slopes and over the bridge.
- The terrain as "terrain" writes it (voxel edges at the beds, the walls' middles, the cap by the sidewalks); 72 "check"
  samples it against the decks.
- How the Pack designs and the "harbor" kit buildings look on their terraces in Bowline's colours, the walls' and banks'
  look from the street, the paint of the bays on the pavings.
- The parts and lights in the place, and so how much of the optional tier stands (apply's report); frame time over the
  curved, climbing streets on low-end phones.
- Whether Studio's rays see the new pavings within apply's wait (else its report says so and "bays" paints them).
- 28 buildings stand on their terraces behind a wall or a bank, their fronts to the street over or under it (-8.8 ..
  +5.8): how they read from the street (a bluff's houses over their walls; the basin's under theirs).
- The 0.15 the lot's ground dips beside a sidewalk (15 buildings stand with an outline's edge in that strip, at most 0.2
  over the ground there) and the steps of at most 0.18 where two streets' sidewalks meet at a corner.

## 14. Choices I took (the recommended ones)

1. Broadway's line AND level kept (section 8): no quest re-apply, and the boulevard stays the calm spine at the bluff's
   foot; the height goes into the cross streets.
2. The over / under crossing: Chandler Avenue OVER Broadway on a bridge with an embankment, not a cutting (Broadway would
   have had to drop) and not under the Harbor Line (it does not cross the district).
3. Traffic: variant B as it stands (the same four streets).
4. Lots: one level per lot or terraces cut square to its long axis (at most 4, 72 studs at least), a level chosen per
   terrace for the least wall (a wall's cost 3 + its height a stud, a bank's or thick sidewalk's 1 + 0.4 x); the market
   fixed at -12, the Quarterdeck at +6.
5. The budget in two tiers: a firm tier that never adds parts to any circle over the flat's (a margin of 120), and an
   optional tier up to 900 over (built only where the place has room).
6. Buildings: the catalogue's Pack first (bigger first), then the city kit (look "harbor", 3 .. 5 storeys, cap 75), at
   most 9 a court, 4 a yard, 2 a car park or garden, none in the square or the pocket parks; the optional tier never on a
   tree or a bench.
7. Walls Sandstone (168, 146, 120), abutments Slate (112, 106, 100), the Quarterdeck granite, car parks and the market
   asphalt; the capstan a stone drum with a brass barrel and eight bars.
8. A climbing sidewalk piece with offset ends as two triangles (section 4); a lot's ground eased 0.15 under its sidewalk.
9. The bays painted once rays see the pavings (a wait in apply; a "bays" mode when the rays were late).

## 15. Not 1:1 (one line each)

- THE CHANDLER BRIDGE: Sea Fan put a street under another in a cutting; here the boulevard stays at grade and the cross
  street climbs over it on an embankment with stone abutments and railed walks.
- THE MARKET: Starburst sank a car park and a court; Bowline's is a walled trading court at -12 with two kit market halls
  and a long ramp from the street.
- THE QUARTERDECK: Sea Fan's raised square has a fountain and a coral sculpture; Bowline's is granite with a ship's
  capstan, reached from its climbing streets.
- THE BLUFF: Highstep climbs by terraces and switchbacks; Bowline's bowed grid runs straight over its bluff, the lots
  stepping down beside the streets in walled terraces.
- THE BASIN: the docks side of Broadway dips round Grove Avenue's south half, the market in its lowest yard.

## 16. Left out, and why

- No lamp under the bridge (no new Light instance; the lamps of Broadway and Chandler keep 50 off the crossing, so the
  60 studs under the deck are lit only from either side) and none inside the market (open to the sky).
- No steps or stairs between terraces or from a street up to a lot behind a wall: the terraces meet by walls and paved
  banks only (not planned: a new kind of piece, and the walls are the ride-wall pass's solid bodies).
- No buildings in the square, the pocket parks or on the bridge's corners; the Pack's two towers (05, 08) stay out of
  this low quarter; the flat's 160 small buildings are not kept under the scale rule (the user: "less buildings").
- How much of the optional tier stands is the place's (apply's measure), not fixed here.
- Sidewalks: 0 pieces left out (the flat left 8 slivers at shallow T's): 705 ring pieces (27 of them triangles where a
  lot's corner closes), 20 pulled back off a deck.
