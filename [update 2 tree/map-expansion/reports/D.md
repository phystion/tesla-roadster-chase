# Report D: Halo City moves (contract `contracts\D_halo_move.md`)

Files only. Nothing was run in Studio: no Studio or MCP call, no play test, no git, no agent. Plain ASCII, LF.
Written: `35_halo_move.lua` (975 lines), this report, and one marked comment (5 lines) at the top of
`..\city2\layout.lua` (the file before: `pre\halo_move\layout.lua`, byte for byte; nothing else in it changed).
T = (2048, 0, -5120), one constant (`35_halo_move.lua:36`). It was (2048, 0, -4608) in the contract's first hour; no
number in the file or this report comes from that value.

The logic was checked offline only: a Python mirror of the region test (`:73-97`), the chain rule (`:101-118`) and the
three text edits (`:399-476`, `:518-555`, `:560-594`) run on the `src\` copies of RoadNetwork, Missions/Places and
UI/MapData (the scratchpad's `mirror_halo.py`, not kept). Its numbers are below. The world part (what moves in the
place) could not be run anywhere: it is checked by reading only.

## What the file does
- **R** (`:48-97`): City 2's own layout (`C.city2("layout.lua")`, unchanged by the move: it keeps describing the old
  place), chains BeltN + BeltS as one polygon (132 points, box x 6,950 .. 10,850, z -1,050 .. 2,050). `within(x, z, d)`
  = inside it or within d of it; R = d 120; "R grown by 400" = d 520 (`inWide`); `inWideMoved` = the same at +T.
- **The chains** (`:101-123`): a chain moves when all its layout points lie in R, stays when none do; only the Midway may
  have some in and some out (asserted at load). 55 move; the Midway, the Summit Road and the Bayline stay.
- **S** (`collect`, `:215-244`): every Model / part of `Map.City2Buildings` (folders opened); the poles of
  `City2Land.Signals` / `StopSigns` whose pivot is in R; the trees of `City2Land.Woods` whose `Trunk` is in R + 400; every
  Model / part in a moving chain's folder of `Map.Roads.City2` (with the copies 10_clear.lua laid there, attribute MX);
  the pieces in `ServerStorage.MXRemoved.Beds` whose MXParent is a moving chain of `Roads.City2`. Already moved
  things (MXHaloMoved) are skipped, so "apply" twice moves nothing twice.
- **"apply"** (`:797-823`, background, `_G.MX_HaloMove` = phase / done / total / finished / err / report, a yield every
  0.15 s, waypoints "Before Halo City move (apply)" / "Halo City move (apply)"): refuses while `Map.City2Balloons` has a
  part in R or the slip roads are laid (`slipProblems`, `:329-348`, message names the revert). Each thing: a Model by
  `PivotTo(pivot + T)`, a part (and any part under it) by `CFrame += T` (`move`, `:267-291`); then attributes
  MXHaloFrom (the middle of its parts before) and MXHaloMoved = true. The first apply keeps the counts per folder
  (attribute Counts on `ServerStorage.MXRemoved.HaloMove`).
- **"undo"** (`:825-848`, background): everything carrying MXHaloMoved (not inside another such thing) in Map and in
  `ServerStorage.MXRemoved` moved by -T, its attributes cleared; refuses while slip roads are laid on the moved city.
- **"data"** (`:850-885`): RoadNetwork, Missions/Places, UI/MapData and the StringValue
  `ServerStorage.MT2Assets.MapOriginals.MapData`: each new text built, compiled (`loadstring`), and only then written
  (`ScriptEditorService:UpdateSourceAsync`; the StringValue by `.Value`); the text before kept in
  `ServerStorage.MXRemoved.HaloMove.Before.<key>` (attribute Edits = its number of edits), the text written in
  `.After.<key>`. A script already moved is left alone. Waypoints each side.
- **"data-undo"** (`:887-909`): puts Before back byte for byte where the script still holds After; a script changed
  since "data" is left and named (its text before stays in `Before`).
- **"dry"** (`:692-795`, writes nothing): the moving chains; the Midway's nodes in R; things / parts per folder that
  move; the MX copies and Beds pieces; things taken whole with a part outside R (0 expected); every part in R now,
  moving per folder (comparable with the contract's measure) and staying per place with the reason; the Midway's
  pieces in R one by one; balloons and slip pieces in R; every attribute (name, type, count) and value object on and
  under what moves; models with a Base and how many are pivoted on it; every script edit as old -> new (x, z; y never
  changes) with a count per script; RoadNetwork's CITY2 nodes against City 2's layout; the looked-at scripts.
- **"check"** (`:912-975`): S left in R (0); every moved thing shifted by exactly T (the middle of its parts against
  MXHaloFrom, 0.01); every moved thing standing in R + T (a tree's trunk in R + 400 + T; a pole's pivot; anything else
  every part); things / parts per folder = the counts the first apply kept; moved models with a Base pivoted on it;
  RoadNetwork compiles, all its CITY2 nodes where the layout + T puts them (0.006) and the Midway ending at C2MW_61;
  Places / MapData / MapOriginals.MapData compile, 0 places left in R + 400, exactly "data"'s count in R + 400 + T,
  HaloCity's anchor at the moved centre; the looked-at scripts compile and hold no place in Halo City. First line
  "CHECK: n failed".

## Numbers (offline mirror on `src\`)
- **Chains that move (55):** Spoke0-5, SpireRing0-5, Orbit0-5, ShoreDrive0-5, Halo0-5, Skyway0/2/4, BeltN, BeltS, AeroWest,
  AeroEast, OuterN, OuterS, Av8000N/S, Av9800N/S, St0W/E, St1152W/E, Radial1/2/4/5, Link1/2/4/5. **Across R's edge: the
  Midway only**, its nodes in R: C2MW_58, C2MW_59, C2MW_60, C2JW. No point in R: Bayline, SummitRoad.
- **RoadNetwork:** the CITY2 block has 750 nodes and 58 chains; **605 nodes move**; the only node on a moving chain and a
  staying one is C2JW. C2JW (6950, 576) -> (8998, -4544); C2JE (10850, 576) -> (12898, -4544); C2BS_33 (8900, 2050) ->
  (10948, -3070); C2P0 (8800, 576) -> (10848, -4544). New: `node("C2MW_61", 6950.00, 0.00, 576.00)` right after
  C2MW_60's line; the Midway's list ends "C2MW_60", "C2MW_61". 607 edits in all.
- **Places: 32 edits:** spot_spire `at(8830, .., 576, 8790, 576)`; course_needle's start + its 8 rings; course_halo's
  start, 6 rings and the 12 ends of its 6 `CFrame.lookAt` frames; `Ferry.a` (8312, 60, 576) and `Ferry.b` (8810, 120.4,
  576); zone_spiredeck `box(8900, 126.4, 576)`. Stay: spot_balloonfield, spot_chargeplaza, course_popfest,
  course_balloonstair, zone_summit (the mountain, the balloon field, the charge plaza). E.g. the Halo ring (8685, 47.4,
  203.61) -> (10733, 47.4, -4916.39).
- **MapData: 207 edits:** buildings 175 (every C2 footprint, the Spire's drum among them), forest 29 canopies, urban 2
  (the core's two paving squares), districts.HaloCity (8900, 576) -> (10948, -4544). Stay: the sea and the beach
  (water 1, sand 1), the shore line points, the charge plaza and balloon field (urban 2), 33 canopies (one of them has its
  centre in R + 400 and a corner out: a rect moves only when wholly in, `:572-585`).
- **After the edits** a second pass finds 0 places left in R + 400 and exactly 32 / 207 in R + 400 + T (what "check"
  tests).

## Node and edge numbering (contract, data item 1)
`src\Shared\RoadNetwork.lua`: `Nodes` is a table keyed by name (`:84`); `node()` (`:91-94`) only asserts the name is new
and stores it, so a node has no index. Edges get `index = #Edges` in the order `addEdge` runs (`:96-113`); `chain()`
(`:116-126`) adds one edge per pair of its list, in order. The Midway's list keeps its length (its last name C2JW ->
C2MW_61), so it adds the same number of edges at the same point: **every edge keeps its index**. The new node line can go
anywhere before the chain lines; it sits right after C2MW_60's. Readers of `Nodes` (Traffic.graph `:213`, VehicleService
`:162`, `:896`, RoadNetwork.nearestNode, stats) copy or scan it with no use of its order.

