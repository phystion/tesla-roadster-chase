# Z5 phase 1: HALO CITY's east side re-laid as "DOUBLE HELIX". DESIGN NOTE (2026-11-24, files only)

Picture: **`reports\Z5_plan.png`** (3000 x 2190; drawn to scale from the numbers below by `tools\z5_data\z5_plan.py`).
Nothing is built, staged or pushed: no Studio, no `src\`, no builder, no layout. Phase 1 stops here.
**Every name, number, outline and choice in this note is the Z5 designer's unless a line says (contract) or (measured
from a file). An estimate is marked ESTIMATE; nothing here was measured in the place.**

## 1. The idea, in five lines
1. Two new boulevards, CYAN WAY and MAGENTA WAY, wind round each other like a strand of DNA along an arc round the
   east side of the core, from a fork on the Outer Avenue's north side to a fork on its south side.
2. Where they meet they do not join: **four times one climbs over the other on a bridge** (one 15 over the ground on
   a bank, the other 9 under it in a cutting, 22 studs clear), and they take turns at being the upper one.
3. The standing main boulevard (AeroEast) keeps its line and its level and crosses both at ground level in the widest
   lens, which is the district's furnished square, HALO GREEN, with an upright ring a car can fly through.
4. Two "rungs" join the boulevards across the two neighbouring lenses, and four lanes each pass one bridge at ground
   level, so a driver can change boulevard at every crossing without a junction on the bridge.
5. Only Halo City could have it: it is the city of rings and of the Spire's helix, and ROADSTER LABS is next door;
   from above it reads as a double helix, from the seat as a road that keeps going over and under itself.

Not a fifth copy: Bowline is a turned grid, Starburst a star round a circus, Sea Fan crescents round a lagoon,
Highstep terraces with switchbacks, and Halo City's own core concentric hexagons on a hill. This has no grid, no
circus, no ring street and no terrace: two lines and their crossings.

## 2. Where, how much, and why there
- **The district: everything east of the core between the two Outer Avenue junctions and the beltway**
  (x 11,628 .. 12,865, z -6,137 .. -3,103, less the corners the beltway cuts). Its edge (the red line of the picture):
  the beltway's centre line on the north, east and south; on the west a line one row of standing buildings (150
  studs) off the streets that stay: x 11,628 beside the two links, then (11463, -5136), (11718, -4989),
  (11718, -4099), (11463, -3952) beside the two radial boulevards and Shore Drive.
- **Size:** 3.31 M square studs of the 10.9 M inside the beltway (30 %). In blocks: the outer city has 20 (4 in
  each end strip, 6 between Shore Drive and the Outer Avenue, 6 between the Outer Avenue and the beltway); the
  district takes 8 of them (the east strip's 4, the two east ring blocks, the two east inner blocks) = 40 % of the
  outer city, 25 % if the core's 12 small blocks are counted too. One piece.
- **Why the east:** (1) no quest person, course, ring or token lies in it or within 340 studs of it (all of Halo
  City's stand on the hill: section 4); (2) no bank, store or landmark; (3) it meets the standing city at only four
  places (the two Outer Avenue junctions, AeroEast at Shore Drive, AeroEast at the beltway's east junction); (4) the
  west side is the way in from Jackpot City (the West Gate, the Sky Ferry's low stop), the north and south sides are
  only 800 deep; (5) it is the side of the LABS (Lighthouse Road leaves the beltway's east side). Its ground is flat
  grass at -0.2 today (City 2's `W.height` outside radius 600: (measured from a file)), so all the relief is new.

## 3. What goes, what stays
**Goes (to the builder's record, for undo; nothing deleted):**
| what | how much | from |
|---|---|---|
| the Outer Avenue east of the two forks (chains `OuterN`, `OuterS` from x 11,674 round to AeroEast) | 1,697 + 1,697 studs | `src\Shared\RoadNetwork.lua` |
| the east avenue (`Av9800N`, `Av9800S`, x 11,848) | 1,126 + 1,126 | the same |
| two short streets (`St0E`, `St1152E`) | 450 + 450 | the same |
| in all | **6,546 studs of level, straight street** | |
| standing buildings (`Map.City2Buildings.Outer`) whose middle or a corner lies inside the edge | **47** (three of them straddle the west edge: at (11609, -5557), (11620, -5808), (11486, -5276)), about 1,440 parts | `UI/MapData`'s City 2 footprints, matched to `55_buildings.lua` |
| the lights' poles at the two crossings of AeroEast (8 poles), the stop signs and lamps of the streets above, the grove trees between them | counts: to measure | |

**Laid again in the same place:** AeroEast from Shore Drive (C2H3, x 11,568) to the beltway (C2JE, x 12,898): the same
line, 52 wide, level 0; its two lit crossings move from x 11,848 / 12,298 to x 12,092 / 12,484 (where the two
boulevards cross it) and keep their names (section 4).
**Stays, part for part:** everything outside the edge; the beltway and all on it; the first 196 studs of the Outer
Avenue east of each junction (the two forks stand on its old line: they are its new ends); the row of standing
buildings along Link 2, Radial 2, Shore Drive, Radial 4 and Link 4 (5 buildings within 230 of the edge: a Lower one
at (11491, -4800), Shore ones at (11432, -5063), (11636, -4424), (11432, -4025), an Outer one at (11402, -5896)); the core.

## 4. The fixed things (coordinates from the files named; each to be proved offline in phase 2)
| thing | where | nearest the district |
|---|---|---|
| the beltway (`BeltN`, `BeltS`: highway, 66 wide, four lanes) and its inner barrier | centre line x 12,898 on the east; the district's edge | no new deck within 246 of its centre line (Cape Lane; the boulevards 284 and 348), no building within 49 |
| its east junction `C2JE` (AeroEast's opening in the inner barrier) | (12898, -4544) | AeroEast ends there as today |
| Cape Road's exit + merge (`C2BN_66`) | (12898, -4776.64), outer side | untouched |
| Lighthouse Road's exit + merge (`C2BS_04`), the way to ROADSTER LABS (12178, -1910) | (12898, -4152.97), outer side | untouched |
| North Coast Road `C2BN_34`, Upland Road `C2BN_18`, Mill Road `C2BS_50`, Orchard Road `C2BS_63` | (10948, -6170), (9505, -5843.58), (9398.94, -3325.97), (8998, -4126.42) | far |
| the Halo Spur's join `C2BS_33`, Mesa Road at the west junction `C2JW` | (10948, -3070), (8998, -4544) | far |
| the four link openings in the beltway's inner barrier | (10418 / 11478, -6170), (10418 / 11478, -3070) | the east two are 150 outside the edge |
| **the Halo Bridge's landing** | no longer at Halo City: `MXHB_01` (8900, 2050) on the mainland's south shore (the city was moved by (+2048, -5120), the bridge stayed) | 6,500 away |
| ARIA (`spot_spire`) | (10878, 32.36, -4544), on the Spire's plaza | 832 |
| THREAD THE NEEDLE: its start and eight rings round the Spire | start (10873, 32.36, -4520); rings within 95 of (10948, -4544), y 52 .. 136 | 730+ |
| HALO LAP: its start and six rings over the raised Halo (y 47.4) | start (10873, 32.36, -4568); rings (10518, -4544), (10733, -4916.39), (11163, -4916.39), **(11378, -4544)**, (11163, -4171.61), (10733, -4171.61) | **340** (the east ring) |
| SKY FERRY: its two stops and the Spire deck's zone | (10360, 60, -4544), (10858, 120.4, -4544), (10948, 126.4, -4544) | 846 |
| PIPER, ZED and their five quests (BALLOON STAIR, SUMMIT RUN, POP FESTIVAL, FULL CHARGE, BORDER RUN) | at the balloon field, the charge plaza and the mountain (x 4,300 .. 4,800): they did not move with the city | not in Halo City |
| the lights' list: the two lit crossings inside the district | `C2G9800_576` (11848, -4544), `C2G10250_576` (12298, -4544): 34th and 35th of `RoadNetwork.Signals` | they keep their names and places in the list and become the crossings at (12092, -4544) and (12484, -4544): no junction is added or dropped, so no other pole's timing moves; `_G.MXSYNCPOLES()` runs after the "net" all the same; Downtown's `C2` (6th) is never touched |
| the standing junctions at the seams | `C2G9430_m550` (11478, -5670), `C2G9430_1702` (11478, -3418), `C2H3` (11568, -4544, lit), `C2H2` (11258, -5080.94), `C2H4` (11258, -4007.06) | 150 .. 212 outside the edge; none changes |
| two landmarks by Shore Drive: Labs Launch (a kicker), Sky Docks | about (11457, -5036) and (11470, -4040) (they pick their own free spot: to measure) | about 90 and 73 outside the edge |
| the wall, the tunnel | the world's border and the Summit Tunnel (x 3,620 .. 4,080) | far |
| the budget | within 1,024: at most 12,500 parts, 165 lights | section 7 |

Two things the contract's words do not fit today, said plainly: **Halo City has no sidewalks at all** (`city2\NOTES.md`,
and the pedestrians' note in `CLAUDE.md`), so no quest person stands on one (ARIA stands on the Spire's plaza); and
no quest person or course of Halo City needs moving for this district.

## 5. The streets
The helix's own middle line is an arc of radius 1,340 round the Spire (10948, -4544). Stations along it, north of
AeroEast: the south fork -1,337, GARDEN BRIDGE -875, CAPE BRIDGE -330, AeroEast 0, LAB BRIDGE +310, DOCK BRIDGE +850,
the north fork +1,337. Between two neighbours each boulevard is ONE round arc that leaves the middle line at 63
degrees, so a lens is 0.61 of its length wide and its arcs have a radius of 0.56 of its length. The five lenses
(length x width between centre lines): 462 x 283, 545 x 334, **640 x 392 (the green)**, 540 x 331, 487 x 298: no two
alike. The two boulevards cross each other at 55 .. 56 degrees.

| street | kind, width | length | levels | grades | bends |
|---|---|---|---|---|---|
| CYAN WAY (new; AI traffic) | boulevard, 52, four lanes | 3,341 | -9 .. +15 | steepest 5.8 % (the four ramps beside the two rungs); 77 % of it on a grade (2,557) | tightest radius 219 |
| MAGENTA WAY (new; AI traffic) | boulevard, 52, four lanes | 3,261 | -9 .. +15 | steepest 5.8 % (CAPE BRIDGE down to AeroEast); 76 % on a grade (2,477) | tightest radius 250 |
| AeroEast (stays: same line, same level; AI traffic as today) | boulevard, 52 | 1,330 | 0 | level | straight |
| the Outer Avenue's two first stretches (stay) | street, 40 | 196 + 196 | 0 | level | straight |
| NORTH RUNG, SOUTH RUNG (new) | street, 36 | 331, 334 | +3 | level, across a lens court raised 3 | straight, each pointing at the Spire |
| LAB LANE (new): AeroEast's north side (11902, -4544) round the Spire's side of LAB BRIDGE to the North Rung's west end | lane, 24 | 525 | 0 .. +3 | 1.3 % | radius 544 |
| CAPE LANE (new): AeroEast's south side (12634, -4544) round the beltway's side of CAPE BRIDGE to the South Rung's east end | lane, 24 | 801 | 0 .. +3 | 0.8 % | radius 554 |
| DOCK LANE (new): the North Rung's east end round the beltway's side of DOCK BRIDGE to a landing on Cyan Way | lane, 24 | 683 | +3 .. 0 .. -5.9 | 2.0 % | radius 245 |
| GARDEN LANE (new): the South Rung's west end round the Spire's side of GARDEN BRIDGE to a landing on Magenta Way | lane, 24 | 571 | +3 .. 0 .. -5.8 | 2.4 % | radius 193 |
| **in all** | | **11,571** | **-9 .. +15 (24 studs)** | **63 % on a grade (7,295); 79 % on a grade or a curve (9,183)** | |

**Where each boulevard is level** (every junction and bridge is a level stretch; between them one straight grade with
a vertical curve of 0.25 % a stud at each end, Bowline's rule):
| | south fork | (Garden Lane) | GARDEN BRIDGE | South Rung | CAPE BRIDGE | AeroEast | LAB BRIDGE | North Rung | DOCK BRIDGE | (Dock Lane) | north fork |
|---|---|---|---|---|---|---|---|---|---|---|---|
| Cyan Way | 0 | | **+15 (over)** | +3 | -9 (under) | 0 | **+15 (over)** | +3 | -9 (under) | -5.9 | 0 |
| Magenta Way | 0 | -5.8 | -9 (under) | +3 | **+15 (over)** | 0 | -9 (under) | +3 | **+15 (over)** | | 0 |
| level for | 60 | 46 | 100 | 66 | 100 | 86 | 100 | 66 | 100 | 46 | 60 |

**The four bridges** (north to south): DOCK BRIDGE (12027, -5338) Magenta over Cyan; LAB BRIDGE (12252, -4851) Cyan
over Magenta; CAPE BRIDGE (12248, -4217) Magenta over Cyan; GARDEN BRIDGE (12012, -3730) Cyan over Magenta. Each:
the upper deck's top at 15.4 and its underside at 13.4, the lower deck's top at -8.6: **22.0 clear** (the rule: 18);
a deck 80 wide (road + two walks) spans 97 along the upper boulevard; no shared node in the road data (not a
junction); parapets on the upper walks; an abutment each side of the lower boulevard. No lamp under a bridge.
**The two forks** (11674, -5670) and (11674, -3418): the Outer Avenue arrives heading east; Cyan Way bears off 30
degrees to the outer side, Magenta Way turns 96 degrees toward the inner side: a T, the avenue and Cyan Way as the
through line. Both level at 0 for 60 studs.

**G1, the relief rule, point by point:** 63 % of the street length on a grade (the rule: 40 %; this contract: half on
a grade or a curve: 79 %); span 24.0 studs (the rule: 24); the two boulevards are each other's mirror in height and
never share a profile; four kinds of piece, each on a through street and each four times: a hill street (every
bridge is a crest reached by a climb of 300+ studs), a street that passes under another, a street on a bank over
lower ground, a street in a cutting; plus the two raised rung courts. Boulevards 5.8 % at most (the rule's 6), lanes
2.4 % (10), no ramp over 8 %, **no crest meant as a jump** (each bridge is level for 100 studs). The edges keep their
level: both forks, AeroEast and the Outer Avenue's stretches are at 0.
**Banks and walls (the Bowline lesson):** where a boulevard is off the ground its sides are sloped ground (1 up for
2 across, terrain: no part, no wall foot) wherever 40 studs of room exist; a retaining wall only where a lot comes
nearer and at the bridges' abutments, and then **8 thick (two voxel steps), the ground's step placed 4 inside its
back face, its foot 1.2 under the lower side**: thicker than one 4-stud step, so no voxel lump can show at its foot.

## 6. Blocks, the square, buildings
- **About 26 blocks, none a rectangle:** five lens interiors (the green, two rung courts, two tip gardens), the
  pockets inside the four lanes' bows (a paved court with three buildings round it in each), the wedges beside every
  bridge (car parks and gardens: no building stands on a bank), and the two bands toward the core and the beltway
  (the big buildings, their backs to the standing rows and to the beltway).
- **HALO GREEN, the square:** the widest lens, both sides of AeroEast between the two boulevards (392 x 250 of open
  ground at level 0): lawn and paths, benches, a fountain, lamps within today's count, and **THE RING**: an upright
  ring about 110 across standing astride AeroEast at (12288, -4544), its lowest part under the deck, a cyan line
  round its rim (the Spire's): cars drive through it, a flying car can thread it. Built from parts as a solid
  landmark (about 28), as the West Gate's arch is; every bench, lamp and planter crashable.
- **Buildings: from what exists, 74 in the picture** (an indicative placing at true size by `z5_design.py`: fronts to
  their street, 14 clear of a walk, off every bank; phase 2 plans them lot by lot):
  | kind | how many | scale / size | doors | parts |
  |---|---|---|---|---|
  | the city's catalogue, `MapProps.Buildings.Pack` | 37: building_02 x 7, _01 x 6, _03 x 6, _05 x 4, _08 x 4, _07 x 4, _04 x 3, _06 x 2, _12 x 1 | x0.62 .. 0.70 (the rule: 0.62 or more): 83 x 113 to 150 x 81, 52 .. 191 tall | 6.6 .. 7.5 (building_02 and _12 have no door part) | 1,060 |
  | the city kit `78_citykit.lua`, look "halo" | 37: 18 of three storeys, 11 of four, 7 of five, 1 of six; 18 of them in six groups of three round a paved court (the L / U groups) | 30 x 37.5 to 60 x 45 on the kit's 7.5 grid, x1 | 7.5 | 2,775 at a part cap of 75 (4,028 at the kit's own caps) |
  | the catalogue's small Prefab towers (M, G at x0.9+) | 0 firm; up to 4 as an optional tier at the forks and the green if the place has room | 29 x 29 x 70, 35 x 40 x 94 | 10.2+ | 108 / 109 each |
  No part-built building body. The tall ones (building_05, _08: 185 .. 191 at x0.66) stand on AeroEast and on the
  boulevards' outer sides, so the helix runs between towers.
- **The look "halo": one data row for `Kit.Looks`** (nothing else in the kit changes; an unknown look falls back to
  "town", so the row must be in before any build). Proposal, in the table's own fields: storeys { 3, 6 }; plans
  setback 4, notch 3, box 2, L 1; ground style "C", shop 0.8, walls dark graphite and pale panel
  ({ "Metal", 44, 50, 60 }, { "Metal", 70, 76, 86 }, { "Concrete", 196, 200, 208 }), sides "full"; upper styles C 7 :
  D 3 (glass curtain walls and ribbon windows); caps "D"; roof flat 6 : terrace 4; extras neon 0.9 in the Spire's
  cyan (70, 226, 255) and a pink like the sky bridges' line (about (255, 96, 200)), marquee 0.4, sign 0.25. The user has not seen it:
  a sample street (the kit's "sample" mode) before the build.
- **Props:** only the kit's own and models that stand in the place (the list is asked for in section 9).

## 7. The parts against the budget (all ESTIMATES until section 9 is measured)
| the district lays | parts | counted how |
|---|---|---|
| road decks, 11,571 studs | 1,420 | Bowline's rate, 0.123 a stud |
| lamps | 140 | 46 lamps, no more than stand on these streets today (my count from the lamp step of 170: to measure) |
| sidewalks | 1,600 | Bowline's and Sea Fan's rate, 0.14 a stud |
| the four bridges' parapets, abutments and wing walls | 40 | |
| retaining walls | 200 | sloped ground wherever there is room |
| courts, paths, yards, car parks | 350 | |
| Pack buildings | 1,060 | the catalogue's own counts |
| kit buildings | 2,775 | capped at 75 each (their own caps: 4,028) |
| trees (90), benches (20), THE RING, a fountain, planters | 420 | |
| **in all** | **about 8,000** (9,260 with the kit uncapped) | |
| it takes away | about 1,900 + the groves | 47 buildings 1,440, the decks and lamps of 6,546 studs about 450 |

Within 1,024 of THE RING lie about three quarters of the district: **about 6,000 .. 6,900 of its parts**, plus what
stands in that circle outside it today (the core's east third, the beltway, the kept rows: my guess 1,500 .. 2,500).
So about **7,500 .. 9,400 against the cap of 12,500**. Lights: the district lays no new Light beyond the lamps and
light poles that stand on its streets today (about 46 lamps, of which about 34 in that circle), so the count in the
circle should not rise; **what it is today near the core is not known (the old Downtown is over the cap)**. As in
Bowline, "apply" would measure the place and drop in a fixed order (court trees, the kit's part cap, the optional
tier, the smallest buildings).

## 8. The rest of Halo City: the building-scale rule (contract point 4)
**Which standing buildings are under the rule** (Pack under x0.62; read from `UI/MapData`'s 175 City 2 footprints,
each matched to `55_buildings.lua`'s own wishes: `tools\z5_data\z5_buildings.py`; the Pack's door is 10 or 10.7 at
x1, so a door under 6.2 is the same buildings less the two building_08 at x0.60):
| folder | stands | under the rule | which |
|---|---|---|---|
| Core (12), Market (6), the Spire | 19 | not judged | not catalogue buildings (the library's one-body towers: no `Kind`, no door part; ground floor 14 tall since the lift) |
| Lower | 24 | **8** | building_01 x0.38 (door 3.8) at (10476, -4199); building_02 x0.44 at (11491, -4800); building_02 x0.50 at (10413, -4283); building_01 x0.50 (door 5.0) at (11428, -4885); building_12 x0.50 at (11020, -5129) and (10876, -3959); building_08 x0.60 (door 6.4) at (10604, -4963) and (11292, -4125) |
| Shore | 11 | **8** | building_09 x0.476 at (10710, -5196); building_01 x0.493 (door 4.9) at (10467, -5058) and (11187, -3890); building_12 x0.58 at (10260, -4424), (11636, -4424), (10708, -3888); building_02 x0.60 at (11432, -5063) and (11432, -4025) |
| Outer | 121 | **28 surely, 12 more either way** (x0.549 .. 0.619; two pairs of designs share a footprint's shape, so a width alone leaves 12 open) | their rows in `tools\z5_data\buildings.json` (`scale_hi` under 0.62); 13 + 5 of them go with the district anyway |
| **after the district** | 109 Pack buildings left | **31 .. 38** | Lower 8, Shore 8, Outer 15 .. 22 |
The Prefab is not used in Halo City. The builder's rule was Pack x0.55 .. 0.95 (boulevards 0.70+), with three
fallback scales on the hill.

**Can `76_scale_fix.lua` run over City 2's folders as it ran over the others? Not as it stands; it needs four data
rows and no new code:**
1. Three rows in its `FOLDERS` (and `ORDER`): `path = { "City2Buildings", "Lower" }`, `"Shore"`, `"Outer"`,
   `region = "main"`, `style = "halo"` (its folder walk starts at `Map`, so the path resolves; it already reads
   `C2Rect` and already calls City 2's `55_buildings.lua` "kit" for foundations on a slope).
2. One row `halo` in its `F.STYLE` (`kind = "city"`, `look = "halo"`, `kitFloors = { 3, 6 }`, `maxH` about 330, a
   yard paving). **Without it a City 2 building has no `Style` and is treated as a TOWN building: never raised past
   77 tall, so the towers would be REPLACED by town houses.**
3. The look row "halo" in `78_citykit.lua` (section 6), for its replacements.
4. `_G.MX_REGION = "main"` (Halo City stands on the mainland's land: that layout's shore rule applies).
What works already: no sidewalks is no obstacle (`yardOf` lays a yard 0.15 over the base when it finds no
sidewalk); the hill's foundations are remade. What it will meet: the raised Halo and its piers over the Lower band
(a building was placed 12 off every deck's edge, so a growth over 10 a side is refused and the building is slid or
replaced). My ESTIMATE of the outcome outside the district: 24 .. 30 scaled where they stand (every Outer one grows
9 a side at most), 5 .. 8 slid or replaced (building_01 x0.38, building_02 x0.44, the two building_12 x0.50,
building_09 x0.476). **After it:** `80_ridewalls.lua` (it covers City 2's folders), breakables, its own "check"; and
**the maps: this job's `75_map.lua` does not redraw City 2's footprints (they are text in `UI/MapData`'s
`--[[C2B]]` piece and its stored copy), so scaled buildings keep their old rectangles on both maps until a small
tool writes that piece again.** Run it AFTER the district (its "clear" moves 47 Outer buildings).

## 9. To measure in Studio (the planning session; edit mode, nothing changed)
1. **Inside the district's edge** (polygon: (11628, -6170), the beltway's centre line east and round to
   (11628, -3070), (11628, -3666), (11463, -3952), (11718, -4099), (11718, -4989), (11463, -5136), (11628, -5422)):
   every instance by folder and class: buildings (expect 47 of `City2Buildings.Outer`), `City2Land.Woods` trees,
   lamps, signal poles (expect 8), stop signs, and ANYTHING else (roadside trees, road fixes, lane paint, another
   builder's parts): names and counts.
2. **Parts and lights within 1,024** of: THE RING (12288, -4544), the four bridges (12027, -5338), (12252, -4851),
   (12248, -4217), (12012, -3730), the two forks (11674, -5670), (11674, -3418); and, for the scale fix, of the
   Spire (10948, -4544). And the same counts with the things of item 1 left out.
3. **`Map.City2Buildings.Lower / Shore / Outer`:** every model's name, `Kind` attribute (is it there?), `GetScale()`,
   its design (first child's name), its door part's height, `C2Rect`: to confirm section 8's reading (31 .. 38).
4. **The catalogue:** the names and part counts of `ServerStorage.MapProps.Buildings.Pack` and `.Prefab` as they
   stand; and **the list of prop models in ServerStorage a district may use** (`ToolboxProps`, `MXKit`, benches,
   planters, lamps, a fountain if any), with each one's size and part count.
5. **The ground:** terrain height on a 64-stud lattice over the edge's box (expect -0.2 everywhere, grass), the
   deepest solid cell at five points (expect solid down to -32), any water cell (expect none).
6. **AeroEast (`Map.Roads.City2`, the chain's folder):** its deck's top (expect 0.4), width (52), where its lamps
   stand, the eight light poles at (11848, -4544) and (12298, -4544) with their `SignalOffset` / `SignalPhase`, and
   whether a part of it is shared with Spoke 3 or the beltway's junction.
7. **The Outer Avenue's two first stretches** (z -5670 and z -3418, x 11478 .. 11674): what stands within 40 of
   their north and south sides (the two forks are at their east ends), their lamps and signs.
8. **The standing rows at the edge:** the outer faces of the 5 buildings named in section 3's last lines and of
   Labs Launch and Sky Docks: how far east each reaches (the edge is drawn 150 off the seam streets).
9. **The beltway's inner side from (11628, -6170) round to (11628, -3070):** the inner barrier's face, anything
   standing between it and 60 inside (lamps, trees, flares at `C2JE`), and that the Cape Road and Lighthouse Road
   lanes lie wholly outside the deck.
10. **The planner's gate today** (`tools\g1_traffic.lua`, the config's seed): cars, tours, dropped, attempt: the
    line phase 2 must match.

## 10. A bank and two shops (a proposal: the user did not ask for these in so many words)
Lots only; all three on AeroEast, which stays straight and level at 0, so each door is on a straight sidewalk (the
district lays AeroEast's sidewalks: today it has none) and each lot is flat ground behind it.
| | name (mine) | lot | the front's middle, on the sidewalk's inner edge | faces | where |
|---|---|---|---|---|---|
| bank | HALO CITY BANK | 50 x 80 (the standing banks' footprint: u +-24.65, d 0 .. 79.15) | (12192, -4584) | south, onto AeroEast | in HALO GREEN's north half, 100 east of Magenta Way |
| shop 1 | ROBOT WORKS (robots and their parts) | 50 x 50 (the new shops' box: u +-25, d -1 .. 43 / 47) | (12384, -4504) | north | in HALO GREEN's south half, 100 west of Cyan Way |
| shop 2 | BALLOON OUTFITTER (hot-air balloon gear: Halo City's own theme) | 50 x 50 | (11800, -4504) | north | between the standing rows and Magenta Way, 232 east of Shore Drive |
Neither shop kind exists (mini mart, pawn shop, chip exchange, surf shop, fish market, electronics, ski rental,
jeweler, aviator supply). No floor is designed. Nearest quest thing: HALO LAP's east ring, 420 from shop 2.

## 11. What phase 2 will need that the other four districts did not (a warning, not a design)
Halo City has **no layout at its present place**: `city2\layout.lua` describes it 2,048 west and 5,120 south of
where it stands, its road-data block (`-- CITY2 BEGIN .. END`) and its map footprints were moved as TEXT, and its own
builders must never run again inside the beltway. So: the district's chains would be chains of region "main" (a
copy of the built `layouts\main.lua` with a block for Z5 and a ground rule asked before the layout's rule 2, as
Starburst's is); the six chains that go and AeroEast must be cut out of the CITY2 block by a small text step with
its own undo (the Outer Avenue's two chains shortened at new nodes on (11674, -5670) and (11674, -3418));
the 47 footprints cut out of `UI/MapData`'s City 2 piece and its stored copy; City 2's own poles, signs and lamps
on those streets moved to the record by the district's builder; then the usual order and both traps (the rural
"net" after the main's, the east's maps after the main's), the pole sync, ride walls (one line for the new folder),
breakables, the quest checks (203 / 0, 36 / 0, 363 / 0, 651 / 0 expected unchanged), the gate and a seed search.

## 12. Least sure about
1. **The lights near the core.** The district adds no Light, but the count within 1,024 today is unknown and the
   core is dense in lamps; if it is over 165 already, the district cannot fix that.
2. **AI traffic through the two forks and over four skew bridges.** The planner is fussy (it has dropped tours for
   less); each fork is a T with a 30-degree through line, every crossing but AeroEast's is not a junction. It needs
   the offline odds over 30 seeds and two fallbacks (one boulevard only; none), as the other districts gave.
3. **The road data and the maps as text** (section 11): the one part of phase 2 with no worked example but the
   Halo move's own "data" mode.
4. **How a 52-wide boulevard reads on a bank 15 high and in a cutting 9 deep** from the seat and from the chase
   camera under a 97-stud bridge; and whether 5.8 % for 230 studs four times a boulevard is felt as a hill or as a
   slog. Not knowable from files.
5. **The look "halo"** and the kit's blank side walls beside curved streets, where a building's end shows more than
   on a grid.
6. Whether the user wants the bank and the shops at all, and the names (DOUBLE HELIX, Cyan Way, Magenta Way, the
   bridges, the lanes, HALO GREEN, THE RING: all mine; "The Braid" and "Twinline" were my other candidates).

## 13. Choices that are mine (the recommended one taken each time)
The east side; the edge one row off the seam streets; AeroEast kept in line and level (as Bowline kept Broadway);
both forks on the Outer Avenue's old line; four crossings and five unequal lenses, each side one round arc at 63
degrees; +15 / -9 at a bridge (22 clear, 24 of span) and the rungs at +3; every junction level; boulevards under 6 %;
sloped ground before walls, walls 8 thick; the square at ground level with a ring instead of a fifth raised square;
two rungs, four lanes (one a bridge, on alternate sides); AI traffic on the two boulevards and AeroEast only;
the lights' two names kept; 37 Pack + 37 kit buildings, six court groups; the three lots on AeroEast and both shop
kinds; the look "halo" row; every name.

## 14. Not 1:1 (the nearest thing that stands, and what is different)
- The bridges: Bowline's Chandler Bridge carries a cross street over a level boulevard once. Here two equal
  boulevards trade places four times, each bridge half bank and half cutting, and neither is ever the junction.
- The lanes: Starburst's lanes end in courts. These go round a bridge at ground level: the way to change boulevard.
- HALO GREEN: the other four squares are raised (+6 .. +12). This one is level, a lens between two roads, and its
  landmark stands over the boulevard, not beside it.
- THE RING: the West Gate is two pylons and an arch. This is one closed ring a car passes through.
- The court groups: Bowline's courts fill grid blocks. These sit inside a lane's bow, opening onto it.

## 15. Files
`reports\Z5_plan.png`, this note; tools (phase 1 only, Python, read-only on `src\`): `tools\z5_data\z5_net.py` (today's
road data as tables), `z5_buildings.py` (the standing footprints, their designs and scales), `z5_design.py` (every
number above: run it for the full list of level stretches and ramps), `z5_plan.py` (the picture), with their
`net.json`, `buildings.json`, `design.json`.
