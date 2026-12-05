# M4 phase 1: names on the map for every city and place (2026-11-24, files only)

**Phase 2 (the generators, the one table `map_names.lua`, the per-view cap, the stored-copy edits, push_rows, checks, run order and undo): `reports\M4.md`. With the cap the panels are `reports\M4_names_capped.png`.**

**Picture: `reports\M4_names.png`** (2596 x 4742). Every panel shows what the REAL map code places
(`UI/WorldMap` with the real `UI/MapRoadNames`, `UI/MinimapPOI`, `UI/MapData`, `UI/MapIcons`, `UI/UIKit`,
`Shared/RoadNetwork`, `Shared/BankHeist`, `Shared/Activities`, run under Lune on M2's stand-ins). Panels are drawn
at true size: 1 HUD unit = 1 px, so a PC window is 1,184 x 574 and a phone window is 820 x 336. Only the ground is
redrawn from `UI/MapData`'s own rects, because `UI/MapLayers` needs a real screen. The panels are: the whole map
today and new; Neon Harbor today and new; Halo City today and new; Jackpot City, Coral Key, Summit City and Cloud
Nine new; one countryside stretch; the busiest view (Bowline at the zoom the map opens at); and on a phone, Neon
Harbor today, Neon Harbor new and Bowline at the opening zoom. New words are green in the picture only; the game
draws them in the standing grey.

Nothing was run in Studio, nothing was pushed, nothing under `src\` was edited, and no git was used. This is phase 1,
so it stops here.

## 1. What the staged files change (`fixes\stage_mapnames\src\Client\UI\`; `pre\` = today's `src`, byte for byte)
| file | bytes now -> staged | what |
|---|---|---|
| `UI/MapRoadNames` | 26,755 -> 38,907 | **7 marked NAMES lines** (one per region, `-- MAP NAMES 2026-11-24 <MX SOUTH / MX MAIN / MX WEST / MX EAST / MX SKY / MX RURAL / CITY2>`): 361 chains, 152 street names. **`MapRoadNames.short`** writes a name short on the map, as the main city's are ("Chandler Avenue" -> "Chandler Ave"; the words Avenue, Street, Road, Drive and Boulevard are shortened). `place` now tests overlap through buckets instead of against every label; it gives the same answer (248 labels at k 0.17 both ways) at the new count of up to 1,025 labels. |
| `UI/MapData` | 124,919 -> 126,201 | 48 anchors in `districts`, between `--[[M4B: MAP NAMES 2026-11-24 ...]]` and `--[[M4E]]`. This is its own marker, so 75_map's `--[[MX..B]]` blocks are never touched. |
| `UI/MinimapPOI` | 35,993 -> 45,587 | 48 `DISTRICTS` rows between `-- MAP NAMES 2026-11-24 BEGIN` and `END`, each with a `rank`. Also adds **`MinimapPOI.RANKS`** (line 326), `anchorOf` and `rankOf` (line 360), the 22 things to do's names made from `Shared/Activities` data at require time, and a minimap that shows only the ranks the main city's minimap has (line 643). |
| `UI/WorldMap` | 70,058 -> 71,307 | `placeNames` (line 267): a ranked word waits for its rank's zoom and gives way to quiet marks as well as badges. The name build (line 1396): each word gets its rank's size, a word made from data shows only while its place stands, and the names are sorted with today's rows first in today's order, then by rank. The road renderer's cap goes from 400 to 1,200 labels (line 1310). |

The rows without a rank (the main city's 13 names and the six city names) run exactly as today's code runs them.
`m4_emit.py` writes the marked text in all three data files from `tools\m4_data\names.json`; run it twice and the
result is the same (checked).

## 2. Ranks and the zoom each appears at
`k` is HUD units per stud. The whole-world view is k 0.0251 on a PC and 0.0147 on a phone; the map opens at 0.538,
about 2,200 studs across.
| rank | from k | x the whole map | world-map size (PC / phone) | minimap |
|---|---|---|---|---|
| city (today's rows) | always | | 12 / 10 | yes (as today) |
| town | 0.07 | x2.8 | 12 / 10 | yes |
| city part (quarter) | 0.09 | x3.6 | 12 / 10 | yes |
| landmark | 0.16 | x6.4 | 11 / 9 | no |
| street (today's rule, `MIN_K.road`) | 0.17 | x6.8 | 11 | no (as today) |
| thing to do | 0.22 | x8.8 | 11 / 9 | no |
| small place | 0.30 | x12 | 11 / 9 | no |

A word of a higher rank wins a spot. Today's rows are placed first, so they keep every spot they have today. A word
tries three rows: on its anchor, under it, then over it. Words never cover each other or a badge, and ranked words
never cover a quiet mark either. Street names give way to every shown word and badge, as they do today.

## 3. Counts, today -> new
Words are counted over the whole world (the code places them for the whole world); "most in one window" is the
busiest window anywhere.
| zoom (PC) | words shown | street labels, whole world | most street labels in one PC window | most in one phone window |
|---|---|---|---|---|
| whole map (0.0251) | 10 -> **10, the same 10 at the same rows** | 4 -> 4 ("Mesa Road" now reads "Mesa Rd") | 4 -> 4 | 4 -> 4 |
| x2 (0.05) | 17 -> 17 (same) | 10 -> 12 (+Neon Ring) | 8 -> 9 | 6 -> 7 |
| x4 (0.10) | 18 -> 31 | 23 -> 30 | 8 -> 10 | 6 -> 7 |
| 0.17 / 0.2 | 19 -> 48 | 80 -> 248 / 93 -> 290 | 28 -> **42** / 28 -> 41 | 20 -> 27 / 20 -> 26 |
| 0.3 | 19 -> 89 | 142 -> 413 | 24 -> 35 | 16 -> 16 |
| 0.538 (opens) | 19 -> 89 | 231 -> 670 | 17 -> 21 | 10 -> 13 |
| 0.85 (closest) | 19 -> 89 | 353 -> 1,025 | 13 -> 16 | 7 -> 10 |

The phone's whole-map view is unchanged: 9 words (the same) and 1 street label. In every one of the 15 views I
checked, no word overlaps another word, no street label overlaps a word, and no street label overlaps another street
label. In the picture's views: Neon Harbor at x8 shows 11 street labels and 1 word today, 37 and 8 new; Halo City at
x7.2 shows 1 and 1 today, 21 and 2 new; the busiest view (Bowline at x21) shows 17 street labels and 6 words; on a
phone it shows 10 and 5. **Downtown at the opening zoom places exactly the same 33 street labels at the same spots
as today.**

## 4. The minimap
Today it shows only words, no street names (`UI/Minimap` never calls `MapRoadNames`), and that stays. It gains the
new towns and city parts: 14 words, for 33 in all (19 today). Landmarks, things to do and small places stay off it,
because the main city's minimap shows only its parts and parks. The busiest minimap window has 3 words today
(Downtown: VENUE, INDUSTRIAL, DOWNTOWN) and still 3; the busiest around a new word has 2 (VILLAGE and BOWLINE).

## 5. Every name: where it comes from (the chain-by-chain list is in `tools\m4_data\names.json`)
**Words (48 rows + 22 from data). All are data except the three town names, which are mine.**
- **Neon Harbor.** City parts: MIDTOWN, VILLAGE, UPTOWN, DOCKS (`layouts\west.lua` `W.Z1.districts`; each anchored
  at the middle of its lots, `W.Z1.lots`) and BOWLINE (reports Z1b / Z1c; anchored at the middle of `W.Z1c.spots`).
  Landmarks: CLOCK TOWER, MARKET ARCH, THE MAST, HARBOR LIGHT (`W.Z1.landmarks`); QUARTERDECK (`W.Z1c.capstan`,
  Z1c.md line 15); CHANDLER BR. (`W.Z1c.bridge`, "THE CHANDLER BRIDGE" shortened).
- **Jackpot City.** City parts: OLD TOWN (`W.Z2.oldTown`), RESORT ROW and DESERT EDGE (Z2.md lines 32-33; **the
  anchors are mine**), STARBURST (`W.Z2b.centre`, 330 south of the circus). Landmarks: THE NEEDLE and WELCOME SIGN
  (`W.Z2.circles` Tower / Welcome; Z2.md lines 31 and 34), LUCKY STAR (`W.Z2b.centre`; Z2b.md line 34), THE ARROW
  (`71_structure_J.lua` line 889, (916, -6408)).
- **Coral Key.** City part: SEA FAN (Z3b; **the anchor is mine**). Landmarks: SEA FAN SQ and THE LAGOON (`W.Z3b.spots`).
- **Summit City.** City part: HIGHSTEP. Landmark: BELL SQUARE (`W.Z4b.spots`).
- **Halo City.** THE SPIRE (Z5_design.md line 72). BALLOON FIELD and CHARGE PLAZA at their old site, which did not
  move with the city (`city2\layout.lua` lines 206-207). Halo City has no named parts in any file today; the hook for
  Z5 is in section 6.
- **Cloud Nine.** No part or landmark is named in its data. It gets street names only.
- **Towns (mine): WILLOW BEND (west), HAYFIELD (east), SAGE FLATS (north).** `layouts\main.lua` line 4090 says "the
  towns have none yet".
- **Small places (18, `layouts\rural.lua` `W.Places`; each id split into words):** the harbours COVE HARBOUR, NET
  HARBOUR, NORTH COVE, NORTH PIER, SOUTH PIER, REEF PIER; the lighthouses CAPE LIGHT, E. CAPE LIGHT, WEST LIGHT,
  REEF LIGHT; OLD QUARRY; SALT DRIVE-IN and MILL DRIVE-IN; JUNK YARD; SAWMILL; the boatyards SALT PANS, WEST BOATYARD,
  REEF YARD. Left out: the 16 hamlets, 11 farms, orchards, ranches, masts, water towers, lookouts and beach huts.
- **Things to do (22, made from `Shared/Activities.Places` `name` at require time, anchored at their quiet mark):**
  MUDLARK, DOCKSIDE, FROSTBITE, SKY CLIMB, CAR GOLF, ICE LANES, ROAD JUMP, MESA HOP, FARM DARTS, SEA DARTS, RING TOSS,
  SALT HOP, FROST DARTS, RIDGE HOP, DUNE HOP, LAGOON DARTS, DUST DEVIL, WINDFALL, GULL LIFT, SNOW SPOUT, WATERSPOUT,
  and ROADSTER LABS (one word for its four machines).
- **Banks and stores: no word.** The main city's bank shows only its badge, so I did not add a name the main city
  does not have.

**Streets: 361 chains, 152 names** (data or the chain's own words where they exist; the rest are mine):
- **Data or the chain's own words (47 names).** Jackpot: Main Street, Market Lane, The Crescent, Tower Circle,
  Welcome Circle, The Strip (the circles' spokes), The Skyway (with its 3 ramps), all from Z2.md lines 19-22 / 33.
  Neon Harbor: Broadway (the 4 `WDiag` pieces), Dock Road (Z1.md). Halo City: Spire Ring, The Orbit, Shore Drive,
  The Halo (`city2\layout.lua` lines 217 / 309); Halo Beltway and Outer Avenue (Z5_design.md); Halo Skyway (layout
  line 311, with "Halo" added by me so it is not Downtown's Skyway); Aero Boulevard, Midway, Bayline, Summit Road.
  Summit City: Crest Road, The Switchback. Sage Flats: North Edge Road, South Edge Road. Cloud Nine: Islet Spur.
  **The 27 side roads**, title-cased: Moor Road, Heath Road, Mid Road, Quarry Loop, Salt Loop, Cove Drive, Orchard
  Road, Mill Road, North Coast Road, North Pier Lane, Upland Road, Cape Road, Lighthouse Road, Brook Loop, Harbour
  Loop, West Link, Net Lane, North Cove Lane, West Cove Lane, South Cove Lane, Salt Pan Lane, Pass Road, East Link,
  Fir Lane, Palm Loop, Reef Loop, Reef Pier Lane.
- **Mine (105 names), one scheme per city.** A grid street keeps its name across the avenues it crosses, and a link
  to the ring takes the name of the line it continues.
  - Coral Key (shells / the shore): Conch*, Cowrie, Scallop*, Nautilus, Whelk, Abalone, Limpet, Murex, Coquina,
    Triton, Volute Avenue; Surf, Shoal, Tide, Breaker, Driftwood Street. (*Conch and Scallop are named but no chain
    uses them: those avenues went with Sea Fan.)
  - Neon Harbor (lettered avenues, harbour trades): Avenue A .. H; Canal, Ferry, Barge, Keel, Ballast, Cargo, Tug,
    Hull, Cutter, Buoy, Gull Street; Neon Ring (its ring highway, like Coral Loop and Summit Loop).
  - Summit City (ice and stone): Moraine, Glacier, Cirque, Alpine, Tundra Avenue; Granite, Flint, Slate, Quartz,
    Marble, Basalt, Shale, Garnet, Cobalt Street (one set across the west and east grids).
  - Jackpot City (the tables and the till): Roulette and Blackjack Avenue; Fortune, Lucky, Silver, Bonus, Penny,
    Dollar Street; Old Town's Saddle, Spur and Lasso Street; Motel Court.
  - Cloud Nine (clouds and winds): Cirrus, Stratus, Nimbus Avenue; Zephyr, Breeze Street; Cloud Ring.
  - Halo City (light and stars): the six spokes Vega, Rigel, Altair, Deneb, Lyra, Orion Way; Comet, Meteor, Quasar,
    Pulsar Boulevard (the radials); Lumen Avenue; Arc Street; Beam Street; Halo Link (the four links).
  - The towns: Willow Bend's High Street, Alder, Hazel, Rowan, Juniper, Holly Street; Hayfield's Market Street,
    Barley, Clover, Meadow, Harvest, Thistle Street; Sage Flats' Front Street, Cactus, Yucca, Adobe, Coyote, Agave,
    Canyon, Mesquite Street.

All are fictional words. No brand, no real car and no real city name. Real star and shell names are common nouns, not
claims about anything.

## 6. No-name list and the Halo City hook
- **No name: `Av9800N`, `Av9800S`, `St0E`, `St1152E`.** Job Z5 takes these away (Z5_design.md section 3). Every other
  chain of every region has a name (checked: 593 of 597).
- **Hook for Z5's new streets.** `names.json` `z5hook` lists Cyan Way, Magenta Way, North Rung, South Rung, Lab Lane,
  Cape Lane, Dock Lane and Garden Lane (Z5_design.md sections 1 and 5). Their chains do not exist yet. When Z5's layout
  lands, add one `FIXED` line per chain in `tools\m4_names.py`, plus HALO GREEN as a landmark and DOUBLE HELIX as a
  city part if the user keeps that name, then run `m4_emit.py`. OuterN / OuterS keep their name "Outer Avenue" for the
  stretch that stays.

## 7. Choices that are mine (the recommended one each time)
- The six ranks, their zooms and sizes, and the minimap rule (section 2). The rule that a far view shows nothing new.
- Shortening on display (Avenue, Street, Road, Drive, Boulevard) while NAMES keeps the full words. Words of at most
  13 letters (the main city's longest is SOCCER FIELD at 12): CHANDLER BR., SEA FAN SQ, E. CAPE LIGHT.
- Every invented name in section 5, the three town names, and the anchors of RESORT ROW, DESERT EDGE and SEA FAN.
- Which landmarks: data landmarks only, one word per spot. CHIP STACK has no stored position, so it is left out.
  Bowline's THE BLUFF / THE BASIN / THE MARKET, Starburst's THE PIT / MOUND / KICKER / WELL / CREST, Highstep's LOWER
  TOWN and the bell tower are left out as too small for words.
- 18 of the 65 small places, picked by kind.
- No bank or store names. The things to do's words are made from data, like their marks.
- The world map's road-label cap of 400 goes to 1,200, and overlaps are found through a grid of buckets.

## 8. Checks run (Lune and Python; no Studio)
- `tools\m4_compile.luau`: the 4 staged files and 6 `.luau` tools compile (10 / 0).
- `tools\m4_chains.luau` on today's MapRoadNames: 597 chains, 232 named. On the staged one: 593 named. 0 of today's
  names changed (each of the 232 compared).
- `tools\m4_view_dump.luau`, today and staged, 15 views (12 PC, 3 phone). At the whole map and at x2, the words shown
  are identical today and new, at the same rows (PC and phone). Downtown at the opening zoom: the same 33 labels at
  the same spots. Overlap test on every view: 0 word / word, 0 label / word and 0 label / label.
- `tools\m4_label_count.luau`: the numbers in section 3. The bucketed `place` gives the same count as the old one.
- `m4_emit.py` run twice gives identical files. It refuses a chain that already has a name, and refuses an anchor id
  that already stands in MapData.
- **Not checked yet (phase 2):** words on the land of their own city; the five-zoom overlap check written as a Lune
  check; the M2 / M3 checks on the staged MinimapPOI.

## 9. What I am least sure about
- **Density at k 0.17 - 0.2, where street names first appear.** The busiest PC window holds 42 street labels against
  Downtown's 28 at that zoom. They never overlap, but the new grids are big and their names come in all at once.
  - A phone holds 27, against 20 today.
  - If it reads busy, the fix is one number: a `MIN_K` for the new land's grid streets (about 0.24).
- **Up to 1,025 TextLabels in the road layer at the closest zoom (353 today), and the cost of placing them on a
  zoom.** Both are untested on a phone.
- **Text widths.** TextService is a stand-in (0.62 x size per letter). Roblox's real font may be narrower, which
  would mean slightly more labels fit.
- Two UPTOWNs on the map (the main city's and Neon Harbor's; the data names both). Several Mill names (Mill Road,
  Mill Street, Mill Row), all from data.

## 10. Phase 2 (after the go): the files that would change
- **Generators, so an "apply" keeps the names:**
  - `75_map.lua`: read `W.Map.names` (rank words, written into the region's own `--[[M4..]]` part of MapData and as
    marked DISTRICTS rows) and the extra `W.Map.roads`. Fix its row drop: today it drops only an identical old line,
    which is why NAMES holds duplicate lines.
  - Each layout's `W.Map.roads` and `W.Map.names`: `layouts\west.lua`, `main.lua`, `south.lua`, `east.lua`,
    `sky.lua`, and a `W.Map` for `rural.lua`.
  - `city2\75_map.lua`: Halo City's roads and words.
- **Stored copies** `ServerStorage.MT2Assets.MapOriginals.{MapData, MinimapPOI, MapRoadNames}`: `edits.json` pairs,
  compiled first, with a proof script (as M2).
- `push_rows.lua` for the four scripts, pushed together: WorldMap calls `MinimapPOI.rankOf` / `anchorOf`.
- Lune checks:
  - every chain of every layout has a name or is on the no-name list;
  - no overlap at five zooms on desktop and phone;
  - every anchor on its own city's land;
  - M2's `m2_check.luau` against the staged MinimapPOI.
- `reports\M4.md` with the run order and the undo. The undo: push `pre\` back for the four scripts, then delete the
  `--[[M4B]]` block, the MAP NAMES lines and the MAP NAMES rows from the stored copies.
- The tool that makes the three UI files again offline already exists: `python -I tools\m4_emit.py
  tools\m4_data\names.json <UI dir in> <UI dir out>`.

## 11. Files
- Stage: `fixes\stage_mapnames\src\Client\UI\{MapRoadNames,MapData,MinimapPOI,WorldMap}.lua`; `pre\src\Client\UI\`
  holds today's four.
- Tools:
  - `tools\m4_chains.luau`: chains and their names today.
  - `tools\m4_layouts.luau`: the layouts' name data.
  - `tools\m4_names.py`: THE names table, with sources, written to `tools\m4_data\names.json`.
  - `tools\m4_emit.py`: writes the marked text.
  - `tools\m4_view_dump.luau`: the real WorldMap at each view.
  - `tools\m4_label_count.luau`.
  - `tools\m4_picture.py`.
  - `tools\m4_compile.luau`.
  - `tools\m4_probe.luau`: a look at the layouts.
- Data: `tools\m4_data\{chains_today,chains_staged,layouts,names,views,views_today,views_new}.json`.
- To make everything again (in `tools\`; R = the project root):
  1. `lune run m4_chains.luau R R/src/Client/UI/MapRoadNames.lua m4_data/chains_today.json`
  2. `lune run m4_layouts.luau m4_data/layouts.json`
  3. `python -I m4_names.py .`
  4. `python -I m4_emit.py m4_data/names.json ../fixes/stage_mapnames/src/Client/UI ../fixes/stage_mapnames/src/Client/UI`
  5. `lune run m4_view_dump.luau R "src/Client/UI" m4_data/views.json m4_data/views_today.json`, and the same with
     the stage's UI dir into `views_new.json`
  6. `python -I m4_picture.py m4_data/views_today.json m4_data/views_new.json m2_data/badges_quiet.json m4_data/names.json ../reports/M4_names.png`