## The Midway's pieces in R (they stay)
By the layout: its last nodes C2MW_58 (x 6837.8), C2MW_59 (6875.2), C2MW_60 (6912.6) are within 120 of the beltway's west
side (x 6950); its deck is trimmed 33 short of C2JW, so it ends at x 6917. So its deck pieces from x ~6838 to 6917 (about
three), the barrier pieces beside them and a lamp if one stands there have their Position in R. "dry" lists each by
name and place ("the Midway's pieces in R").

## World places held as attributes / values on or under what moves
Read from every SetAttribute in `..\city2\*.lua`, `build\map\lib.lua`, `breakables.lua`, `ridewalls.lua`,
`sliproads.lua` and this folder's `10_clear.lua`; "dry" also lists every attribute found on the real things.
| attribute | on | what this file does |
|---|---|---|
| `Base` (Vector3, a ground point) | trees and lamps (breakables.lua); signal poles and stop signs (45_signals.lua, OwnBreakable) | **moved by T** (`:278-283`). breakables.lua measures trees' and lamps' again when run, but never the OwnBreakable poles |
| `DeckTop` (Vector3) | Landmarks SkyBridge0/2/4, BalloonPort (58_landmarks.lua) | **moved by T** |
| `C2Rect` (string "cx,cz,ux,uz,hw,hd") | every building of Core / Market / Lower / Shore / Outer (55_buildings.lua) | **cx, cz moved by T** (`:284-289`); 75_map.lua and 55_buildings.lua "kit"/"lift" read it |
| model pivot (WorldPivot, a property) | breakable models (pivot = Base), signals, buildings | carried by PivotTo |
| `RideFaces` (JSON) | buildings tagged RideWall | unchanged: each face is stored against the model's pivot (`src\Shared\AChassis\WallFaces.lua:659-661`) and read back against it (`:699-703`); this folder's `80_ridewalls.lua` measures them again |
| `Crown` (string) | trees | unchanged: rings round Base; breakables.lua measures it again |
| HitRadius, CoreTop, Height, Width, Kind, OwnBreakable, SignalJunction / Phase / Offset, C2KitLift, City2, MX, Night* / Day* | various | not places: unchanged |
| `MXParent` (a path) | Beds pieces | unchanged: the chain folder stays where it is in the tree |
Outside S (they stay, listed for completeness): DeckTop on `City2Balloons`, `C2Was` (CFrame) on `Map.Bounds` walls,
`C2Parent` paths in `ServerStorage.City2Removed`, `City2Stub`, `MXApron`, `RideOnly` on tunnel walls. **Value objects:**
none made by City 2's builders (no ValueBase is created in `..\city2\*.lua`); "dry" lists any found under what moves.
Not attributes but places in data: the Sky Ferry's two ends are `Missions.Places.Ferry.a / .b` (moved by "data");
`BalloonFerryController` holds none (it reads Places.Ferry).

