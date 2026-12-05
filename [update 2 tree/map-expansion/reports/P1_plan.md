# P1 plan: walking people in every city (phase 1, files only)

2026-11-24. Contract `contracts\P1_walking_people_every_city.md`. The user's words: "add walking npcs in all cities like main one".
Nothing was pushed or run in Studio. No file under `src\` was changed. **Picture: `reports\P1_plan.png`.**

## The short version

- **People.** 1,879 people in all: Downtown + Uptown's 90 (unchanged) plus **1,789 in the eight new places**. Each place gets people in proportion to how much sidewalk it has, at Downtown's density (5.64 per 1,000 studs of walking line, each side counted once).
- **Where they walk.** 317,155 studs of walking line in the new places, every point of it proven to be on a measured sidewalk part.
- **Never hit by AI traffic.** The check ran for 40 minutes of server time on every person, with the same rule as Downtown. Result: 0 overlaps and 0 wrong crossings at lights (section 4).
- **Downtown and Uptown are unchanged.** That holds ped for ped with the city data empty, and also with it full.
- **The cities are built on demand.** A city's people are worked out when the camera comes within 2,000 studs of its streets. So the game starts exactly as fast as today, and each city adds 0.07 .. 0.72 s of CPU (Lune) when you first approach it.

## The files

Everything is in `fixes\stage_peds\`. `pre\` holds byte copies of today's files. Every hunk is marked `PEDS EVERYWHERE 2026-11-24`.

| File | What changes |
|---|---|
| `src\Shared\Peds.lua` | Builds the plan in groups. Group 0 is today's plan, built exactly as before. Each city is one more group: walked per sidewalk SIDE, heights follow the street's grade, and dead ends get turn-back corners. No corner or crossing is allowed beside a highway. The proof's exclusions are applied. New functions `Peds.pending` / `Peds.grow` (cities on demand) and `Peds.groupOf(id)`. `Peds.near` skips a whole city by its bounds. Test hook `Peds.routeSteps`. |
| `src\Shared\PedConfig.lua` | Adds `Walks = { MaxGrade = 0.12, BuildWithin = 2000 }`. |
| `src\Shared\PedWalks.lua` | **New, GENERATED** by `tools\p1_walks.py`, never edited by hand (25.6 KB). Per city: `id`, `seed`, `count`, and per chain the sidewalk width on its left / right (`l` / `r`). It also lists the edges where a side is not walked (`offL` / `offR`) and the corners / crossings the proof took out (`noCorner` / `noCross`). |
| `src\Server\Services\WantedService.lua` | The ped id check (it was `1 .. PedConfig.Count`) becomes `Peds.groupOf(id)`. Without this, a hit on a city ped would never count. |
| `src\Client\Controllers\PedController.lua` | One block in `pick`: when a city is near and not yet built, call `Peds.grow` in a spawned thread. |

All five files compile (`tools\p1_compile.luau`: 5 / 0).

**Tools (mine, all `tools\p1_*`).** Run the whole chain with `sh p1_loop.sh fresh` (about 70 s):

1. `p1_net_dump.luau`: the real RoadNetwork as JSON.
2. `p1_parts.py` / `p1_geom.py`: the 9,599 measured parts as footprints and tops.
3. `p1_sides.py`: rays out from every street edge, every 4 studs, to find the kerb run.
4. `p1_chains.py`: totals per chain side.
5. `p1_walks.py`: the generator.
6. `p1_peds.luau`: the real modules in Lune. Modes are `identity`, `build`, `segments` (every walk piece any ped could take) and `sim`.
7. `p1_proof.py`: coverage, height and carriageway checks.
8. `p1_status.py` / `p1_plan.py`: the picture.

`p1_diag.py` is a helper for looking at failures.

## 1. Which streets are walked

**The tool** (`p1_sides.py` → `p1_chains.py` → `p1_walks.py`, thresholds mine):
- **Which chain sides qualify.** A chain side qualifies when its sidewalk run starts at the kerb (within half width −2 .. +6) and covers at least 60 % of its samples outside junction mouths. The run must also stand 0.2 .. 0.6 over the road. Measured, every city's kerb is **0.40** over the road top, as Downtown's is.
- **Width.** The width is the run's outer edge from the kerb (median), clamped to 6 .. 16. The measured widths are 12 beside 36-wide streets, 14 beside 52-wide roads, and 8 beside 24-wide lanes.
- **Edges covered too thinly.** An edge of a qualifying side whose own samples are covered less than 90 % goes in that side's `off` list (263 edges).
- **The proof.** The proof then walks every move of the built corner graph at the sideways offsets −2.5, 0 and +2.5. That is 25,291 pieces from 83,586 trial routes. Each piece is sampled every stud and must pass three rules:
  - on a city sidewalk part within **1 stud** (and that part's top within 2 of the ped's sidewalk height);
  - height error within 1.5;
  - not on any carriageway (half width + 1, the original ped_check's rule).
- **What the first pass took out, and the second pass.** The first pass took out 264 legs (121 off the parts, 80 onto a carriageway, 63 height), 103 corners and 93 crossings. The second pass found **0 failures in 1,040,023 samples**.
- **Tunnel walkways never count as a city's sidewalk**, so nobody walks in a tunnel.

**People per city:**

| City | People | Walked (studs of walking line) | Crossings open (at lights) | Build CPU (Lune) | Plan size* |
|---|---|---|---|---|---|
| Downtown + Uptown (as today) | 90 | 15,952 | 71 (44) | 0.19 s | 812 KB |
| Jackpot City | 213 | 37,680 | 101 (20) | 0.23 s | 2.6 MB |
| Neon Harbor | 511 | 90,571 | 222 (65) | 0.72 s | 6.2 MB |
| Coral Key | 428 | 75,926 | 254 (58) | 0.52 s | 4.3 MB |
| Summit City | 393 | 69,677 | 159 (20) | 0.37 s | 3.5 MB |
| Cloud Nine | 59 | 10,456 | 75 (9) | 0.08 s | 0.5 MB |
| West Town | 52 | 9,284 | 19 (0) | 0.07 s | 0.3 MB |
| North Town | 74 | 13,104 | 57 (0) | 0.13 s | 0.5 MB |
| East Town | 59 | 10,458 | 19 (0) | 0.07 s | 0.3 MB |
| **All** | **1,879** | **333,108** | **977 (216)** | **2.39 s** | **19.0 MB** |

\* Plan size is estimated from the plan's structure at Roblox Luau's sizes: about 64 B per table, 16 B per array slot and 32 B per hash slot. The cache of the lap each picked ped is in adds about 3.1 KB per ped.

**Sidewalk sides not walked** (`p1_status.py`, edge length, all cities):

| Reason | Studs |
|---|---|
| No corner at an end: a highway junction's slip lanes, or a corner the proof took out | 33,063 |
| The edge's parts cover < 90 % | 14,942 |
| The walking line leaves the parts | 11,466 |
| Off the grade | 2,685 |
| Onto a carriageway | 2,148 |
| Not at kerb level (a walk over or under the street) | 2,084 |

Against those, 356,234 studs of edge side are walked. Most of the "no corner at an end" length is the last edge before a ring highway, plus the courts and lanes in Bowline and Jackpot.

**Halo City: none now.** It has no sidewalk parts; its east side is Z5's. Once Z5 is built, the tool needs four things:
1. A fresh Studio readback of the sidewalk parts (the `stage_readback\P1_sidewalks*.lua` export again, now with Halo's folders).
2. Halo's folder names added to `p1_geom.CITY_OF_FOLDER` as "Halo City".
3. A row `("Halo City", 9)` in `p1_walks.CITY_IDS` (id 9 is kept free for it).
4. `sh p1_loop.sh fresh`.

The same goes for any district that gets re-laid. No layout file is touched; I did not edit `layouts\main.lua`.

## 2. Height on graded streets

- **How a ped's height is set.** A city ped's plan height is the road's height under its walking line: the edge's grade from the junction, clamped to the edge, plus ROAD_TOP. A corner takes the mean of its two legs. Before this, it was the node's height; on a 10 % street that is up to 2.4 studs off at each corner. Group 0 keeps node heights, which is what keeps it identical.
- **Against the measured parts** (the part's top minus plan height minus the 0.4 kerb, over 1,040,023 samples):
  - median 0.00; 97.9 % within 0.25 and 99.4 % within 0.5;
  - **worst −1.43** (Mill Street, `TL6` right side, edge 11, Bowline);
  - this is after the 63 legs whose sidewalk is more than 1.5 off the street's grade were taken out (Chandler Avenue's bridge and embankment, the bluff's Mill / Cooper Streets). Before that the worst was −3.98.
- **On screen.** PedController's ground ray starts 4 studs above the plan height and reaches 8 below it. So the body stands on the part's real top everywhere, with at least 2.5 studs to spare.
- **Steepness.** No leg steeper than **12 %** (`Walks.MaxGrade`) is walked or crossed. The steepest leg actually walked is 9.6 % (`JStarLaneNW`), so the limit cut nothing today.
- **Bridges and tunnels.** A bridge with no walk has no parts, so nobody walks it. Tunnels are excluded as above.

## 3. How many, and what it costs (measured offline with the real modules under Lune)

- **The traffic plan used.** A real `Traffic.build` + `inflate` on today's RoadNetwork: 2,527 cars, 78 tours, 0 dropped, 27.5 s of Lune CPU, cached as `tools\p1_data\wire_*.json`.
- **Today.** `Peds.build` (Downtown + Uptown) takes **0.19 .. 0.25 s** of CPU.
- **All cities at once would cost 2.39 s of CPU** (10x). Built in 10 ms slices, the first ped would then appear about 4 s after the traffic plan on a PC at 60 fps. On a low-end phone (assuming about 3x slower and 30 fps) it would be about 20 s, against about 2.5 s today. That is too slow for phones. **So, my choice: the cities are built on demand.**
  - `Peds.build` makes group 0 only, as today, so Downtown's first ped appears exactly as fast as now.
  - `Peds.grow` builds a city when the camera first comes within `BuildWithin` = 2,000 studs of its streets, nearest city first. Each city costs **0.07 .. 0.72 s CPU** (Neon Harbor is the most). On a phone that is about 2 .. 5 s of slices before anyone is drawn there. At 250 studs/s a car needs at least 7 s to cover the 2,000 − 280 studs, so the people are there before you can see them.
  - What that changes:
    - nothing for any ped, because each one is a pure function of its own city's data, the traffic plan and the time. The proof: the cities built in the opposite order give **identical** people (all 1,879; 42,628 lines);
    - the cost moves from the start of the game to the first approach to each city;
    - memory grows only with the cities visited: worst case all of them, 19 MB by structure, Neon Harbor alone 6.2 MB. Releasing a far city again would be easy, since it is deterministic. Not done (an option for phase 2).
- **Per frame (unchanged).**
  - `Peds.at` is only called for the drawn bodies: 14 on PC, 8 on phones; 1.0 .. 1.5 µs each, 0.013 .. 0.022 ms per frame. That is the same work as Downtown.
  - The pick (`Peds.near`, every 0.25 s) now skips whole cities by their bounds: 3 µs away from everyone, 0.05 .. 0.27 ms inside a city against 0.17 ms Downtown.
  - The pool (14 / 8 bodies) and the radii (In 240 / Out 280; phones 170 / 200) are unchanged, so the drawing cost is Downtown's.
- **Correction to the contract.** The contract says the build runs "on every client and the server". From the code, **only clients build peds**: `PedController`. The server only checks ids, and that check now needs no build.

## 4. Crossings in the new cities

- **Rules.**
  - Lights where `RoadNetwork.Signals` has them, with the same phase rule.
  - Stop-sign junctions get a "look" pause and then a gap in traffic, as Downtown's unlit junctions do.
  - No crossing of a highway (`kind`), of anything wider than `Cross.MaxWidth` 60, of a flyover, or of a leg steeper than 12 %.
  - **No corner or crossing at any junction with a highway leg**, which also removes every crossing over the slip lanes.
  - No crossing at a dead end.
  - The proof's `noCross` list removes crossings whose walk to the kerb would leave the parts.
- **Checked on the new plan.**
  - 926 city crossings: 0 at a highway junction, 0 at a slip node, 0 over a flyover; the widest crossed road is 52.
  - 906 are open (172 at lights); 20 are closed because traffic turns in on every walk phase, as 5 of Downtown's are.
- **AI traffic never hits a ped.** Same interval arithmetic as before, `buildBlocks` unchanged. The proof is the original `ped_check` "sim", ported to Lune (`p1_peds.luau sim`):
  - **every one of the 1,879 peds** for **2,400 s** at 0.1 s steps: 45,096,000 ped steps;
  - every crossing moment tested, and every tenth sidewalk moment, with `Traffic.state` + `Traffic.overlapCar` on a 2 x 2 box against the same cars `Traffic.query(…, 20, t)` returns;
  - **2,139,956 crossing moments: 0 overlaps. 4,295,491 sidewalk moments: 0 overlaps.**
  - The nearest any car's centre came to a crossing ped was **10.00 studs** (the zone's edge, 9.5 + margin).
  - **11,780 crossings at lights were recomputed from `RoadNetwork.signalPhase` / `signalOffset`: 0 wrong.**
  - Continuity: 61 jumps, every one at a lap overrun.
  - Laps: 35,943, of which 0.19 % overran and 0 got stuck.
  - Waits: 9.8 s on average at lights (40.3 at most); 2.2 s without lights (48.7 at most).
  - Time by mode: walk 48 %, run 18 %, cross 5 %, wait 4 %, rest 25 %.
  - Per city, every one has 0 overlaps and 0 wrong lights. Overruns are 0 .. 1.0 % per city; Downtown's are 1.00 % on this traffic plan.
  - Cloud Nine: no traffic car ever came within 20 studs of a crossing ped there.
  - Proof file: `tools\p1_data\sim_2400.txt`.

## 5. Looks

The same cast as Downtown: `PedConfig.Draw.Looks` 24, IntroCast's free Roblox heads, hair and clothes through CineRig, at the same scale. Nothing new is uploaded and there is no new art.

## 6. Downtown and Uptown are unchanged (`p1_peds.luau identity`)

- **With `PedWalks` empty, the staged Peds is IDENTICAL to today's.** That covers 90 peds, 83 corners, 76 crossings and 71 open crossings. Every ped's run, speed, look, bounds, period, phase, seed and every step were compared, with `Peds.at` at 40 moments each: 5,138 lines, `%.17g`.
- **With it full, group 0 (ids 1 .. 90) is again IDENTICAL.** No seed shifts, because each city has its own seed (`PedConfig.Seed` + id) and its own ids (id x 1000 + i).

## Choices I made (none of them from the user)

- **Thresholds:** share ≥ 0.6, edge ≥ 0.9, kerb 0.2 .. 0.6, width 6 .. 16, coverage tolerance 1 stud, height tolerance 1.5, MaxGrade 12 %, BuildWithin 2,000.
- **Walking line:** a city ped walks the middle of its sidewalk ± 2.5, like Downtown's line, not Uptown's kerb half.
- **Dead ends:** a stub leg gives each sidewalk a turn-back corner; this is what gives the towns' side streets their people.
- **City ids and seeds:** fixed ids 1 .. 8 with 9 kept for Halo; seeds = PedConfig.Seed + id.
- **No highway junctions:** no corners or crossings at any highway junction.
- **On-demand build.**
- **Exclusions as data:** the proof's corner and crossing exclusions are data in PedWalks, made by the tool.

## Checks to run in phase 2 (Studio)

1. **Real build cost and memory.** `Peds.build` and each `Peds.grow`, CPU and Lua heap (`gcinfo` before and after), on a PC client and on a low-end phone. Lune's Vector3 is a userdata and is slower than Roblox's native vectors, so the Lune numbers are probably upper bounds. That cannot be known without a client.
2. **The original `ped_check.lua` "sim" in edit mode on Roblox's real traffic plan.** The live plan comes from Roblox's `Random`; the harness uses a stand-in. The rule holds for any plan by construction, but the Studio run is the final word.
3. **A floor-ray survey on the city routes** (ped_check "floor"): the real props in the walking lines (lamps, palms, benches), and the kerb-palm trunks on Coral Key's sidewalks.
4. **The towns' dead-end turn and Bowline's graded streets on screen.** The user does the visual testing.
5. **After Z5:** a new sidewalk readback, then `sh p1_loop.sh fresh`.

## Phase 2 would push

Five scripts and nothing in the map:
- `Shared/Peds`
- `Shared/PedConfig`
- `Shared/PedWalks` (new)
- `Server/Services/WantedService`
- `Client/Controllers/PedController`

Each is compared with main's current copy first, because others may have changed them since 11-20.
