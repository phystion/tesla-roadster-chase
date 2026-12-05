# Contract U1: CLOUD NINE, THE SKY CITY: ITS ROADS AND EVERYTHING THE REGION BUILDERS NEED

You write a region layout (Luau data + functions, as the four that exist) and whatever small, marked changes this
folder's builders need to build a city on a part-built deck 420 studs up; plus a report. You do NOT run anything in
Studio and use no MCP: the planning session reads every line, runs the builders and fixes what running shows. Files
only, no git, no agents of your own. Another agent writes the rock island itself (contract U2) from the same numbers:
do not write `30_skyrock.lua`.

Project root: `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape` (game "Tesla Roadster Chase": an arcade
driving game; the car boosts, flies short hops, rides walls; low-end phones are the limit).
Work folder: `[update 2 tree\map-expansion\`.

## What the user decided (2026-11-21 / 22, word for word where quoted)
"lets have one of the cities in the sky or part of the city in the sky"; asked: "Its own floating city" (over the sea,
reached by a long climbing road from the mainland; a parachute is sold there; the skydive "Jump out, fall on foot").
On the plan picture `sky_city_plan.png` (this folder; drawn by `tools\sky_city_plan.py`) they chose: the city's streets
**420 up**; the road **"One rising turn round it"**; **"A floating rock island"**; the name **CLOUD NINE**; and the
junction on the old Coast highway by **"Exit and merge lanes"** (about 330 studs of the beach boardwalk come out, kept
in storage). This contract is PHASE 1: the place. The parachute shop and the skydive are phase 2: reserve a lot.

## Read first
- `HANDOVER.md` (rules; never read the root's `CLAUDE.md` whole: 1.7 MB), `reports\L.md` and `reports\J.md` (how a
  layout is checked offline: the game's own `src\Shared\RoadNetwork.lua` and `Shared\Traffic.lua` run in Lune on the
  text the builders would write).
- `common.lua`, `layout.lua`, and the four layouts in `layouts\` (south.lua is the model for sea bridges: profile
  knots, piers, the stubs with `traffic = false`, a fork and a slip row on an OLD highway's node; east.lua for roads
  that climb; `W.Grids`, `W.Slips`, `W.Map`, `W.TrafficCap`, `W.height`, `W.sdf`, `W.roadGap`).
- Every builder a region runs: `10_clear.lua`, `20_terrain.lua`, `40_roads.lua` (and what it wraps in `..\city2\`),
  `60_world.lua`, `45_signals.lua`, `50_sidewalks.lua`, `57_fill.lua` (+ `..\city2\55_buildings.lua` "kit": where a
  building's GROUND HEIGHT comes from), `58_roadside.lua`, `70_border.lua`, `75_map.lua`, `80_ridewalls.lua`,
  `90_check.lua`, `94_map_check.lua`, `build\map\sliproads.lua`.

## The fixed numbers (shared with contract U2: change none of them)
World studs, +x east, +z south, y up. The sea's surface is y -3.0; the old Coast highway's nodes are at y 0.
- City centre C = (2000, 4700). Street nodes at y **420** (a deck's top = node y + W.TOP).
- The rock's top slab (U2 builds it): an oval, half-axes 620 (x) and 500 (z) about C, its top at y 419.8.
- THE ROAD UP: leaves the Coast highway's SOUTH side at its node nearest x 2000 (C132 (1960, 0, 2227), C133 (2020,
  0, 2225): the highway's centre line there runs z 2,225 .. 2,227, half width 34, its south barrier at z about
  2,260) by an exit and a merge lane (`W.Slips`, as south.lua's Halo Bridge leaves the beltway); level (y 0) due south
  along x 2000 over the beach (sand to z 2,380, water from z 2,420) and the sea to the turn's foot F = (2000, 3940);
  then ONE RISING TURN round the city on a circle of radius 760 about C (from its north point, whichever way round
  reads best for a car coming from the north: say which), climbing at 9.5 % or less, back to the north point at about
  y 400, then straight south onto the city: it lands on the ring street's north side at A = (2000, 4300), y 420.
  66 wide like every highway of this job, barriers both sides the whole way, lamps as the bridges have them.
- A spur to the landing islet: a 36-wide street off the level part at (2000, 3300) east to (2180, 3300), y 0 (U2
  builds the islet round its end: centre (2260, 3300), radius 110). A flat mouth with a stop line, no slip lanes.
- THE JUMP RUNWAY is U2's (plain parts off the south rim from (2000, 5100) to (2000, 5400) at y 420): your ring
  street must pass its head at (2000, 5100) with an open mouth there (no barrier, no sidewalk across it, no building).

## What to write
1. **`layouts\sky.lua`**: region "sky" (`W.root = "MXSky"`, `W.label = "MX Sky"`, `W.tag = "sky"`), in the shape the
   other four have, so that `_G.MX_REGION = "sky"` runs every builder:
   - the road up as chains (the level part; the junction's stubs with `traffic = false`; the turn as a curved chain
     of nodes with rising y; the landing), the islet's spur, and the city's streets: a ring street inside the rock's
     rim (at least 60 inside the oval everywhere) and a small grid inside it, 10 to 14 blocks, each block able to take
     buildings of the main area's catalogue at the scale `57_fill.lua` lays them. Street widths as the other cities'.
   - **NO AI TRAFFIC in this phase**: every chain of this region `traffic = false`. The Coast highway's own traffic
     must come out car for car as today (prove it offline: the planner on the new road data against today's:
     same cars, same tours, 0 dropped; gate G1's lesson is in NOTES.md "AI traffic, the rule found by measuring").
   - `W.Grids` = one grid, tag **"SK"**, district "CloudNine"; `W.Slips` = the one junction; `W.Map` (the district's
     name CLOUD NINE at C; road names: "Sky Road" for the road up); no `W.Slabs` (no terrain is written: say what
     `20_terrain` does when a region has none), no border change (the city stands inside the border that is built).
   - `W.height(x, z)`: 419.8 inside the rock's oval, the sea elsewhere; `W.sdf` / `W.roadGap` as the builders need.
   - Piers: the level part over the sea and the first of the climb stand on piers as the sea bridges do; above y 120
     no pier (a pier 400 tall is 20 parts of nothing): say how the turn is held in the report (U2 hangs it from the
     rock by cables if you tell it where: give the list of points in the report).
   - What `10_clear` must take out of the bed (measured in the place on 2026-11-22 along x 1,870 .. 2,130): the Coast
     highway's south barrier pieces (`Map.Roads.Coast.Coast`, parts named `Part`, 2 x 4.2 x 60, at z about 2,260), its
     lamp at (2049, 2186) if in a lane's way; `Map.Coast.Boardwalk` pieces right behind that barrier (`Deck` 18 x 1 x
     31 centred z 2,263 .. 2,276, top y 0.4; `Post`, `Rail` at z about 2,281; `BenchSeat` / `BenchBack` at (1972,
     2280) and (2094, 2274)); `Map.Coast.Beach` props (umbrella poles at (1968, 2333), (2003, 2332); a hut on legs at
     (1903, 2347); a palm at (1897, 2294)). Everything taken goes to `ServerStorage.MXRemoved` and comes back on undo.
     Say whether `10_clear` as written finds parts in `Map.Coast` (it was written for trees, lamps and barrier
     pieces) and change it, marked, if not.
2. **The builders, where they need it (each change small, marked `(2026-11-22, contract U1)`, and with no effect on
   the four regions that stand: prove it offline by running each changed builder's plan for those regions before and
   after):** above all **buildings and sidewalks on a deck with no terrain under it**: where `57_fill.lua`, the kit,
   `50_sidewalks.lua` and `45_signals.lua` take a ground height from terrain rays or from City 2's height function,
   they must take it from `W.height` for this region. Add to `57_fill.lua` a style **"sky"** for tag "SK" (low and mid
   rise, pack buildings at 0.42 .. 0.62, at most 120 tall, pale stone and warm white walls with gold-ochre trim, no
   neon, no kerb trees) and a `TAKEN` row for ONE lot of 60 x 60 on a street near the middle (the parachute shop,
   phase 2: say where). Add `FillSK` to `80_ridewalls.lua`'s `MORE`. Never edit anything under `..\city2\` or
   `build\`: if one of those would need a change, say so in the report instead.
3. **`reports\U1.md`**: STATE first (kept true as you go); every chain with its length and steepest grade; the drive
   from the Coast highway to the city's streets in studs and seconds at 120 and 162 studs/s; the offline planner
   result; each builder change with its lines and the before / after proof; what U2 must know (where the turn passes,
   the points to hang it from, where the ring street's mouth to the runway is, the reserved lot); every assumption
   that needs Studio with its line; and THE EXACT ORDER TO RUN, step by step with the numbers each step should report.

## Rules
Highways 66 wide with no breakdown lane; nothing 1:1 with another city's grid (same systems, new shape); every prop
crashable; a deck piece shorter than 12 studs breaks the planner (report L): none. Write files with your file tool,
never a shell heredoc; helper scripts stay outside the project. Compile-check every Luau file you touch in a real Luau
(Lune at `C:\Users\physt\Desktop\Roblox Games\+1 Jump Verity\world2-work\tools\lune.exe`, another project's tool,
execute only: `require("@lune/luau").compile(source)`).

Files you own: `layouts\sky.lua`, `reports\U1.md`, and marked changes in this folder's `10_clear.lua`, `40_roads.lua`,
`45_signals.lua`, `50_sidewalks.lua`, `57_fill.lua`, `80_ridewalls.lua` where needed. Touch nothing else.