## What stays inside R, and why
`Map.Roads.City2.Midway`'s last pieces (above); `Map.Roads.MXSouth` (the Halo Bridge's start: the planning session
re-lays it); `Map.Roads.SlipRoads` ("apply" refuses until they are reverted); `Map.City2Balloons` stands at the mountain
(asserted). Anything else in R that City 2's builders did not make (none known from reading them: no dock, quest prop
or bench is built in the world, the ferry and the quest courses are drawn by each client) shows in "dry" as "not made by
City 2's builders: look at it".

## Assumptions not checked without Studio (file `35_halo_move.lua`)
1. `:269` `Model:PivotTo` moves the pivots of Models nested inside it too (the docs: "along with all of its descendant
   PVInstances"), e.g. the two trees inside Landmarks.GardenDeck. "check" `:943-944` (and the same line in "dry", before)
   counts moved models with a Base pivoted on it.
2. `:682`, `:811-820` changes made in the background thread between the two waypoints are taken back by Studio's undo to
   "Before Halo City move (apply)" (City 2's `40_roads.lua` relies on the same). The file's own "undo" does not need it.
3. `:862` a StringValue holds 200,000 characters (my memory of Roblox's limit; RoadNetwork is about 125,000 bytes). If
   the limit is lower, "data" stops on that assert before writing anything.
4. `:613`, `:619` `GetEditorSource` returns a script's current text and `UpdateSourceAsync` writes it (this folder's
   `75_map.lua` uses both).
5. `:399-418`, `:453` RoadNetwork in Studio = `src\`: node lines `node("NAME", x, y, z)` written %.2f, each chain on one
   line. "dry" shows it: "RoadNetwork's CITY2 nodes against City 2's layout: 0 off" expected.
6. `:554` Places' CITY2 blocks are marked "-- CITY2 QUESTS BEGIN / END" and "-- CITY2 CODE QUESTS BEGIN / END" and write
   places only as `at(...)`, `pad(...)`, `box(...)`, `V3(...)` (`:529-546`) as in `src\`. A `V3` whose x, z lie in
   R + 400 is a place (the sizes there, V3(112, 12, 112) and V3(84, 12, 84), are far outside).
7. `:560-564` MapData and its MapOriginals copy hold one array a line, with the `--[[C2B]]` .. `--[[C2E]]` pieces as in
   `src\`; `:574` a rect's rot turns it clockwise on the north-up map with its width along (cos rot, sin rot), as
   `..\city2\75_map.lua` writes buildings (rot = atan2(uz, ux)). It decides only rects near R + 400's edge.
8. `:188` every Woods tree has a part "Trunk" (L.fallTree's Tree1 / Tree3; breakables.lua's kindOf needs it); one
   without is judged by its pivot.
9. `:207`, `:343` MXParent and RevertParent are `GetFullName()` paths "Workspace.Map.Roads.City2.<chain>" (common.lua's
   `C.takeOut`, sliproads.lua's `moveAway`).
10. `:335` after the slip roads' revert no slip-tagged part, model or painted stroke remains in a moving chain's folder
   (sliproads.lua `:84-125` deletes them and puts the pieces it took back).
11. `:803-823` how long "apply" takes: about 11,000 parts in about 1,500 things (the contract's counts); not timed.
12. `:664` the looked-at scan reads a place as three numbers in a row; enough to see one in Halo City in Config, Cast,
   BalloonFerryController, MissionController and CineShots (`src\`: none in any).

## Order to run
Runner as for every builder here (`_G.MX_MAIN = true`, `common.lua`, `return C.run("35_halo_move.lua", mode)`).
1. Revert the slip roads: `_G.SlipRevertOnly = true`, then `build\map\sliproads.lua` ("apply" refuses before).
2. "dry": read it against the contract's counts; expect 0 for "taken whole with a part outside R", balloons in R, slip
   pieces, "RoadNetwork's CITY2 nodes against City 2's layout"; the models-with-a-Base line noted for step 6.
3. "apply"; poll `_G.MX_HaloMove` until `finished`, `err` nil.
4. "data" (independent of 3; either order).
5. The MX SOUTH block regenerated from the changed south layout (the planning session, same lock session).
6. "check": "CHECK: 0 failed" (a pivot line that already differed in step 2 is not this move's).
7. Lay the slip roads again; then this folder's `80_ridewalls.lua` and `build\map\breakables.lua` (after the new ground
   is in, so the trees' and lamps' Base are measured on it).
8. Read RoadNetwork, Missions/Places and UI/MapData back to `src\`, `pack.py`.
Undo: slip roads reverted, "undo" (poll), "data-undo"; or the waypoints "Before Halo City move (...)".

## Asked for and not done, or done differently, plainly
- **MXHaloMoved sits on each Model / part a folder holds** (a building, a lamp, a deck piece), not on a chain's Folder: a
  folder has no place, and so "undo" moves exactly what moved even if something is added to the folder later. Two
  things more than asked: attribute **MXHaloFrom** on each (what "check" measures the shift with) and **Counts** on
  `MXRemoved.HaloMove`; and the text written is kept beside the text before (`After`), so "data-undo" never overwrites
  a script someone changed since.
- **"counts per folder equal the dry run's"**: "check" compares with the counts the FIRST "apply" kept, which equal the
  dry run's when nothing changed between them; it prints both for a look against the dry run's printed line.
- **"every node whose (x, z) lies in R is shifted"**: not the Midway's own C2MW_58, _59, _60, which lie in R but stay
  (the Midway stays whole); C2JW moves and the Midway gets C2MW_61 where it stood, as the contract says.
- **`..\city2\75_map.lua` cannot simply be run again**: its anchor line `bounds = { -2300, -1550, 3600, 2950 },` is gone
  (this folder's 75_map.lua rewrote the bounds), and it reads W.City (the old centre) for the paving squares, the
  Spire's footprint and HaloCity. So the text is moved instead.
- **Config and Cast hold no place** (no V3 / CFrame / at / box / pad in either, `src\`); **BalloonFerryController** none
  (it reads Places.Ferry); **MissionController**'s CITY2 hook: colours only; **CineShots**: no shot in Halo City. The
  `src\` search for x 6,800 .. 11,000 with z -1,200 .. 2,200 finds only RoadNetwork, Places and MapData. Scripts that
  exist only in Studio (other sessions' pending pushes) were not searched beyond the five looked-at ones.
- **Left as they are, for the planning session (none is in this contract):**
  - After the move the city lies outside RoadNetwork.WorldBounds (min z -1,550), MapData's bounds, `Map.Bounds` and the
    north edge wall (z -1,540) with its invisible block: nobody can drive there, and VehicleService returns a car found
    outside WorldBounds to the nearest road, until the frame's border is moved.
  - Until the MX SOUTH block is regenerated, HaloBridgeStub0's first edge runs from the moved C2BS_33 (10948, 0, -3070)
    to MXHB_02 (8900, 0, 2170), about 5,600 long (traffic = false; police and GPS may route on it);
    `RoadNetwork.SlipRoads`' row for C2BS_33 is left too (MX SOUTH).
  - The Midway ends at C2MW_61 in the old ground, a dead end with its stop line painted; any stop sign at C2JW facing the
    Midway's approach moves with the junction.
  - Woods trees outside R + 400 stay on the old ground another builder reshapes; their Base needs breakables.lua again.
    Beds pieces that are not from a moving chain stay where they lie ("dry" counts them).
  - The terrain, the edge walls and the bounds are not touched (the contract's "stays").
  - `MXRemoved.HaloMove.Before` / `After` keep about 0.5 MB of text in ServerStorage until "data-undo" removes them.
- Nothing was run: every number here is from the offline mirror on `src\`.
