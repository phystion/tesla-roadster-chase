# Report G: a road's share of today's AI traffic (contracts/G_trunk_traffic.md)

Files only: no Studio, no MCP, no git, no agents. `src\` and `build\` untouched. The planner WAS run offline: the
Luau runtime Lune 0.10.5 is on this PC (`C:\Users\physt\Desktop\Roblox Games\+1 Jump Verity\world2-work\tools\lune.exe`,
another project's tool, only executed), with Roblox's datatypes from `@lune/roblox` and a stand-in for `Random`
(section 4 says exactly what that proves and what it does not).

## 1. What I wrote
- `stage_traffic\src\Shared\Traffic.lua` (86,569 -> 89,473 bytes; original in `stage_traffic\pre\src\Shared\Traffic.lua`
  = `src\` of 2026-11-21, unchanged there since 11-13).
- `stage_traffic\src\Shared\RoadNetwork.lua` (+3 lines, found by `grep "contract G"`; original in
  `stage_traffic\pre\src\...` = `src\` of 2026-11-21 11:50Z, with the MX SOUTH block). See section 7 before carrying it over.
- `tools\g1_traffic.lua` (206 -> 479 lines; original in `pre\before_density\g1_traffic.lua`). Every old option works as
  before; the new ones are in its header and in section 5.
- `Traffic.inflate`, `Traffic.state` / `at` / `query`, the wire format (`Traffic.Version` stays 4) and every reader of the
  plan are untouched: only `Traffic.build` decides where cars sit, on the server, and the wire carries the result.

## 2. The option and how the planner applies it
**In the road data:** a chain option like the file's others: `chain("NorthernCauseway", { ... }, { kind = "highway",
density = 0.35 })` = "this road asks for 35 % of the cars the planner puts on it today". `RoadNetwork.addEdge` copies
`o.density` onto every edge of the chain (`RoadNetwork.lua:110`; nil when the chain does not set it, so the edge tables
are exactly today's). `Traffic.graph` reads it (`Traffic.lua:245`: a number, else 1).

**Which share a route takes (`Traffic.lua:2176-2190`): the LARGEST share of the roads it drives, a road without the
option counting as 1, clamped to [0.05, 1].** Why: a route's cars all drive its whole closed loop at one timetable, so
one route can only carry one share; taking the largest means no road ever gets fewer cars than it asks for, so none
of today's roads (none carries the option) is thinned because a new road shares a route with it. Stubs with
`traffic = false` have no lanes, so they never count. In this network's own rule (gate G1) a trunk's band never leaves
its body chain (stub, body, stub) and a ring expressway is one chain, so a trunk or ring route takes exactly its own
share. Consequence, measured offline: a STREET network thins only where every road of its routes carries a share
(Downtown's `City` alone at 0.4 thinned no route: the only 2 routes on it also drive North, South, West, Park, Uptown's
streets and the dirt roads; every `road` at 0.4 thinned 29 of 31 street routes, those 2 stayed at 1 for their dirt
roads). Below 0.05 counts as 0.05 (`MIN_DENSITY`, line 95: 0 would divide by zero; `traffic = false` is the way to
have none), above 1 as 1 (gaps can only grow).

**What changes on a thinned route: only which cars sit on it. Its timetable (keys, slots, start, slowed lane middles,
waits at lights and signs) is the one it has today**, because the share is applied after `schedule()`:
- **A highway band** (`clusterCars`, lines 1962-2085): every gap between clusters, and the gap the fill single looks
  for, is 1 / share as long: `gapMin = Gap.Min / density` (line 1971), the random share and its cap
  `scale = (Gap.Mean - Gap.Min) / density` (1972), the loop's seam (2030), `Fill.Over / density` (2079) and the fill's
  clearance from both clusters (2085). `LaneGap` (two cars of one lane) and `Stagger` (the cars inside a cluster) stay,
  and an aligned route's cluster fronts still snap to its slots. So the same pattern as today, stretched: as even as
  today's spacing, every guarantee checked by the same lines with bigger numbers.
- **A street (or dirt) route** (2267-2270): each slot is filled `share` as often (`Empty = 1 - (1 - Empty) * share`, the
  planner's own way of filling sparser slot grids, as `div` does). The slots stay, so lights, signs and conflicts are as
  scheduled. NOT evenly: random per slot, as today's street cars are (section 9).
- **Every other route keeps its cars, car for car (2279-2287).** A thinned route's cars are first drawn exactly as today
  from `rng` / `fillRng` and dropped, then placed again from a stream of its own, `Random.new(seed + 2 + i)` (`i` = its
  place in the plan). So the shared streams move on as without the option and every later route gets the same numbers.
  (Without this, thinning one trunk would re-roll every route after it.) `info.thinned` counts thinned routes.
- **With no chain carrying the option every number is today's:** every route's share is exactly 1, both `< 1` branches
  are skipped, and `clusterCars` divides by 1 (x / 1 is exactly x in IEEE doubles: line 1970's comment). Proved below.

## 3. What the planner guaranteed, and why it still holds
| Guarantee | With the option |
|---|---|
| No two cars overlapping | Within a band: clusters >= Gap.Min / share apart (>= Gap.Min), one lane >= LaneGap, the seam the same; across routes: timetables unchanged, cars only on scheduled slots / fronts. Offline: 0 spacing breaks on every band route, and box overlaps the same with and without shares (section 4). |
| Crossings and lights | Timetables unchanged (the tool checks it: "timetables changed 0"); bands never meet a light; street cars only on their slots (offline: 0 off slot). |
| Pedestrians (`Shared/Peds`) | `buildBlocks` takes each car present (`c0 = car.lag - tour.o - car.slot * tour.h`, its intervals mod its route's period) and assumes no number of cars or spacing: a thinner plan is just fewer intervals. Offline: `Peds.build` runs on every thinned plan; 76 / 76 crossings identical when the thinned roads have no crossing; with every street at 0.4, 10 crossings' intervals change (4,874 -> 4,853). |
| 0 dropped routes, 0 forced turns | Decided before any car is placed: identical with and without shares (offline 0 / 0 in every run). |
| No randomness that is not seeded | The new stream is `Random.new(seed + 2 + i)`, built from the same seed on the server (only the server builds; clients inflate the wire). |

## 4. What I proved offline, and how
**The harness** (my scratchpad, temporary: `C:\Users\physt\AppData\Local\Temp\claude\b07dc0221fa454cb\a97a133f-102d-4c53-ae8f-953c4e45b1e8\scratchpad\`,
`harness.luau` + `test_*.luau`, run `lune.exe run test_today.luau` there): the game's own `Traffic.lua` (old = `stage_traffic\pre`,
new = `stage_traffic\src`), `RoadNetwork.lua`, `ChaseConfig`, `Config`, `TrafficCars` / `Atlases` / `Hulls`, `Peds`,
`PedConfig` loaded from disk with a fake `script` / `require`. Two stand-ins: `Random` is an xorshift32 (Roblox's is not
available), and **Lune 0.10.5's `CFrame.lookAt` is wrong** (it negates the look's Z: looking +Z it returns LookVector -Z),
so the harness builds lookAt as Roblox does (look, right = look x up, fromMatrix). Before that fix both directions of
every curved highway "conflicted" and 6-9 routes dropped; after it the harness reproduces the planning session's Studio
records closely, so it measures the real planner:
| Network | Studio (records) | Offline |
|---|---|---|
| Pre-stage-1 road data (G1 base) | 832 cars (696 express), 27 routes, 0 dropped | 839 (695), 25, 0 |
| Today's (`src` RoadNetwork, MX SOUTH) | 1,469 cars, 47 routes, 0 dropped | 1,458 (1,214), 40, 0 |
| The whole planned network (G1 full) | 5,113 (4,628), 69, 0 dropped, 0 forced | 5,072 (4,587), 65, 0, 0 |
(Car numbers differ a little because the stand-in Random pairs lanes and picks phases differently.)

**Identity (the hard requirement), old vs new `Traffic` on the same data, no share:** today's network: the wire as 1,499
lines (every route's keys, n, h, o, slow, stop, K; every car's slot, model, paint, k, lag, gap, offset at `%.17g`)
identical; every one of 1,458 cars' CFrames identical at 3 moments (largest difference 0); the new module built twice
identical. The whole planned network: 5,138 lines identical, 5,072 cars' poses identical at 2 moments. This is exact
only between two builds with the SAME generator; in Studio the tool does the same comparison with Roblox's (section 5).

**What-ifs on the new Traffic** (shares set on the loaded edges, as the tool does):
| Run | Result |
|---|---|
| Today's: CoastBridge 0.35, HaloBridge 0.5, CRing 0.6 | 1,458 -> 1,215 cars; CRing 161 -> 92 and 157 -> 93 (x0.57 / x0.59), Coast Bridge 114 -> 43 (x0.38), Halo Bridge 86 -> 47 (x0.55); 36 routes identical car for car, 4 thinned, timetables changed 0, other routes changed 0 |
| Today's: the island's streets (CAv / CSt / CLink) 0.5 | 13 routes thinned, their cars 94 -> 60 (per route x0.25 .. x1.25: random per slot); 27 identical, 0 others |
| Today's: every `road` 0.4 | 29 routes thinned, street cars 244 -> 132; 11 identical; 2 kept at 1 by the largest-share rule |
| Today's: 0.05 / 0.01 / 0 | all taken as 0.05: CRing 161 -> 8, Coast Bridge 114 -> 5, Halo Bridge 86 -> 4; no error |
| Planned: every trunk 0.35 | 5,072 -> 3,175 cars; Northern Causeway 1,052 -> 371, Bayshore West 465 -> 172, Bayshore East 445 -> 152, Eastway 354 -> 130, Westway 231 -> 84, North Spur 197 -> 69, Coast Bridge 116 -> 40, Halo Bridge 86 -> 31 (trunks 2,946 -> 1,049 = x0.356); rings, Coast, beltway and all streets unchanged; 57 identical, 8 thinned, 0 timetables changed, 0 others |
| Planned: trunks 0.35 + rings 0.6 | 2,795 cars; A / B / C Ring 310 / 323 / 310 -> 181 / 198 / 184 |
- **Spacing** (every band route, from the wire): clusters at least Gap.Min / share apart, one lane at least LaneGap: 0
  breaks in every run, before and after (tightest cluster gap x1.03 of its minimum today, x1.15 planned; tightest
  same-lane gap x1.000 of LaneGap). A highway at 0.35 ends up at x0.34-0.38: LaneGap and Stagger do not stretch.
- **Box overlaps** (`tests\chase\traffic_test.lua`'s measure, 120 s at 0.25 s): 97 with and without the island's shares
  (bridges and ring, or its streets), the same car pairs; 22 with every street at 0.4, all at the same places. **Not from this change: all are at Halo
  City's lights (C2H4 and others): a car turning past the nose of a car waiting at its line, 9.4 studs centre to centre,
  above `ConflictGap` 7.8 (`ChaseConfig.lua:1334`), so the scheduler does not separate them, while their boxes touch.**
  It is the stand-in Random's schedule; whether Studio's has it is unknown: run `overlap` on Studio's plan (section 5).
- **The tool itself, run offline** on a fake `game` (relay = the files on disk): `compare` identical (1,499 lines,
  poses identical, `studioTrafficIsPre` true); shares by name and kind (thinned 2, locality right, overlaps equal);
  Studio's old Traffic given shares (`thinned = nil`, nothing changes); **`density = 0.35` written into the
  CoastBridge chain line of the STAGED RoadNetwork: thinned 1 (114 -> 43): the road-data path works**; the same data
  with the old Traffic: nothing thinned; `rn = "stage"` + `compare`: identical; the old planned-network path
  (`base = false`, cut / cutEnd, maxCars) runs as before.

## 5. How to run the comparison (Studio, edit mode, nothing written to the place)
```lua
local HS = game:GetService("HttpService")
local run = loadstring(HS:GetAsync("http://127.0.0.1:58761/%5Bupdate%202%20tree/map-expansion/tools/g1_traffic.lua", true))()
run({ base = true, compare = true })  -- poll _G.MX_G1.finished; then _G.MX_G1.err, .report
```
- `report.compare`: "old (studio) N cars ...; new (stage) ...; identical: L lines" or "DIFFERENT: first at line L" with
  both lines. `report.poses`: "identical: N cars x 3 moments" or the first car / component that differs.
  `report.studioTrafficIsPre`: whether Studio's Traffic is `stage_traffic\pre`'s. After the new Traffic is pushed:
  `run({ base = true, compare = true, old = "pre", new = "studio" })`.
- A what-if: `run({ base = true, traffic = "stage", density = { CoastBridge = 0.35, HaloBridge = 0.5, CRing = 0.6 },
  overlap = { seconds = 120, dt = 0.25 } })` -> `cars`, `tours` (routes), `dropped`, `forcedTurns`, `cpu` / `wall`
  (planning time), `shares` (roads with a share in effect), `thinned`, `perRoad`, `before` (the same Traffic with every
  share cleared: per road before -> after), `locality` (routes identical / thinned with "timetables changed" / OTHER
  routes changed: must be 0), `overlap` / `overlapNoShare`, plus the old `perTour` and DROP lines. `densityKind =
  { highway = 0.35 }` gives a kind a share (it would hit today's highways too: name the new trunks instead).
- The whole planned network as gate G1 measured it: `python -I tools\g1_network.py full` (rewrites
  `tools\g1_network.json`, your file), then `run({ rn = "backups/2026-11-21-map-expansion-stage1/pre/src/Shared/RoadNetwork.lua",
  maxCars = 20000, cut = T, cutEnd = T, traffic = "stage", compare = true, density = S })` with
  `T = { Westway = 1, Eastway = 1, NorthSpur = 1, NorthernCauseway = 1, BayshoreWest = 1, BayshoreEast = 1, CoastBridge = 1,
  HaloBridge = 1 }` and `S` the same names with a share each (`{ NorthernCauseway = 0.35, ... }`). Both json variants
  predate the MX SOUTH block and the new world layout: on today's RoadNetwork they lay the south twice (offline: 10
  routes dropped that way).
- `rn` / `traffic` / `old` / `new` take "studio", "stage", "pre" (Traffic only) or a path under the project root.
  Each build is ~1 s of CPU today, ~1.5 s for the planned network; `compare` adds two, a share one more.
- Not changed, found on the way: the tool's `slip` option still looks for `RoadNetwork.SlipRoads = {}`, which today's
  RoadNetwork no longer has (MX SOUTH's rows are in), so that option stops with "the SlipRoads line was not found".

## 6. The client's cost as the plan grows (read from `TrafficController.lua`; counts offline, nothing timed)
- **Every frame** (`frame`, line 1172, RenderStep "RoadsterTraffic"): for each car drawn (`active`: at most `MaxRendered`
  56, picked within `RenderRadius` 700, + up to `MaxWrecks` 6 wrecks): one `Traffic.state` (0.72 us per car in an old
  Studio record, CLAUDE.md), wheels within 320, a ViewCull test (out of view: no part writes), its part CFrames, then one `BulkMoveTo`
  and `checkContacts` (line 930) over the same cars. **Bounded by MaxRendered: it scales with the cars near the player,
  not with the plan.** Cars within 700 on the planned network, offline: Downtown 19, Halo City 41, Coral Key 14,
  mid-trunk 28-30 (10-12 with the trunks at 0.35).
- **Every 0.25 s** (`pick`, line 547): `Traffic.query(plan, focus, 700, t)` (`Traffic.lua` line 2440, staged 2483,
  unchanged): a route-box test for EVERY car of the plan; for each car whose route box (+700) holds the player, its arc
  position (`carArc`: a cached vertex index, else a binary search) and distance; a pose for those within 700, a sort,
  pool acquire / release. **This is what grows with the plan**, and long routes have huge boxes (a trunk's covers
  everything between its ends).
  Planned network, offline: box tests 5,072 (3,175 with the trunks at 0.35); arc positions at Downtown 954 (661), mid
  Northern Causeway 1,052 (371), mid Eastway 799 (282), Halo City 335, City A 429. (Testing each route's box once
  instead of each car's would cut the box tests to ~65; not done, not asked.)
- **Once per plan** (`Net.listen("TrafficPlan")`, line 1361): `Traffic.inflate` (every route's geometry, sliced at
  10 ms), then `Shared/Peds` and `Shared/Train` build from it: they grow with the total route length and the car count;
  memory ~12 numbers per route vertex + one table per car. The wire as JSON, offline: today's 84 KB, the planned network
  211 KB, 165 KB with the trunks at 0.35, 156 KB with the rings at 0.6 too.
- Other per-frame readers (DriveController, PedHitController, the cockpit screen) use the drawn cars only.
- Server: `TrafficService` near misses at 20 Hz per fast player (`Traffic.query` radius 32) and cops at 10 Hz per cop
  (radius 24): N box tests each, so N x (players + cops) per tick.
- **To measure** (low-end phone, full plan, no share vs shares): `pick`'s `Traffic.query` time at Downtown and mid
  Northern Causeway; `frame` with 56 cars in Downtown (the option does not change it); join time of inflate + Peds +
  Train and memory; the TrafficPlan payload's real size and arrival; the server's two loops at 16 players / 22 cops.

## 7. Carrying the edits over
- `RoadNetwork.lua` is rewritten in Studio by this job's builders, but only by text surgery: `60_world` "net" (through
  `city2\60_world.lua`) replaces its own marked block, the WorldBounds line and the Signals list, starting from Studio's
  current source, so a line pushed into `addEdge` survives every later run. **Do not copy the staged RoadNetwork over a
  newer one: carry its 3 lines** (`grep "contract G"` finds both places): line 110, in `addEdge` after the `traffic =`
  line: `density = o.density, -- contract G (2026-11-21): the chain's share of today's AI traffic (Shared/Traffic); nil = all`,
  and the 2 doc lines 20-21 in the Edge list at the top. The line is the whole of the behaviour; the doc lines are words.
- `Traffic.lua` is not touched by any builder: the staged file replaces `src\Shared\Traffic.lua` whole.
- Either can go first: the old Traffic ignores `density` on edges; the new Traffic with the old RoadNetwork sees none
  (addEdge drops it); only both together and a chain carrying the option change anything.
- **Writing a share into the road data is not done** (not my files): the builders' option text comes from
  `city2\60_world.lua` `optsOf` (lines 89-98), which returns fixed strings for highways (`'{ kind = "highway" }'`): a
  layout chain's `density` has to be emitted there (and set in `layout.lua` / `layouts\`). Put it on the trunk's BODY
  chain (the stubs carry no traffic); on every chain of a trunk if its body is several chains.

## 8. Assumptions I could not check without Studio
1. `Traffic.lua:2284` `Random.new((seed or TC.Seed or 0) + 2 + i)`: every offline number used a stand-in generator, so
   Studio's counts and a thinned route's exact cars will differ (offline 5,072 vs Studio 5,113 on the same network).
   That nearby seeds give unrelated streams in Roblox's `Random` is assumed (at worst two thinned routes look alike).
2. `Traffic.lua:1970-1972, 2079, 2190`: with no share, `x / 1 == x` and `math.clamp(1, 0.05, 1) == 1` exactly, so today's
   arithmetic is untouched. True in IEEE doubles and shown in the Luau VM offline; the tool's `compare` shows it in Studio.
3. The share reached: highways x0.34-0.38 at 0.35, x0.55 at 0.5, x0.57-0.59 at 0.6 offline; streets random per slot.
4. `Traffic.lua:2238`: `MaxCars` (1,600 in ChaseConfig today) counts a thinned route's kept cars. Once the cap is
   reached, "every other route keeps its cars" no longer holds (later routes get the freed room); the full network needs
   the cap above the planned total.
5. Every client cost in section 6 is a count, not a time; Lune's datatypes are far slower than Roblox's, so no offline
   time means anything.
6. The pre-existing overlaps at Halo City's lights (section 4): in the stand-in's schedule only; Studio's unknown.
7. Pedestrians: shown that `Peds.build` runs on thinned plans and is unchanged where no thinned road crosses a sidewalk;
   the crossing rule itself (no car in a crossing zone) on a thinned plan is checked in Studio by
   `backups\2026-11-20-peds-wanted-daynight\tools\ped_check.lua` (not run).
8. The TrafficPlan remote with a 165-211 KB plan: size limits and arrival time on a phone unmeasured.

## 9. Asked for and not done
- Street traffic takes the option but is thinned per slot at random (as today's streets are filled), not evenly; on a
  short street with a handful of slots the count can come out anywhere (offline x0.25 .. x1.25 per route at 0.5).
- No share is written into the road data, no builder changed (section 7), nothing measured in Studio or on a phone.
- The planned json variants were not regenerated for the MX SOUTH block or the new layout (`tools\g1_network.json` is
  not mine to rewrite).
