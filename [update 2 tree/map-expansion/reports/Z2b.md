# Z2b: Jackpot City's south half re-laid as a star, "Starburst", WITH ITS RELIEF (contract Zb; revised for G1 and H1, 2026-11-23)

Files only. Nothing has been run in any Studio, nothing pushed. Three pictures: `reports\Z2b_relief.png` (NEW: the plan
coloured by the ground's height with contour lines every 2 studs, the walls, four street profiles, a cross-section with a
car for scale), `reports\Z2b_plan.png` (today beside the re-laid district, one scale) and `reports\Z2b_plan_big.png`.
Every name, number and choice here is mine (the subagent's), not the user's.

This is the REVISION asked for on 2026-11-23: the relief rule (contract G1: the user, "roads with depth as in like not make
every road flat. like make the city more complex") and the city kit (contract H1: every building that is not a catalogue
design is `78_citykit.lua`'s, never plain parts). The rules of the same day stand: buildings at their own scale, highways of
four 15-wide lanes, open mouths at highway junctions.

## 0. What changed from the flat design, and what stayed

**Stayed:** the plan (the star: Jackpot Circus, six avenues, the Crown and Golden Rings, the legs, the four lanes, 19
blocks), every chain's line in plan, every width, every junction and who gives way at it, the traffic sets, the Strip's
line AND level (NEON MILE's ten gates: the Strip, the circus and their junctions at 0), the seams and everything outside.

**Changed:**
- **every street has a height** (section 3): 68.8 % of the 10,571 studs of new street are on a grade or a vertical curve,
  the streets span 27.7 studs (-12.0 .. +15.7); five pieces a driver meets (THE CREST, THE CAUSEWAY, THE PIT, THE MOUND,
  THE KICKER) and THE WELL;
- the straight streets are cut in short pieces so their heights can follow the ground (the avenues 38 + 8 x 19 + 6 x 15,
  Spade Street 32 + 21 x 10.4, Club Street 32 + 11 x 10, the lanes 32 + 17 x 10): **353 new nodes (was 210)**; the junction
  marks and tucks found again on them (the same tucks);
- **the ground is the layout's own** (`W.Z2b.groundAt`, which `W.height` asks first inside the seams): every lot at its
  own level, every sidewalk and deck with its street; `72_district_J.lua` "terrain" writes it from y -28 to 28;
- every sidewalk piece follows its street (a sloped rectangle one tilted box, a sloped mitred piece two of lib's triangles);
  **360 retaining wall pieces in 38 runs** wherever a lot is more than a step (1 stud) off its sidewalk;
- **the buildings**: 64 (was 120): 28 of 57_fill's Pack at x0.63 .. 0.93 and **36 of the city kit's** (78_citykit.lua,
  look "casino", on its 7.5 grid, storeys of 15, doors 7.5); no Prefab, no building of plain parts; a building fronts a
  street only where that street is within a step of its lot (its door at its street's level); no building on the seams
  but catalogue designs (the budget);
- the island: the Lucky Star on THE MOUND (+6), its lamps on the plaza, its palms round it.

## 1. The district and why

The south half of the Jackpot grid, 4 of its 10 blocks (40 %), inside the SEAMS: AvWest (x -300), the wide street
(z -5,480), AvEast (x 1,300), street 0 (z -4,200). Contiguous, at the grid's south edge, the fewest fixed things inside
(the bank, the stores, ACE, DICE, the TAKEN lots, the Skyway and LONG ODDS all lie outside; only NEON MILE's four gates
over the Strip lie inside, and the Strip keeps its line and level under them). The seams stand as they are, at their
level; the district meets them only at the four junctions it met before.

## 2. The plan: a STAR (unchanged in plan)

JACKPOT CIRCUS (radius 130, 40 wide) on the old crossing (400, -4,840); SIX AVENUES at unequal angles (the Strip north and
south, 52, the spine; Ace, King, Queen and Jack Avenue at 56, 122, 236, 302 degrees, 36); the CROWN RING (radius 320, 36)
and the GOLDEN RING (radius 500, 36, the rim); past the rim Diamond and Heart Lane hook round into Spade Street, Chip and
Token Lane run to turning courts; the legs Spade Street (east) and Club Street (west) on the old cross street's line.
37 new chains, 10,571 studs, 21 junctions (6 on the circus, 13 crossings, 2 T's), the Strip north laid again from its joint
(400, -5,382). 19 blocks: 9 courts, 5 car parks, 3 gardens, 1 yard, the island. 7 groups round paved courts (four U, two L,
one pair).

## 3. THE RELIEF (contract G1)

**The shape** (`tools\z2b_heights.py`): two of the district's own between its level edges:
- **THE CREST**, a hill east of the Strip, 15.8 high at (880, -4,880), cos^2 flanks (410 / 360 studs west / east, 560 /
  640 north / south);
- **THE WASH**, a hollow west of it, 11 deep at (-20, -4,800) (222 / 350 west / east, 560 north and south).
Both are 0 on the Strip and its sidewalks, on every seam and its sidewalks, and round the circus (a level plaza out to
radius 160, easing in to 330).

**The heights** (`z2b_gen.py` with the solver in `z2b_heights.py`): every junction node takes the shape's height and every
road is level across it (the node's neighbours on every chain at its height: 68 of 68 such points); each line of chains
(those meeting end to end joined) is drawn to the shape under two limits: no grade over its class (streets 8 %, lanes 10 %;
kept 0.5 under), no change of grade over 3 % at a joint (kept at 2.8: a vertical curve of several pieces), but at THE
KICKER's crest. Overrides: THE CAUSEWAY (the Crown Ring's west half level at 0), the Club Street T at -5 (its leg climbs
from it to AvWest's level), THE WELL, THE KICKER. Each leg's last 40 studs before its seam level at 0 (the rule's point 5).

**The streets:** 68.8 % of the street length graded; heights -12.0 .. +15.7 (a span of 27.7). Each: the Golden Ring -8.6 ..
15.7 (steepest 5.7 %), the Crown Ring 0 .. 10.5 (5.6 %), Spade Street 0 .. 15.5 (7.5 %), Club Street -5.0 .. 0 (7.6 %),
Ace Avenue 0 .. 9.2, King Avenue 0 .. 8.2, Queen Avenue -6.8 .. 0, Jack Avenue -5.4 .. 0 (each 7.5 %), Diamond Lane 2.0 ..
9.1 and Heart Lane 1.8 .. 8.1 (2.8 %), Chip Lane -4.7 .. 1.6 (9.6 %), Token Lane -12.0 .. -6.7 (6.6 %); the Strip and the
circus level at 0. No two parallel neighbours share a profile: the rings (concentric) climb the crest at different radii
and only the Crown Ring holds level over the wash; the twin hooks differ (the crest is north of the leg's line).

**The pieces, each a thing a driver meets, each on a through street** (the relief picture names them):
1. **THE CREST** (a hill street: a climb, a crest, a descent): the Golden Ring, a through street, climbs from the Strip
   north (0) over the hill to its crest at Spade Street's T (15.5) and down to the Strip south (0); Spade Street climbs to
   it from AvEast (0) at 7.5 %. The block inside the rim there (mid1, a car park) is a terrace at 14.8; the two outside
   (en, es) lie at 2.6 / 2.8 under retaining walls up to 16 high.
2. **THE CAUSEWAY** (a street on an embankment over lower ground, with ramps down to it): the Crown Ring's west half, a
   through street, level at 0 across the wash while the ground beside it falls to -9.9; Queen and Jack Avenue run down
   from its junctions into the wash, and THE PIT's ramp leaves its inner sidewalk.
3. **THE PIT** (a sunken court with a ramp): the car park between Queen and Jack Avenue (in4) sunk to -8 (its paving
   -7.4) under every street round it, walls on all sides, a straight ramp 24 wide down from the causeway's sidewalk (11
   pieces of 10, 9.5 % at most, a vertical curve at each end), a wall along each of its sides.
4. **THE MOUND** (a raised square a car reaches by a ramp; a spiral ramp between two levels): the circus' island (the
   circus is the Strip's through way) raised round the Lucky Star: a plaza of radius 58 at +6 in a stone ring wall, a
   spiral ramp 24 wide (radius 61 .. 85) climbing 6 at 9 % from the island's paving round 60 degrees to a level landing
   that opens onto the plaza. The Lucky Star stands on the plaza (its star 162 over the circus), seen from every avenue.
5. **THE KICKER** (a crest meant to lift a fast car): on Chip Lane (a lane to its turning court), 40 studs up at 9.5 % to
   a sharp crest 111 studs from the rim (y 1.6; the grade changes 16.4 % there: the jump, the one change over 3 % in the
   district), then down at 7 .. 9 %; at 100 studs/s a car leaves the crest and lands about 17 studs on, at 150 about 38,
   on THE KICKER's run-out: five stripes painted across the lane past the crest (red, white) and the turning court beyond.
6. **THE WELL** (a sunken street and court): Token Lane runs down from the rim into a cutting to its turning court at
   -12, under the south-west block's lot (at -0.8) behind retaining walls up to 14.2 high.
No street passes over or under another (rule point 6): every crossing is a junction at one level. **The pointers' underpass
and viaduct were weighed and left:** 18 clear needs about 20 between the two roads, and between level junctions 170 ..
190 studs apart (the circus, the Crown Ring, the rim) a street at 8 % with 3 % vertical curves gains about 8; the long
arcs where it could are the Strip's own crossings, which keep their level for NEON MILE.

**The ground and the lots:** each lot is levelled at its own height: the level that keeps the most of its sidewalk ring
within a step of it (island 0, in0 0.8, in1 0.6, in2 0.8, in3 -0.4, in4 -8 (THE PIT), in5 -0.5, mid0 0.8, mid1 14.8, mid2
1.0, mid3 -0.8, mid4 -0.4, mid5 -0.6, ne 0.8, en 2.8, es 2.6, se 1.0, nw -0.9, sw -0.8). Where the lot is more than a
step off its sidewalk, a **retaining wall**: solid limestone, 5 thick on the lot's edge, from 1.2 under the lower ground to
1 over the higher top (a parapet), laid as one box per stretch (flat top and bottom: a stepped top where the street slopes);
**360 pieces in 38 runs, the tallest 16.1**; each run a Model in `Map.MXBuildings.DistrictJ` (the ride-wall pass measures
it as a building: no gap a wheel finds). Elsewhere the lot meets its sidewalk within a step (at most 1.2 with the kerb).

**The car:** the steepest grade 9.6 % (Chip Lane), streets 7.6 % at most, the ramps 9 / 9.5 %; every step a car drives
over is a kerb (0.4) or a lot's step (1.2 at most): under the car's 2.2 (`DriveConfig.MaxStep`); the joints' changes of
grade 2.8 % at most but THE KICKER's crest. (`world_reach` is the sky courses' hop maths: no hop here.)

## 4. The buildings (contracts F4 / the scale rule and H1 / the city kit)

**64 buildings** (`tools\z2b_fill.py`): **28 Pack designs** of 57_fill at x0.63 .. 0.93 (doors 6.3 .. 9.3): the towers on
Jackpot Circus, five, one to a wedge but THE PIT's (in0 120, in1 187, in2 187, in3 120, in5 187 high), rows on the
seams, the rings and the avenues where the lot takes one at its scale; **36 of the city kit's** (`78_citykit.lua`, contract
H1: `Kit.build({ name, w, d, storeys, style, look = "casino", seed, scale = 1 })`, footprints on its 7.5 grid (30 x 22.5 ..
45 x 37.5), storeys of 15, a door 7.5): the groups' wings and heads where no catalogue head fits, and the fronts where
neither a Pack design fits; **no Prefab** (108 .. 225 parts each), **no building of plain parts**, the House not used. A
building fronts a street only where that street is within a step of its lot along its whole front (its door at its
street's level: 61 fronts, 0 off). The seams keep catalogue designs only, with paved courts between (the budget). Every
building stands on its lot's paving (the layout's `base`), 1 clear of every wall.
- Groups (7): G1 U in mid0, G2 pair in mid2, G3 U in mid3, G4 L in mid4 (the kit's), G5 U in en (a Pack head,
  building_03), G6 U in nw (the kit's), G7 L in ne (a Pack head, building_04); each wing 4 short of its head's face.
- **The kit's budget at run time:** the offline count takes 60 parts for a two-storey kit building up to 30 x 37.5, 75 a
  bigger one, 90 for three storeys (the coordinator's estimate until `reports\H1.md`): 2,781 for the 36. "apply" asks
  `Kit.estimate` for each; if they come to more than the layout's `ZB.kitSlack` (1,000: what the densest circle has to
  spare, section 7) over that, the frontage kit buildings go, the last laid first, and are listed NOT BUILT. A missing
  `78_citykit.lua` = the 36 listed NOT BUILT (no other generator: as asked).

## 5. What goes, and where it is kept for undo (unchanged)

`72_district_J.lua` "clear" moves to `ServerStorage.MXRemoved.DistrictJ` (attribute MXParent) the road folders JSt1_0,
JSt1_1, JDriveW2, JCourtE2 and JStrip (laid again from its joint), the fill buildings, kerb palms, roadside trees and
sidewalk pieces whose middle stands inside the seams, and every thing of contract Z2 inside (by place, not by name: F4's
replacements in FillJ / StructJ go with the rest). "terrain" keeps the ground first (`MXRemoved.DistrictJ.Ground`, now y
-28 .. 28). The signal poles and stop signs are 45_signals' (the lit crossing in the middle goes; the district's 8 STOP
signs come; no new light).

## 6. The files

| File | What |
|---|---|
| `layouts\main_z2b.lua` | `layouts\main.lua` as built (never edited: SHA-256 44B96AA1..21EC1) + the block "CONTRACT Z2b" (its chains with their heights x, y, z; blocks with their levels; sidewalk pieces with their tops; the walls; THE MOUND, THE PIT, THE KICKER; the buildings with their base, the kit's style and seed; `ZB.kitSlack`; `ZB.groundAt`) + the ground hook in W.height (the gardens' grass rule replaced by `W.Z2b.groundAt`) + the spots and road names. **329,249 bytes, SHA-256 5B814821..9BCB5DED.** The switch `local ZB = { Traffic = true, Set = "A" }` |
| `pre\Z2b\layouts\main.lua` | the built layout, byte for byte (the undo's copy) |
| `72_district_J.lua` | the builder: dry / clear / terrain / roads / apply / check / undo (60,354 bytes, compiles, ASCII, LF): "terrain" -28 .. 28; "apply" the sloped sidewalks, pavings at their levels, the walls (Models), THE MOUND, THE PIT's ramp, THE KICKER's stripes, the buildings (catalogue clones and `Kit.build`, the kit's budget); "check" also the walls, the kit's scale rule, the terrain over each deck at its own height |
| `tools\z2b_data\main_z2b_traffic_B.lua`, `_C.lua` | the two fallbacks (only the set letter differs): SHA-256 0C94C44D.., 86A896DD.. |
| `tools\z2b_gen.py`, `z2b_heights.py` | the roads and their heights (the shape, the solver, the overrides) |
| `tools\z2b_blocks.py`, `z2b_relief.py` | the blocks; their levels, the sloped sidewalk pieces, the walls, the pieces, the ground (Python's copy of groundAt) |
| `tools\z2b_fill.py` | buildings (Pack and the kit's), groups, pavings, bays, trees, benches, the island |
| `tools\z2b_layout.py` | writes the layout and the two fallbacks |
| `tools\z2b_dump.luau`, `z2b_ground.luau` | the layout in Lune (all its asserts) as JSON; its ground (W.height) every 4 studs (`tools\z2b_data\z2b_ground.json`) |
| `tools\z2b_check.py`, `z2b_profiles.py` | the offline checks (section 7; last run `tools\z2b_check_last.txt`) |
| `tools\z2b_network.luau` | the network as 60_world writes it, proven on src (last run `tools\z2b_network_last.txt`); `[out] [layout A B C]` for another layout's |
| `tools\z2b_traffic.luau`, `z2b_traffic_sum.py` | the game's planner over seeds; the sums (`tools\z2b_traffic_last.txt`) |
| `tools\z2b_plan.py`, `z2b_relief_plot.py` | the pictures |

## 7. Every offline check, with its counts (`tools\z2b_check.py`: RESULT 0 failed)

1. **Chains:** the layout loads in Lune with all its own asserts (124 chains, 7 lit Jackpot junctions, 12 slip rows; both
   fallbacks the same); the longest chord on a curve 40.94; 34 of 34 roads that give way start under the deck that runs
   on (least depth 1.00); deck overlaps 84 pairs, all round a junction both use; JStrip laid again 1,200 north (5 lamp
   steps, 40 paint periods).
2. **Ground plan:** 32,768,000 raster points inside the seams, 0 holes; 19 sidewalk rings tiled exactly (768 kerb edges, 43
   corner triangles; laid as 744 pieces, in-line rectangles at one grade joined); 0 pieces or lots on a deck.
3. **Buildings:** 64; out of their lot 0; closer than 3 0; within 1 of a wall 0; **the scale rule: Pack 28 (x0.63 .. 0.93),
   Prefab 0, the city kit's 36 (x1 on its 7.5 grid), plain parts 0; doors 6.3 .. 9.3; under the rule 0** (the check works
   each door out from the set's smallest door at x1, and fails a kit spec off its grid); 61 fronts, 0 more than a step off
   their street; 7 groups at right angles round their courts.
4. **Props:** 141 trees, 18 benches, 8 lamps: all inside a lot, clear of the buildings and the walls.
5. **Fixed things:** the bank, both stores, ACE, DICE, the TAKEN lots outside; the Skyway 0 points inside; NEON MILE's ten
   gates each over a deck of the Strip (level at 0: unchanged), 26 inside its edge.
6. **Parts and lights within 1,024** (the model: the place file less what goes, plus Z2's plan, plus everything Starburst
   lays at its real part count, the kit's at the estimate above, sloped sidewalks as laid): **the most 11,236 parts at
   (412, -5,248), 129 lights at (316, -5,216): under 12,500 / 165** (1,264 parts to spare); Starburst lays about 8,961
   parts (buildings 3,670: Pack 889, the kit's 2,781) and 81 lights.
7. **The relief:** 68.8 % graded, span 27.7; no grade over its class; no change of grade over 3 % at any joint but THE
   KICKER's crest (16.4 %); 21 junctions, every road level across each (68 of 68 points); **the layout's ground (W.height in
   Lune, every 4 studs): 5,016 samples under the decks, 0 within 0.55 of a deck's top (the highest 0.60 under); 744 sidewalk
   pieces, 0 with the ground through their top; 17,980 lot points, 0 off their level**; walls on every one of the 415 lot
   edges more than a step off their sidewalk (in 360 pieces), each from 1.2 under the lower ground to 1 over the higher top;
   the Python copy of the ground and Lune's agree at 2,675 of 2,683 random points (8 on lots' very edges, under walls).

**`tools\z2b_network.luau`: RESULT 0 failed** (on `src` as it stands now: `RoadNetwork.lua` of 2026-11-23 01:34 EST with
Highstep's MX EAST, `Traffic.lua` of 2026-11-22 23:36 with the four-lane highways; both read at every run, nothing copied):
today's MX MAIN written again from the built layout, the same lines; old nodes 0 moved (3 gone inside); **353 new nodes,
every one reached**; old edges 6,133 of 6,139 the same (the 6 gone inside); **old approaches 12,266, control changed 0**;
the four seam junctions (direction, control, light phase) the same; slip sides 79 = 79; lit junctions 96 -> 95 (the old
crossing; no new light); set A 130 traffic edges on 11 chains, the shortest 10.03 (none under 6), every one continued at
both ends; B 88 (10.40); C 32 (29.88); the worst angle where traffic meets traffic 14.2 degrees.

## 8. AI traffic over the heights (the rule's point 6)

Set A (delivered), B and C as before (A: the Strip round Jackpot Circus and the east-west way Spade Street, the rim to Ace
Avenue, Ace Avenue, the circus, Queen Avenue, the rim to Club Street, Club Street). Over the relief the way climbs THE
CREST on Spade Street (to 15.5), crosses THE CAUSEWAY's junction at 0 and dips into THE WASH on Club Street (-5).
**The planner** (`tools\z2b_traffic.luau`: the game's own `Traffic.build` on the RoadNetwork as 60_world writes it, Lune,
the harness's stand-in Random: one seed is not Studio's, the share over the seeds is the measure), all on today's `src`
(its RoadNetwork of 2026-11-23 01:34 with Highstep read back: today's own odds rose with it, from 23 of 30 on the src of
2026-11-22 23:36), the flat design's network written again on the same src (`tools\z2b_out\flat_now\`), runs in
`tools\z2b_out\traffic_*.txt`, sums in `tools\z2b_traffic_last.txt`:

| network | seeds | every tour | within 3 attempts | cars (least .. most, mean) | tours | forced turns | seeds that dropped |
|---|---|---|---|---|---|---|---|
| **today's network** (src as it stands) | 30 | **29** | 21 | 2483 .. 2527, 2507 | 79 .. 89 | 0 | 20 (1 tour, at City 2's C2S5_600) |
| **Starburst FLAT, set A** (the design before the relief, the same src) | 30 | **30** | 25 | 2487 .. 2535, 2510 | 71 .. 95 | 0 | none |
| **Starburst WITH ITS RELIEF, set A** (delivered) | 30 | **30** | 23 | 2489 .. 2535, 2509 | 71 .. 95 | 0 | none |
| with its relief, set B | 10 | **10** | 10 | 2486 .. 2527, 2506 | 79 .. 90 | 0 | none |
| with its relief, set C | 10 | **10** | 5 | 2490 .. 2512, 2505 | 76 .. 89 | 0 | none |

**With its relief, set A schedules every tour in 30 of 30 seeds against the flat design's 30 and today's 29; within three attempts in 23 against 25 and 21; 0 forced turns in every run of every network.** Seed by seed the relief and the flat design plan the same number of cars and tours with the same drops in 22 of 30 seeds (the heights change only the edges' lengths a little). Where the relief's runs dropped a tour: none. The relief plans as the
flat design does: every tour in every seed, the same cars (2,509 against 2,510) and tours, 0 forced turns; within three
attempts in 2 seeds fewer (23 against 25; six attempts at most in both), the scheduler's own spread over slightly longer
edges. **The gate's figure to expect** is today's: 0 dropped, 0 forced turns, attempt 3 or less. Cars on the district's streets (flat / relief, the mean over the 30 runs): JStarN 1.40 / 1.40, JStarS 1.78 / 1.79, JStarCircus 1.41 / 1.41, JStarFeedE 0.72 / 0.73, JStarFeedW 0.35 / 0.35, JStrip 6.87 / 6.82.

**What the coordinator runs (region main, under the lock), after step 5 of the run order:** the gate `tools\g1_traffic.lua`
`run({ base = true })`: 0 dropped, 0 forced turns, attempt 3 or less; cars on JStarN, JStarS, JStarCircus, JStarFeedE / W,
JStarOutEmid / Wmid, JStarRayNEa / b, JStarRaySWa / b. If Studio's random numbers give a drop or a late attempt: copy
`tools\z2b_data\main_z2b_traffic_B.lua` over `layouts\main.lua`, 60_world "net" for main and the rural's "net" again, the
gate again; then `_C.lua` the same way.

## 9. Quests

- **NEON MILE** (`66_quests_mx.lua`, ACE): the Strip keeps its line and level (JStarN, JStarS and JStrip at 0, the circus
  and every junction on the Strip at 0), so its ten gates stand where they stand: **no quest's "apply" runs again**;
  `66_quests_mx.lua` "check" after the build (72's own "check" also stands a Deck under each of the four inside, nothing
  over them). The course still goes round half the circus (about 150 studs more), its clock unchanged.
- LONG ODDS, CHIP RUN, HOT STREAK, ISLAND HOP; the bank `jackpot`, the stores `jackpot1` / `jackpot2`: outside, untouched.

## 10. Not 1:1 (the nearest thing already in the game, and how this differs)

- **The district's plan** - Bowline (a turned, bowed grid): one centre, six radial avenues, two rings, wedge blocks.
- **Its relief** - Highstep (terraces on Summit's ridge, contour streets, switchbacks): Starburst's streets are not
  contours: a hill and a hollow under a star, its rings climbing over one and holding level over the other, its blocks
  levelled each at its own height behind walls.
- **THE CREST** - Halo City's terraced hill (round rings on a round hill): one ring crests a hill on one side only.
- **THE CAUSEWAY** - the Harbor Line / the Skyway (decks on piers over streets): a ring held level on an embankment over a
  hollow, its blocks sunk beside it.
- **THE PIT** - Z2's parking deck (a raised deck): a car park sunk 8 under all its streets, one ramp down.
- **THE MOUND** - Z1's podium with a ramp to its roof: a round plaza in a traffic circle, a spiral ramp, a landmark on it.
- **THE KICKER** - the map's ramps and the jump gates (stunt pieces): a crest in a lane's own profile, a painted run-out.
- **The retaining walls** - Highstep's terrace walls (33 high, piers): low to tall walls of every lot off its street.
- **The Lucky Star** - Z2's pylon and the Needle; **Jackpot Circus** - Z2's circles; **the rings**, **the hooks**, **the
  turning courts**, **the court groups**, **the circus towers**, **the benches**: as in the flat design's list (the plan is
  unchanged).

## 11. Run order (planning session; region main: `_G.MX_MAIN = true`, `_G.MX_REGION = "main"`; under the lock)

0. **`78_citykit.lua` must stand in the folder first** (contract H1: `78_citykit.lua`, mode "lib"); without it "apply"
   builds every catalogue design and lists the 36 kit buildings NOT BUILT.
1. `pre\Z2b\layouts\main.lua` is the built layout (SHA-256 44B96AA1..21EC1). **If `layouts\main.lua` no longer has that SHA,
   stop:** `main_z2b.lua` is that file plus Starburst. Else copy `layouts\main_z2b.lua` over `layouts\main.lua`. (The proof
   and the planner ran on `src\Shared\RoadNetwork.lua` SHA-256 065C3411.. (2026-11-23 01:34 EST) and `Traffic.lua`
   7ADF4025..: if either changed, run `tools\z2b_network.luau` and the planner again.)
2. `C.run("72_district_J.lua", "dry")`: road folders 5, the fill buildings etc. inside, "other things standing inside" none
   or each looked at; the kit "found".
3. `"clear"`, then **`"terrain"` (y -28 .. 28 now; per 256 tile, yielding)**, then `"roads"` (37 chains + JStrip, one
   40_roads "apply" each, waited for: they lay their decks at their heights).
4. `60_world.lua` "net", then "slip" for main; **trap 1: the rural's "net" again**; read `Shared/RoadNetwork` back.
5. `45_signals.lua` "apply" for main (the district's 8 STOP signs at their junctions' heights).
6. `72_district_J.lua` "apply": read its notes (the kit's budget line) and NOT BUILT lines.
7. `75_map.lua` "apply" for main, **trap 2: then the east's "apply" again**.
8. `80_ridewalls.lua` (its MORE list names DistrictJ: the buildings and the 38 wall runs), then `build\map\breakables.lua`.
9. `72_district_J.lua` "check" (RESULT 0 things to look at: chains laid, nothing on a deck, no terrain over a deck at its
   height, NEON MILE's four gates, props on the ground, the scale rule, the walls standing, the most within 1,024),
   `66_quests_mx.lua` "check", the traffic gate (section 8).
10. Read back to `src\`: `Shared/RoadNetwork`, `UI/MapRoadNames` (and `UI/MapData`); `verify_all`.

**Never while Starburst stands:** `57_fill.lua` for J, `50_sidewalks.lua` for main, `10_clear.lua` for the mainland,
`71_structure_J.lua` "apply" / "undo"; nor `20_terrain.lua` "apply" over the district (it would write the mainland's flat
ground back: run 72's "terrain" after it).
**Junctions with a highway:** none added, none changed; the one at the edge, MesaRoadStub1's end at MXJ_1300_m5480 (the
seams' north-east corner), stands untouched: the open-mouth fix may run there before or after this build.
**With F4 (`76_scale_fix.lua`):** its folder list does not name DistrictJ; whatever it put in FillJ / StructJ inside the
seams goes with "clear" (by place).

## 12. Undo order

1. `72_district_J.lua` "undo" (its folders gone, the new chains' folders and the new JStrip gone, everything in
   `MXRemoved.DistrictJ` back, the ground pasted back y -28 .. 28).
2. `pre\Z2b\layouts\main.lua` back over `layouts\main.lua`.
3. `60_world.lua` "net" + "slip" for main; **the rural's "net" again**; read back.
4. `45_signals.lua` "apply" for main. 5. `75_map.lua` "apply" for main, **then the east's again**; read back.
6. Ride walls (the MORE line may stay), breakables. 7. `71_structure_J.lua` "check", `66_quests_mx.lua` "check", the gate,
   `verify_all`.

## 13. What cannot be checked offline

The look of all of it; the voxel steps behind the walls (the walls are 5 thick to hide a 4-stud voxel's step); 40_roads'
decks, lamps, paint and terrain caps on the slopes (its `L.quad` tilts a box on a straight slope and makes two triangles on
a sloped curve; its lamps stand at their section's height); the tilted sidewalk boxes and lib's triangles in place
(written and checked by reading); the city kit's buildings (`78_citykit.lua` is another agent's: its real part counts, by
`Kit.estimate` at run time); the catalogue designs' outlines on their levels; THE MOUND's ramp and THE PIT's ramp as a
car drives them; THE KICKER's flight at real speed; the planner with Studio's Random; the ride-wall pass on the wall runs;
phones.

## 14. Choices I took

The south half; the star (unchanged); the Strip level for NEON MILE; THE CREST east and THE WASH west of it (so the Strip
runs in the valley between them and the rings climb one and cross the other); THE CAUSEWAY level at 0; the Club Street T at
-5 (the leg's 110 studs to AvWest's level); THE PIT in the inner wedge between Queen and Jack Avenue; THE MOUND round the
Lucky Star (the circus itself stays level with the Strip); THE KICKER on Chip Lane (a dead end: the court is its run-out,
no traffic meets the landing); THE WELL on Token Lane; each lot's level (the most of its ring within a step), walls 5 thick
with a 1-stud parapet, a step of up to 1 with no wall; fronts only within a step of their street; no Prefab; the seams'
fronts catalogue only; the kit's look "casino", 2 storeys for the fronts, 3 for the heads; `ZB.kitSlack` 1,000; names
(Starburst, THE CREST, THE WASH, THE CAUSEWAY, THE PIT, THE MOUND, THE KICKER, THE WELL and the streets of the flat design).

**Left out:** the underpass and the viaduct (section 3: no room between level junctions for 18 clear); a sloped lot (each
lot level by the rule; terraces inside a lot); kerb trees; parked cars; water jets in the fountain; Prefabs and the
House; kit buildings on the seams (the budget); a fifth tower in THE PIT's wedge.
