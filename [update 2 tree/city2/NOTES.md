# City 2: what is built (local copy `[update 2 tree\city2.rbxl`; PORTED INTO THE MAIN PLACE 2026-11-14 on the user's word; never published by us)

Plan: `PLAN.md` (the user's go, 2026-11-14: "Go, highway first"). Studio place name "city2.rbxl"; every builder here refuses
any other place. NOT SAVED by us (we cannot save): the user saves after each stage. Nothing was driven: checks are by code
and edit-mode stills.

The copy started from `maptest2.rbxl` as saved at 10:25 (it holds the mid-map session's skate park, stunt yard, soccer field
and South Link): 35,916 parts / 72,941 instances in Workspace.

## STAGE 6 (built 2026-11-14): THE PLATFORM. City 2 moved 3,400 east, the land one piece, a highway and a beltway
**This section replaces what the stages below say about WHERE things are: the island, its round shore, the land bridge as a
bridge, the Gate Flyover, the West Gate's stub and the wall round the island are gone.**
The user, on the plan's drawing: "Go, as drawn" / "dont make it a cricle, expand the entire platform too" / "not just a
section making it an island". Then, while it was being built: "then port all changes to the live game".

- **Land (`layout.lua` `W.sdf`, `20_terrain.lua`):** ONE platform. Land everywhere north of the old south shore's line
  (z 2290) from the old slab's edge (x 4000) to x 11,424; the sea only along the south, as on the old map. 696 tiles
  (584 shaped, 112 sea). No island, no inlets. The old bridge's level top (16 high, the charge plaza, the balloon field)
  and the mountain with its road and balloon stair stand where they did.
- **Hills (`W.hills`):** rolling ridges up to ~53 high between the old map and the beltway and round the outside of the
  beltway; none inside it; level where the edge walls stand, hills again behind the walls (the horizon).
- **City 2's middle: (8900, 576)** (was 5500). Every core chain, building, landmark and ARIA's quests are laid from
  `W.City`, so the whole core (terraces, six boulevards, three rings, the Halo, the skyways, the Spire, 53 buildings, the
  landmarks) was rebuilt there. The West Gate arch is at x 8240 (40 outside Shore Drive on the main boulevard); the Sky
  Ferry's low stop at (8312, 60, 576).
- **Midway** (highway, the game's look, 96 wall to wall, 2,339 studs): on from the Bayline's old end (x 4800) in two long
  bends (radius 400-550) through the hills, rolling 12 up and down, cut into the hillsides (a bench 70 wide each side), to
  the beltway's west junction. No AI traffic (`traffic = false`: it only joins roads at its west end).
- **The Beltway** (BeltN + BeltS, highway, 96 wall to wall, 12,116 studs round): an irregular loop, not a circle: corners
  (6950, -350) (7900, -1050) (10300, -1050) (10850, 0) (10850, 1500) (9800, 2050) (7700, 2050) (6950, 1500), radius
  450-500. West junction C2JW (6950, 576): the Midway in from the west, the main boulevard on east. East junction C2JE
  (10850, 576). Four more openings in its inner barrier where the links come in (x 8370 and 9430, north and south).
  **In the road data it is a highway (6 lanes, 66): a closed loop, so the game's dense highway traffic runs on it (254
  cars).** No lights on it (a light on a highway emptied its routes: "first light: no free green"): the boulevards and the
  links have STOP signs at it.
- **The outer city's streets (23,100 studs, level ground):** AeroWest / AeroEast (the main boulevard out to the two
  junctions, 52 wide, 4 lanes); OuterN / OuterS (the Outer Avenue, a rounded rectangle x 7500..10250, z -550..1702);
  Av8000 / Av9800 N, S; St0 / St1152 W, E; Radial1, 2, 4, 5 (the core's other four boulevards carried out from Shore
  Drive, bending to meet the Outer Avenue square on); Link1, 2, 4, 5 (on to the beltway). `lay()` in layout.lua makes them
  from corner lists; every corner without a radius is a named node (`C2G<x>_<z>`, m = minus).
- **Lights:** 64 poles at 16 crossings (the six Orbit crossings, the six Shore Drive crossings where the boulevards go on,
  the main boulevard's four avenue crossings). 27 stop signs.
- **Buildings:** the core's 53 + **121 in the outer city** (`55_buildings.lua` mode "outer", never part of "all"; in lots
  both sides of every outer street, the taller pack buildings on the boulevards): 3,785 parts. Ride walls on all 174.
- **Trees:** the bridge's 130 + **700 in groves** over the hills and in the outer blocks' middles (`50_sides.lua` mode
  "woods"; no shadows; breakable like every tree after the breakables pass: 4,530 units in the whole map).
- **Edge wall (`70_wall.lua`, rewritten):** two straight runs, 11,803 studs, 296 pieces: the old north wall's line
  (z -1540) east from (3380, -1540) to x 11,150, then south down x 11,150 to z 2493. **The old east wall (x 3380) and its
  invisible block are moved out** to `ServerStorage.City2Removed.OldEastWall` (400 pieces, attribute C2Parent; "undo" puts
  them back): the old map and the new land are one platform. World bounds x1 11,150 (`60_world` "edge").
- **AI traffic cap (`62_traffic.lua`, new):** `ChaseConfig.Traffic.MaxCars` 700 -> 900 in the copy. Traffic.build: 832
  cars (696 highway), 27 routes, 0 dropped, 1 short route with no car. At 700 the beltway's second direction came out empty.
- **Road data:** 1,281 nodes, 1,349 edges; every chain end reached from Downtown; the farthest is 11,808 studs by road
  (62 s at 190 studs/s, 98 s at 120).
- **Checks (code only):** `90_check` road: 58 chains, 54,989 studs, 15,795 surface samples, 0 off level, 0 car boxes
  blocked; terrain above a road at 3 of 15,640 points (slivers at the edge of sloping decks, cleared afterwards by hand:
  FillBlock Air in whole 4-stud cells; re-read in a LATER call, a ray in the same call still sees the old mesh). Quests
  203 / 0, code quests 36 / 0 (ferry 502 studs, 25 s a trip).
- **Counts:** Workspace 49,655 parts / 101,575 instances (the copy before City 2: 35,916 / 72,941; before this stage
  41,734 / 85,446). Map.Roads.City2 4,067 parts, 536 lights, 1,664 paint SurfaceGuis.
- **Stills:** `stills\stage6_outer_city.jpg`, `stage6_midway_from_above.jpg`, `stage6_midway_hills.jpg`,
  `stage6_beltway_west_junction.jpg`.
- **A scare, not explained:** right after `55_buildings` "all" the five core folders were gone again by the next call
  (58 found no towers to crown). Rebuilt; a ChildRemoved watch since then saw only the expected rebuilds. If buildings
  go missing: run `55_buildings` "all", `58_landmarks`, `55_buildings` "outer" again.
- **Not done / not checked:** nothing driven; the two beltway junctions are flat crossings of a highway with no lights
  (stacked interchanges were in the plan's words: not built); no second tunnel, no long bridge (there is no inlet now);
  the outer blocks' middles are grass and trees; no sidewalks; minimap / world map / road names / district labels for
  any of it; phones (lights, SurfaceGuis) unmeasured; `67_counters.lua` still unapplied.

### 2026-11-18: THE HILL'S BUILDINGS LIFTED OUT OF THE GROUND (main place only; the copy was not open)
The user: "fix new city a lot of the buildings are clipped into the ground".
- **Cause:** `55_buildings.lua` set every base 0.6 under the LOWEST ground under its footprint. On level ground that is
  right (Shore 11, Outer 121: 0.6 in the ground, untouched). On the terraced hill the uphill side was buried: Lower 24
  (2 .. 11.1 studs, ground -0.2 .. 10.3 under one building), Market 6 (3.5), CoreTower1 / 3 / 5 (7.6 .. 7.9), the nine
  other Core towers 1.6. The pack buildings have rooms behind their glass, so the hillside stood inside them.
- **The rule now (`span`, `footOf`, `foundation` in `55_buildings.lua`; "all" / "outer" build this way too):** the base
  0.6 under the HIGHEST ground of a 9 x 9 grid over the footprint; where the ground differs by 0.3+, one concrete part
  `Foundation` (C.WALL, anchored, no shadow) in the model: the outline of the building's foot (its parts 10+ long that
  reach its lowest 3 studs), from 0.04 under the base down to 1 under the lowest ground, flush with the walls.
- **`55_buildings` "lift" (new; "liftdry" lists only):** puts the STANDING buildings right in place, nothing rebuilt:
  PivotTo up, `Landmarks.Crown_<name>` up by the same, the Foundation, `RideFaces` measured again (the ride-walls pass's
  own `WallFaces.analyse`). Safe to run twice. **Run it in `city2.rbxl` when that copy is next opened.**
- **Run in the main place under the lock (19:07:31Z-19:08:45Z, window `instance:bdg-k01`):** 42 moved (+1.0 .. +10.5),
  42 foundations (1.4 .. 10.9 tall), 12 crowns, 164 ride faces on the 42. Waypoints "Before City 2 buildings (lift)" /
  "City 2 buildings (lift)" / "City 2: buildings lifted out of the ground, foundations (checked)".
- **Checked by code after:** "liftdry" again: 0 to change; a 17 x 17 grid under all 174: the most any building is in
  the ground 0.60, none floats (every lowest point 0.6+ under its lowest ground); real overlap test (GetPartsInPart) of
  the 42 foundations and 658 big building parts against everything else: only the three sky bridges' ends in their own
  gate towers, as built; `65_quests` check 203 / 0, `66_codequests` 36 / 0, `90_check` road 0 off level, 0 blocked
  (terrain above the road at 1 of 15,640 points: not from this, no terrain was touched; 0 on 11-14). Workspace 50,466
  parts. One edit-view look at Lower0b1: standing on a grey base. Not driven; the wall ride up a foundation not tried.
- **Round 2, the same day (19:11Z, under the lock): BASES AT GROUND LEVEL.** The user, after the lift: "a lot of
  buildings still need to be raised a few px". Measured: Downtown's buildings stand with their base AT the ground (0.0);
  City 2's stood 0.6 in it (the builder's sink), and a terrace riser just beside three Core towers stood 1.0-1.2 over
  their base. Now `SINK = 0`, the grid reaches 3 past the footprint (`MARGIN`), a foundation from 0.05 of ground
  difference (`FOUND_MIN`). "lift" again: 169 of 174 moved (+0.6 .. +1.1), 42 foundations as before, 694 ride faces
  measured again. After: "liftdry" 0 to change; on a 17 x 17 grid the most any building is in the ground 0.31, none
  floats (0.00); no foundation overlaps anything; quests 203 / 0, 36 / 0; road 0 off level, 0 blocked. Waypoint
  "City 2: building bases at ground level (checked)". The builder between the rounds:
  `pre\55_buildings_after_lift1.lua`. Not seen or driven. (The numbers in the bullets above are round 1's.)
- **Round 3, the same day (19:28Z, under the lock): THE KIT BUILDINGS (Core 12 + Market 6) STAND 5 HIGHER.** The user
  selected MarketBlock1 and 2: "theres still buildings you missed -> i selected 2 still in ground". They stood exactly
  on the ground (Body 22.0 = terrain 22.0). What reads as sunk is the lib's kit building itself (`L.building`): a
  ground floor only 9 high with a 4-stud shop window under 9-stud upper floors. **The user had raised MarketBlock0 and 5
  by hand by 4.3** (found by "liftdry": those two needed only +0.7): that is the look they want. Now `KIT_LIFT = 5`
  for every model with a `Body`: base 5 over the highest ground, the Foundation = the Body carried down (its own
  material, colour and outline, always made), the ground floor's glass (ShopWindow, the 6-high panes) stretched down
  5 (`stretchGround`; model attribute `C2KitLift` = what was given), so the ground floor is 14 high. "lift": 18 moved
  (16 by +5.0, MarketBlock0 / 5 by +0.7), 18 foundations, 12 crowns, 66 ride faces. After: "liftdry" 0 to change; the
  36 Bodies and Foundations overlap nothing but their own crowns / sky bridges; quests 203 / 0, 36 / 0; road 0 / 0.
  Waypoint "City 2: kit towers lifted 5, ground floor 14 high (checked)". The builder before: `pre\55_buildings_after_lift2.lua`.
  The sky bridges stayed where they were (their towers rose 5 past them). Not seen or driven.
  **A lesson: "in the ground" was a look, not a measurement: when the numbers say a thing stands right and the user
  still sees it wrong, look at it from their camera before measuring again.**
- Before: `backups\2026-11-18-city2-lift\pre\`. Undo: the waypoints (the builder's old text is in `pre\`).

### Rebuild order with stage 6
`70_wall` "undo" (if the island's wall is still there) -> `20_terrain` "apply" -> `10_clear` -> `30_tunnel` -> `40_roads`
-> `55_buildings` "all" -> `58_landmarks` -> `57_balloons` -> `60_world` "edge", "net" -> `62_traffic` "apply" ->
`45_signals` -> `50_sides` "all" -> `55_buildings` "outer" (poll `_G.C2_Outer`) -> `50_sides` "woods" (poll
`_G.C2_Woods`) -> `70_wall` "apply" -> `65_quests` "apply" -> `66_codequests` "apply" -> `build/map/breakables.lua` ->
`80_ridewalls` -> `90_check` "road" / "net" / "count", `62_traffic` "check".

## THE PORT INTO THE MAIN PLACE (2026-11-14 18:32-18:39Z, under `build\PORT_LOCK.txt`)
The user, while stage 6 was being built: "then port all changes to the live game". Done right after stage 6's checks.
The project's own record of it is the PUBLISH STATE block "CITY 2: A SECOND CITY ..." in the project's `CLAUDE.md`.
- **How:** `common.lua` also accepts the main place (PlaceId 122379697375766) when the runner sets
  `_G.C2_PORT_MAIN = true` first (`C.main`). Before: `build\tools\verify_all.lua` in the main window: Studio = disk
  273 / 273, no City 2 in it, 36,680 parts. Then the SAME builders in the rebuild order of stage 6 (the main place had
  no island, so no `70_wall` undo), plus `75_map` (below).
- **Scripts:** the builders edit Studio's scripts by their marked blocks (the same code path as in the copy); to keep
  Studio = disk, each changed script was then read back out of Studio by a POST to `port\receiver.py` (local only; writes
  into `backups\2026-11-14-city2-port\stage\`), compared with the backed-up original (only the expected lines differ),
  copied into `src\`, `pack.py` run, `verify_all` again: 274 / 274. Changed: Shared/RoadNetwork, Shared/ChaseConfig
  (MaxCars 900), Shared/Missions/Config + Places + Cast, Controllers/MissionController, UI/MapData; new:
  Controllers/BalloonFerryController. Before: `backups\2026-11-14-city2-port\pre\`.
- **`75_map.lua` (new, in the copy too):** UI/MapData's bounds to x 11,150, the sea and beach south of the new land,
  the core's paving, 175 building footprints, 62 canopies, the shore line carried east; between `--[[C2B]]` ..
  `--[[C2E]]` markers inside MapData's own arrays ("undo" takes them out). The same change is made to
  `ServerStorage.MT2Assets.MapOriginals.MapData` (the mid-map session's `mt2\mapdata.lua` makes MapData again from that
  copy). No names: the city has none yet. Not seen on screen.
- **The city's name: HALO CITY** (the user, asked what the new city should be called on the map: "Halo City").
  `75_map` writes it: `MapData.districts.HaloCity = { 8900, 576 }` (the core's middle) and the row
  `{ id = "HaloCity", label = "HALO CITY" }` after UPTOWN's in UI/MinimapPOI's DISTRICTS (both also in MapOriginals).
  Applied in the copy and, under the lock again (18:43Z on), in the main place; `src` mirrored (`pre2\`, `stage2\`),
  Studio = disk 274 / 274. Internal names stay "City2". No road names for the new roads yet. Not seen on screen.
- **`80_ridewalls.lua` fix:** in the main place the pass took the RideWall tag off the skate park's three `RampBack`
  walls (`mt2\skate3.lua` tags those Models itself; the copy is older and has none). Tagged again (398 tags, as before)
  and the pass now re-tags every `RampBack` under Map.MidPark after it runs.
- **Results in the main place = the copy's:** roads 58 chains / 54,989 studs, 15,795 samples, 0 off level, 0 blocked;
  1,281 nodes / 1,349 edges; Traffic.build 832 cars, 27 routes, 0 dropped; quests 203 / 0, code quests 36 / 0;
  121 outer buildings / 3,785 parts and 700 trees (the same seeds); Workspace 50,424 parts / 102,719 instances
  (36,680 before). Terrain slivers at road edges cleared (0 left, re-read in a later call). Still:
  `stills\stage6_main_place_city.jpg`.
- **Not done:** nothing driven in either place; the user has not seen stage 6; not published (the user publishes).
- `layout_stage5_island.lua.bak` = layout.lua as it was before stage 6 (the island at x 5500).

## The user's words on City 2
- "add a new city as well -> reference night city map for road for the "highway" connecting the two cities, and then kind of
  reference our current city /layout and Big USA city (1) for the city 2. make it unique , make it have unique quests, tasks,
  and layout. hot air balloons, futuristic, etc"
- During stage 1: "for city 2 like in gta add more depth interms of roads not all being flat going up and down/ up
  mountains/down etc. make sure to keep lights and cars that follow traffic laws". My reading (told the user): City 2's
  streets climb and dip (a hill up to the Spire, a mountain road, crests), with street lamps, signals and AI traffic that
  obeys them on its streets; the highway got a rise too. The city's height plan is NOT designed yet: do it before stage 2.

## Stage 1 (built 2026-11-14): the BAYLINE highway, Summit Tunnel, the land bridge and its two roadside places
All numbers are in `layout.lua`.
- **Line.** Straight on from the East Viaduct's end (node CO_HS at 3300, 300) along the viaduct's own heading (15.3 degrees
  south of east), which passes through the middle east mountain's centre (3850, 450); out of the mountain at (4097, 517); a
  600-radius left bend; then due east on z = 576 to the WEST GATE at x 4800. 1,537 studs (1,515 of deck from the Coast
  highway's edge). City 2's centre is therefore (5500, 576), not the plan's (5500, 300).
- **Road** (`Map.Roads.Bayline`, 210 parts, 15 lamps, 44 paint SurfaceGuis): the game's own highway: 2-thick DP Road Wet
  deck, its six painted lanes, DP Barrier jersey barriers both sides, the highway lamp every 56 studs on alternating sides.
  66 wide up to and through the tunnel; from the east mouth it widens over 120 studs to **96 wall to wall** (the same six
  lanes + a 15-wide paved shoulder each side: Night City's highway width; NOT eight lanes as the plan said, because AI
  traffic cannot merge lanes and the game's tunnel fits a 66 road).
- **Rise.** East of the tunnel the land bridge climbs 16 studs (x 4130..4360, 10.9 % at its steepest), runs level
  (x 4360..4530) and comes down (x 4530..4760): two crests. A deck joint turns at most ~4 %.
- **Summit Tunnel** (`Map.CityStunts.BaylineTunnel`, 738 parts, 12 lights, 216 SurfaceGuis): a COPY OF THE GAME'S Coast
  tunnel (curled wall-ride walls with the lips at both mouths, shoulders, roof, lights, portals), turned 74.7 degrees onto
  the axis and stretched from 500 to 512 (axis t 314..826). Its two TunnelWalls' `RideOnly` normals were turned with it. It
  is 110 between walls (the plan said 72 wide, 460 long). The bore was cut in eight 64-stud pieces and read again: 255
  points, 0 without a floor, 2 with terrain above the deck at the very edge, 2 with no roof terrain (at a mouth's corner).
  The Coast tunnel's dark / echo treatment (if any reads `RoadNetwork.Tunnel`) does not know this tunnel.
- **Junction.** The Coast highway's east barrier, the visible east wall (3 panels, 3 posts, barrier) and the invisible edge
  block are opened exactly the road's width at CO_HS; 4 trees stood in the bed. Everything taken out is in
  `ServerStorage.City2Removed.Beds` (attribute `C2Parent`), the 5 pieces laid again beside the opening carry `City2Stub`.
  The viaduct's STOP sign still stands there; the crossing has no signal.
- **New land** (Terrain): from the old slab's east edge (x 4000) to x 7328, z -2400..3744: a land bridge (x ~3990..4900,
  z ~96..1056) and City 2's round shore (centre 5500, 576, radius 800; flat for now), a sand beach sloping to the old sea's
  floor (-22), the old sea's level (-3) all round. The old mountains' overhang past x 4000 is kept. Under the road the
  ground is bare and 1.2 lower.
- **Charge plaza** (`Map.City2Land.ChargePlaza`, 44 parts, 3 lamps): south of the road on the level top (x 4365..4525,
  z 650..780), through the barrier opening at x 4445: a paved lot, a white canopy 100 x 44 with a cyan edge over ten
  chargers, a 46-long ramp (30 %) up onto its roof (14 over the lot): over it and off its east end.
- **Balloon field** (`Map.City2Land.BalloonField`, 14 parts, 2 lamps): north of the road: a paved strip and three round
  launch pads 52 across. NO BALLOONS YET (stage 4).
- **Trees** (`Map.City2Land.Trees`): 130 of the game's fall trees (Tree1 / Tree3) over the bridge, clear of the road.
- (Stage 1 ended in a round turning plaza at the West Gate; stage 2 removed it: the west boulevard runs on from there.)
- **World.** Invisible bounds east wall x 3612 -> 6712 (3 walls moved, attribute `C2Was`; 4 new north / south pieces,
  attribute `City2`); `Map.WorldMax` = (6700, 960, 2950). The copy's `ReplicatedStorage.Shared.RoadNetwork` has a marked
  block `-- CITY2 BEGIN .. END` (36 nodes BL_02..BL_37, chain "Bayline", highway, `traffic = false`) after the map-test
  block, and `WorldBounds` max x 6700. Streaming settings untouched (min 64, target 1024, StreamOutBehavior Default).
- **Breakables.** `build/map/breakables.lua` was run over the whole copy: the 130 trees and 20 new lamps break like the
  rest (Breakable tags 3,522 -> 3,728).
- **Counts.** Workspace 35,916 -> 37,217 parts (+1,301), 72,941 -> 75,268 instances (+2,327); lights 706 (+32, no shadows).

## Stage 2a (built 2026-11-14, the user's "Go, hilly streets"): City 2's streets on a terraced hill, lights, AI traffic
All numbers are in `layout.lua` (the "CITY 2, stage 2" block). Still NOT saved by us, nothing driven.
- **The hill.** Round, centre (5500, 576), in three LEVEL terraces: the shore at 0 (r 600 and out), the mid terrace at 22
  (r 240..360), the top at 32 (r 140 and in), with smooth climbs between (steepest 13.8 % on the outer climb, about 15 %
  on the inner). Every crossing lies on a level terrace, every climb ends in a crest. Pavement terrain inside r 372, grass
  outside. (Terraces, not one dome: the user's "stop doing these random weirld looking grass balls".)
- **Six boulevards** (`Spoke0..5`, 52 wide, 4 lanes, the game's markings): from the Spire ring (r 100) down to Shore Drive
  (r 620), every 60 degrees; spoke 0 runs west and on to the Bayline's end, widening to the highway's 96 (the stage-1
  turning plaza is gone).
- **Three hexagonal ring streets** (36 wide, 2 lanes; each side crosses a boulevard square, corners rounded):
  the Spire ring (apothem 100, level 32, 673 round), the Orbit (apothem 300, level 22, 2,038 round), Shore Drive
  (apothem 620, level 0, 4,229 round).
- **Lights and signs.** Traffic lights at the Orbit's six crossings and at the West Gate crossing (Shore Drive x the west
  boulevard): 28 poles at 7 junctions, built as the old city's are (`Map.City2Land.Signals`, tag TrafficSignal: the game's
  own TrafficSignalController cycles them; two poles on each phase at every junction); the seven junction names are added at
  the END of the copy's `RoadNetwork.Signals` (old junctions keep their places and so their offsets). 11 STOP signs where a
  boulevard ends on a ring (`Map.City2Land.StopSigns`). A white stop line before every crossing. 102 street lamps on
  alternating sides (one every 75-80 studs), all breakable.
- **AI traffic.** On every City 2 street: `Traffic.build` on the copy: **531 cars (was 504), 24 tours, none empty**. The
  road rules give 28 approaches under lights, 12 under a stop rule.
  **None on the Bayline or on the west boulevard's last 80 studs** (chain "WestGate" in the road data): AI cars never
  enter a highway from a road, they turn round at the junction. Tried and measured: the Bayline as a highway with traffic
  -> 360 cars, the old Coast highway's tour empty (the cars' turn at the West Gate); the Bayline as a 4-lane road -> 359
  cars, the Coast tour empty again (the turn at CO_HS). Police, GPS and players use it.
- **Road data.** The CITY2 block now holds 253 nodes and 26 chains (Bayline, Spoke0..5 + WestGate, SpireRing0..5,
  Orbit0..5, ShoreDrive0..5); the network loads with 784 nodes / 829 edges.
- **Counts.** Workspace 38,217 parts / 79,541 instances (the copy before City 2: 35,916 / 72,941; stage 2a alone: +1,000
  parts, +4,273 instances, most of them the painted lines' frames). `Map.Roads.City2` 828 parts, 102 lights, 506 paint
  SurfaceGuis; signals + signs 190 parts, 92 SurfaceGuis. Lights in Workspace 808, no shadows.
- **Checked by code:** all 25 chains, 11,687 studs, 3,258 surface samples every 10 studs: 0 off level (worst 0.10), 0 car
  boxes blocked; terrain above a road's surface at 1 of 5,240 points; every chain end reached from Downtown and back (the
  farthest, C2H3 on the east shore: 6,468 studs, 34 s at 190 studs/s).
- Stills: `stills\stage2_streets_overview.jpg`, `stills\stage2_west_gate_boulevard.jpg`.

## Stage 2b (built 2026-11-14, the user's "Go, Halo + mountain" + "adjust and add a barrier to the map too")
Asked which barrier, the user chose: **"Full edge wall like the old map"**. Still NOT saved by us, nothing driven.
- **The Halo** (`Halo0..5` under `Map.Roads.City2`): a level hexagonal expressway on piers at 40, apothem 430, 2,901 round:
  the game's highway (66 wide, six lanes, jersey barriers, lamps standing on the barriers). 22 clear over the six
  boulevards, over the outer hillside (ground 9..18 there). Piers every 72 (two columns + a cap), none over a road.
- **Gate Flyover** (617): leaves the Bayline's south side at the east end of the bridge's level top (x 4530, a new opening
  in the barrier beside the charge plaza), turns east and climbs beside the west boulevard (9.3 % at its steepest) to the
  Halo's west side at (5070, 670). 36 wide, barriers, piers.
- **Three skyways** (`Skyway0/2/4`, 367 each): from the Spire ring's corners on the hilltop (32) straight out over the
  Orbit's corners (15 clear) to the Halo's corners (40); 7.8 % at their steepest. 36 wide, barriers, piers. The Halo's inner
  barrier is open where each lands, its outer one where the flyover does.
- **The mountain** (terrain, north of the land bridge on its own peninsula x 4150..4970, z -470..200): one long face
  climbing north at 33 % from z 170 to a 150-high top, flat for 40 studs inside its shore, a steep back, rock on the upper
  part and along the road's cuts.
- **Summit Road** (1,789; `SummitRoad`): off the Bayline's north opening (x 4445), through the balloon field's strip, east
  and round to the mountain's foot at (4730, 172), then up the face in three legs and two hairpins at 12 % to a round pad
  (radius 46) at (4330, 125, -250). 36 wide, the game's street markings, lamps; its bench is cut into the hillside (up to
  ~25 deep) and fades back over 36 studs.
- **The edge wall** (`70_wall.lua`): the old map's own wall (jersey foot + corrugated panel on posts, 18 tall, following the
  ground), 7,627 studs in 193 pieces (579 parts in `Map.EdgeWall`, attribute City2): from the old east wall at z 162 east
  along the mountain's north foot, round the whole new shore 26 studs inside the waterline (the mountain's peninsula, City
  2, the land bridge's south side), back to the old east wall at z 989. 84 invisible full-height blocks 5 studs behind it
  (`Map.EdgeBlock`, attribute City2). So the sea can no longer be reached from the new land; the wall hides it from street
  level. 2 old forest trees in its line are in `ServerStorage.City2Removed.Wall`.
  NOT adjusted: the old east wall itself (three panels out at the highway's opening; that stretch now stands inside the
  enclosed area), the invisible world bounds (x 6712, already moved in stage 1).
- **Road data:** 401 nodes and 37 chains in the CITY2 block (932 nodes / 981 edges in all). The Halo, the skyways, the
  flyover and the Summit Road carry NO AI traffic (as the Bayline: a road that meets a highway makes AI cars turn round
  there). `Traffic.build`: 531 cars, 24 tours, none empty (unchanged from stage 2a).
- **Stop signs** now 14 (three more where the skyways leave the Spire ring; none on raised decks or at the Bayline).
- **Faults the checks caught and fixed:** the flyover's and the Summit Road's first deck lay back over the Bayline's
  shoulder (a trim longer than the chain's first segment: the builder now swallows that point); a 2.4-high step where the
  summit pad met the still-climbing road (the last 52 studs are level now); bare ground painted under raised decks
  (terrain is capped only under decks on the ground).
- **Counts.** Workspace 39,830 parts / 83,405 instances (the copy before City 2: 35,916 / 72,941; this stage: +1,613
  parts, +3,864 instances). `Map.Roads.City2` 1,775 parts, 174 lights, 916 paint SurfaceGuis, 87 pier columns, 63 deck
  lamps. Lights in Workspace 879 (no shadows); SurfaceGuis in Workspace 4,160.
- **Checked by code:** 36 chains, 18,097 studs, 5,061 surface samples: 0 off level (0.25; 0.8 on the Summit Road, whose
  deck twists in the climbing hairpins: worst 0.69), 0 car boxes blocked; terrain above a road's surface at 3 of 8,280
  points (deck edges, at most 0.13); all 33 chain ends reached from Downtown and back (the farthest, a Halo corner: 6,657
  studs, 35 s at 190 studs/s); breakables pass run again (3,943 tags).
- Stills: `stills\stage2b_overview.jpg`, `stills\stage2b_flyover_halo.jpg`, `stills\stage2b_summit_road.jpg`.

## Stage 3a (built 2026-11-14, the user's "Go, buildings"): 50 buildings and the Spire (`55_buildings.lua`)
Still NOT saved by us, nothing driven. Everything is from the game's own building kit (no new meshes or textures).
- **Measured first:** `ServerStorage.MapProps.Buildings.Pack` = 12 big mesh buildings of 11..44 parts (footprints 119..290,
  79..290 tall; Downtown uses them at x0.61), `Prefab` = the kit towers of 108..456 parts (not used). `L.building` = the
  lib's one-body glass tower / concrete block with fins: 41..49 parts.
- **Core** (`Map.City2Buildings.Core`, 12 glass towers by `L.building`, 354 parts): in the three whole blocks between the
  Spire ring and the Orbit a 58 x 58 tower (330 / 280 / 300 tall) and a 138 x 40 slab (170 / 150 / 190); in the three
  blocks a skyway crosses, twin 40 x 40 towers (290 and 250) either side of it, 51 from its line.
- **Market** (6 concrete blocks 118 x 48, 70..96 tall, 342 parts): one per boulevard between the Orbit and the Halo, on
  the side whose corner has no skyway.
- **Lower** (23 pack buildings at x0.38..0.8, 693 parts, tallest 232): beside every boulevard between the Halo and Shore
  Drive: a tall one turned to face the boulevard (building_08 / 07) or a broad tower (building_05), then a lower one.
- **Shore** (9 pack buildings at x0.4..0.7, 244 parts): outside Shore Drive, facing it.
- **The Spire** (93 parts, in the middle of the Spire ring): a plaza 160 across; a dark glass drum 88 tall; a helix ramp
  round it, 4 turns of 8 flat pieces, 24 wide with an outer rail, 8 % on its centre line (22 up a turn, 20 of headroom),
  entered from the plaza on the drum's east side going south; a level deck 112 across at 120.4 (88 above the plaza) with
  a cyan line under its rim and its WEST side open (a launch towards the highway); a needle on to 420 with three cyan rings
  and a beacon. The helix pieces are flat, so each joint twists a little (up to ~0.4 at the outer edge).
- **Placing rule:** a building stands 12+ studs from every deck's edge (raised decks included: nothing under the Halo or
  a skyway), 46+ inside the waterline, 14+ from the next building; its base is sunk to the lowest ground under its
  footprint [WRONG on the hill, changed 2026-11-18: 0.6 under the HIGHEST ground, on a Foundation; see "THE HILL'S
  BUILDINGS LIFTED" above]. 4 wishes found no room and were left out (one lower, three shore).
- **Wall rides.** `80_ridewalls.lua` = the game's ride-walls pass with City 2 added to its set: the 50 buildings carry tag
  RideWall and 196 rideable faces. **Do not run the stock `build/map/ridewalls.lua` on this copy:** it tags a fixed list of
  folders and un-tags everything else (run once by mistake: it un-tagged the 50 buildings, the Summit Tunnel's two walls
  and the map-test session's six stunt-wall copies; the new pass put all of them back: 279 tags, as before).
- **Counts.** Workspace 41,556 parts / 85,238 instances (the copy before City 2: 35,916 / 72,941; this stage: +1,726
  parts, +1,833 instances).
- **Checked by code:** the road check again with the buildings in place: 5,061 samples, 0 off level, 0 car boxes blocked;
  0 footprint points within 10 studs of any deck.
- Stills: `stills\stage3_skyline.jpg`, `stills\stage3_spire_helix.jpg`.

## Stage 4 (built 2026-11-14, the user's "Balloons next"): 15 hot air balloons  [14 since stage 5b: the one by the Spire went, the Sky Ferry docks there] (`57_balloons.lua`, `Map.City2Balloons`)
Still NOT saved by us, nothing driven. Built from plain parts (no imported mesh; nothing was asked of the Creator Store).
- **A balloon** (14 parts; the tethered ones 15): a round envelope 64 across (a ball, a three-step skirt, a glowing band,
  a crown), four cables, a glowing burner, and instead of a basket A ROUND LANDING DECK 56 across (solid, a glowing rim)
  with 26 studs of open air between deck and envelope: a flying car comes in from the side and lands on it. Six two-colour
  looks. SmoothPlastic (Fabric turned every colour dull under the game's light). A thin tether down to whatever is under
  it. Model attributes `BalloonId`, `DeckTop` (Vector3), `DeckRadius` for the quests.
- **Where** (deck top x, y, z):
  the stair from the balloon field to the summit: Field1 (4395, 62, 430), Field2 (4495, 88, 430), Field3 (4445, 114, 430)
  over the three launch pads, Stair4 (4470, 150, 285), Stair5 (4420, 180, 110), Stair6 (4390, 184, -85), Summit
  (4360, 187, -280) by the summit pad. Hops, deck edge to deck edge: 0-44 across and +26..46 up on the pads, then 91 / 126 /
  ~141 / ~141 across and +36 / +30 / +4 / +3 up.
  Gate1 (4690, 78, 470) and Gate2 (4850, 92, 455) north of the highway towards the West Gate.
  Spire (5382, 132, 576): 34 from the Spire deck's open west rim, 11.6 above it.
  Halo1 (5500, 102, 98), Halo3 (5914, 102, 815), Halo5 (5086, 102, 815): 62 over the Halo's three corners with no skyway.
  Plaza (4455, 104, 860) over the charge plaza's south side.
  Big (4445, 262, 420): x1.8 (deck 101 across), high over the balloon field, no tether.
- Nothing else stands in any balloon's own space (checked: deck to crown). 209 parts, 239 instances.
  Workspace 41,765 parts / 85,463 instances.
- **Nothing moves and nothing is a quest yet.** The plan's ferry balloon (ride it) and poppable balloons need code.
- Stills: `stills\stage4_balloon_stair.jpg`.

## Stage 5 (built 2026-11-14, the user's "Go, quests"): six City 2 quests as data (`65_quests.lua`)
Still NOT saved by us, NOTHING PLAYED: the mission system was never run with them.
- **Where the data is:** in the COPY's own scripts only, `ReplicatedStorage.Shared.Missions.Config / Places / Cast`, in
  blocks marked `-- CITY2 QUESTS BEGIN .. END` (+ the six ids in `Config.Order` between `--[[CITY2]]` marks). The project's
  `src\` is untouched, so the copy's three modules now differ from it (Config 41,745 -> 49,005 bytes, Places 39,461 ->
  42,943, Cast 19,798 -> 21,078). No new code, no new world pieces: tokens, rings and people are drawn by the game's own
  clients from this data; the checkpoint pads are the balloons' decks themselves (`roof = true`).
- **Three people** (looks from catalog items the cast already wears):
  PIPER, balloon pilot, on the balloon field's strip (4380, 16.36, 492); ARIA, Spire keeper, on the Spire's plaza
  (5430, 32.36, 576); ZED, charge attendant, on the charge plaza (4396, 16.36, 690).
- **Six quests in three arcs** ($13,500 of first clears, none above $3,000):
  | id | title | giver | kind | what | time | reward |
  |---|---|---|---|---|---|---|
  | balloonstair | BALLOON STAIR | PIPER | tokens | a token 3 over each of the seven stair balloons' decks; every deck a checkpoint pad; FLY never runs out | none | $2,000 |
  | summitrun | SUMMIT RUN | PIPER | reach | the summit pad (zone_summit), up the mountain road or however | 75 s | $1,500 |
  | needle | THREAD THE NEEDLE | ARIA | rings | seven rings round the Spire (95 out, 14 up each, 74 apart), the eighth on its deck; FLY never runs out | 60 s | $2,500 |
  | halolap | HALO LAP | ARIA | rings | a ring over the middle of each of the Halo's six sides (430 apart), each across its road, any order | 90 s | $2,000 |
  | fullcharge | FULL CHARGE | ZED | deliver | a power cell to KENJI on the Downtown garage (4,289 studs in a line, ~5,300 by road) | 120 s | $2,500 |
  | borderrun | BORDER RUN | ZED | escape | lose the police for 2:00 (chase stages 2 -> 4, one every 40 s, 8 s of grace) | - | $3,000 |
  The second of each pair needs the first (`after`). Icons: existing MapIcons names (m_firstflight, m_lookout,
  m_cloudring, m_megajump, m_coffee, m_escape). 23 conversations, NPC lines only, never the car's brand.
- **A side effect to know:** THE BOSS's GETAWAY opens once EVERY arc is complete, so the three new arcs (balloons, spire,
  charge) now also stand between him and a player who never beat him (those who did keep him: Rules.unlocked).
- **Checked by code:** `65_quests.lua "check"` on the modules as they are (required from a throw-away copy of the folder):
  205 checks, 0 failed (every giver / target / spot / course / zone / convo / emote exists, lines 4-16 words, `after` inside
  its own arc, first quests open from the start, every arc completes, rewards <= $20,000); 267 scripts compile. Against the
  world: the three people stand exactly on their floors with nothing solid round them; every stair token is 3.0 over a
  deck and every pad lies on its deck; the needle's rings 1-7 are clear, the eighth and the Halo's six stand on their
  decks; the summit zone's bottom is on the pad.
- **Not done / not checked:** nothing played (MissionService, the fall fade back onto a deck under an envelope, the
  rings' drawing, the chase, the three people's look in game); the plan's two code quests (POP FESTIVAL, SKY FERRY) and
  the two QUESTS counters; no new map icons; no quest dressing round the people; Missions.Reveal has no group for
  these (nothing of theirs is hidden).
- Undo: `C.run("65_quests.lua", "undo")`.

## Stage 3b (built 2026-11-14, the user's "District landmarks"): `58_landmarks.lua`, `Map.City2Buildings.Landmarks`
Still NOT saved by us, nothing driven. 108 parts; Workspace 41,873 parts / 85,595 instances.
- **Measured first:** the buildings left only narrow pockets (about 100 long on each block's corner line inside Shore
  Drive, wider squares of 50-110 outside it by the wall), so the landmarks are compact; the game's stunt loop (233 parts,
  186 x 310) and a banked oval do not fit and were not built.
- **West Gate:** two dark pylons 150 tall with cyan lines, 104 apart, either side of the road at x 4840 (between the
  highway's end and Shore Drive), an arch across at 62 (58 clear over the road).
- **Sky bridges (3):** 62 x 16 decks with rails and a pink line, 150 over the ground between each pair of twin towers,
  across the skyways. Model attribute `DeckTop`.
- **Balloon Port** (block 0, at 4975, 273): a mast 100 tall, a round dock 48 across at 96, an amber rim and beacon.
- **Neon Arcade** (block 1, at 5329, -111): three light arches 30 wide, 26 high over a paved lane; nothing solid.
- **Labs Launch** (block 2, at 6009, 84): a kicker 32 wide, 46 long, 16 high, its lip towards the city (over Shore Drive).
- **Sky Docks** (block 3, at 6022, 1080): one mast, three round pads 32 across round it at 18 / 36 / 54.
- **Garden Deck** (block 4, at 5650, 1280): a 30-long ramp up to a deck 36 x 30 at 12, two of the game's trees in
  planters (breakable).
- **Crowns:** a cyan line round the roof of each of the 12 core towers.
- The five pocket pieces look for their own free spot in their block (10+ from any deck's edge, clear of every building's
  footprint, inside the wall), nearest the middle first: all five found one. Road check again: 0 off level, 0 blocked.
- Not built from the plan's list: the Helix Labs oval, stepped garden terraces, twin gate towers at Shore Drive (the
  lower city's buildings stand there), sidewalks.
- Still: `stills\stage3b_west_gate.jpg`.

## THE USER ON CITY 2 AS BUILT (2026-11-14, while the counters were being written)
"there are too many weather balloons, this city isnt bad but it needs to be way bigger and take up more space"
- **Balloons cut from 14 to 5** (`57_balloons.lua`): only BALLOON STAIR's stair is left, five balloons from the balloon
  field's first launch pad up the mountain's face to the summit pad: Stair1 (4395, 62, 430), Stair2 (4450, 110, 250),
  Stair3 (4420, 150, 70), Stair4 (4390, 176, -110), Stair5 (4360, 187, -280); hops, deck edge to deck edge, 117-132
  across and 48 / 40 / 26 / 11 up. Gone: the two more over the field's pads, the two by the highway, the three over the
  Halo, the one over the charge plaza, the big one. The Sky Ferry (client-drawn) is the only other balloon. BALLOON STAIR
  (`65_quests.lua`) re-pointed at the five (5 tokens, 6 pads; PIPER's lines say "five"): check 203 / 0; code quests 36 / 0.
  POP FESTIVAL's forty party balloons are quest tokens (drawn only while that quest runs): unchanged; say so if asked.
  Workspace 41,734 parts / 85,446 instances.
- **The counters were NOT applied.** `67_counters.lua` is written (metrics `balloons` / `balloonLands`, a breakable kind
  "Balloon", a server module BalloonLandService) but it would have stood 63 more party balloons about the city, the
  opposite of what the user asked: it was never run. Nothing of it is in the place. Ask before running it.
- **"way bigger": a plan, shown to the user, waiting for their go (nothing built):** an OUTER CITY round today's city on
  its north, east and south sides (240 degrees; the west third stays the land bridge, the mountain and the gate):
  land out to 1,580 from the middle (3,160 across; today 800 / 1,600: about 2.9 x the area, about the old map's Ring),
  two more ring streets (apothem 960 on a 14-high terrace, a new Shore Drive at 1,300), the five boulevards other than
  the west one carried out to it and four new avenues between them from today's Shore Drive outward (outer blocks ~420-560
  wide, ~340 deep), ~110 more of the game's pack buildings, ~17,000 more studs of street, lights at ~9 new crossings, the
  edge wall moved out; world bounds x 6700 -> ~7,200, the terrain slab to x ~7,700. Estimated +6,500 parts / +14,000
  instances (-> ~48,000 / ~100,000).

## THE USER AGAIN, moments after "Go, outer city" (2026-11-14): THE CURRENT PLAN, waiting for their go
"needs to be furthur away and way bigger. see nnight city map for the highway layout to this new city"
The outer-city build was stopped before anything was laid (only reading had been done). Nothing of it is in the place.
**Plan shown to the user (one drawing; nothing built):**
- **Further away:** City 2's middle moves from (5500, 576) to about (8900, 576), 3,400 further east. Downtown to its
  middle ~9,000 studs by road (47 s at 190 studs/s, 75 s at 120; today 5,500 / 29 s).
- **The highway, Night City's layout** (its highway is a beltway round the city with stacked interchanges, long sweeping
  curves, hills and tunnels, not a road into the middle): what is built stays (East Viaduct -> Summit Tunnel -> the land
  bridge with the charge plaza, the balloon field, the mountain and its road -> the West Gate at x 4800); then ~2,900
  studs of new sweeping highway over new hills (a second tunnel through a ridge, a long bridge over an inlet, two places
  to stop); then it splits into a BELTWAY round the city, an ellipse 3,800 x 3,300 (~11,200 round), with six stacked
  interchanges, one where each boulevard meets it.
- **Way bigger:** today's city (the terraced hill, the Spire, the Halo, the 50 buildings, the landmarks) is moved to the
  middle of the ring as its core (every city chain is laid out from W.City's centre); round it the outer city of the
  last plan, all the way round this time (two more ring streets, the six boulevards carried out to the beltway, six
  avenues between them), ~170 more of the game's pack buildings. About 9.8 M square studs inside the beltway (today 2.0 M).
- **Cost (estimate):** ~+40,000 studs of road (26,000 of streets, 14,100 of highway), about +13,000 parts / +28,000
  instances (-> ~55,000 / ~113,000; the live game has 34,741 / 71,323). World bounds x -> ~11,050 (the film stage at
  x 11,500+ is at z -12,000: clear). AI traffic: the beltway at highway density would pass ChaseConfig.Traffic.MaxCars
  (700; 531 planned now): raise it in the copy or thin it.
- **To rework when it moves:** the West Gate arch, the Gate Flyover, the Sky Ferry's stops and ARIA's quests follow the
  city; PIPER and ZED stay on the land bridge; the old site at x 5500 becomes hills.

## Stage 5b (built 2026-11-14, the user's "Build code quests"): POP FESTIVAL and SKY FERRY (`66_codequests.lua`)
Still NOT saved by us, NOTHING PLAYED. Code in the COPY's scripts only (the project's `src\` is untouched).
- **POP FESTIVAL** (PIPER's third quest, after SUMMIT RUN; tokens, 45 s, $1,500): forty party balloons 3.5 over the balloon
  field (8 x 5, 17 x 25 apart). Data: `course_popfest` with `look = "balloon"`. **Code: 14 lines in the client's
  `MissionController`** (marked `-- CITY2`): one more require (Places) and, in `makeToken`, a course whose row says
  look = "balloon" gets its tokens as coloured balls 6.4 across instead of the cyan gem. Their pick-up, chime, burst and
  every server rule are the tokens' own.
- **SKY FERRY** (PIPER's fourth, after POP FESTIVAL; reach `zone_spiredeck`, no time limit, $1,500): **new client
  module `StarterPlayerScripts.Controllers.BalloonFerryController`** (5,841 bytes; the client Bootstrap loads every module
  there). A balloon with a 56-wide deck runs between `Places.Ferry.a` (4912, 60, 576: low over the west boulevard inside
  Shore Drive) and `.b` (5410, 120.4, 576: beside the Spire deck's open west rim, level with it): 502 studs, 20 studs/s
  on average (eased: 30 at most), 25 s a trip, 8 s at each stop, 66 s a cycle. Every client draws it for itself from the
  server's clock (not replicated, as the traffic). Its deck is solid. **Why it moves the car itself:** the car's arcade
  chassis (AChassis/Arcade) works on world velocity and knows nothing of moving ground, so each frame the ferry moves,
  this player's own car (ClientMode Driving) or character resting on the deck (within 26.5 of its middle, from 1 under
  its top to 9 over) is moved by the same step (`Model:PivotTo`). The quest itself only asks for the Spire's deck, so
  flying there also clears it.
- The static balloon that stood beside the Spire's deck is gone (the ferry docks there): 14 static balloons now.
- **Checked by code:** `66_codequests.lua "check"`: 36 checks, 0 failed (rows, lines, order, `after`; the ferry's own
  functions on the real data: it waits at a, waits at b, the cycle closes, the largest step in a 60 Hz frame is 0.50, who
  counts as riding, a rider carried from a ends on the deck at b; its top at b is level with the zone's bottom); the six
  data quests' check again: 205 / 0; 268 scripts compile; the ferry built by its own code in the edit view: 12 parts,
  upright, its deck's top at 120.40 at b; nothing solid inside the ferry's box (66 across, deck to crown) anywhere along
  its trip; the forty balloons: none inside anything, all 2-6 over the ground, none within 10 of PIPER.
- **Not done / not checked:** nothing played. The ride is the part most in need of a drive: a car parked on a deck that
  is moved by PivotTo each frame (its own physics may still creep or bounce), getting on at the low stop (the deck is 60
  up: FLY), other players' cars seen riding. No task counters ("Pop balloons", "Land on balloons": the QUESTS panel's
  pools were not read). The balloon tokens keep the cyan halo ring and the cyan burst.
- Arcs now: balloons has 4 quests (BALLOON STAIR -> SUMMIT RUN -> POP FESTIVAL -> SKY FERRY); the eight City 2 quests
  pay $16,500 in first clears.
- Undo: `C.run("66_codequests.lua", "undo")` (before undoing 65).
- Still: `stills\stage5b_sky_ferry_preview.jpg` (the ferry built by its own code at its Spire stop, in the edit view).

### Still to do after stage 3a
- The district landmarks of the plan (Balloon Port tower, Sky Docks pads, Helix Labs oval, Garden Terraces, Gateway
  towers), sky bridges between the core towers, sidewalks, neon / futuristic dressing: the city is the game's own buildings
  plus glass towers and the Spire so far.
- Balloons (stage 4), quests (stage 5); street names, minimap, district labels; the dip; a signal at CO_HS.
- Nothing driven: the helix, the deck's open side, wall rides on the new buildings, streets between buildings at speed.

### Rebuild order with stage 3a
... -> `50_sides` "all" -> `55_buildings` "all" -> `58_landmarks` "apply" -> `57_balloons` "apply" -> `65_quests` "apply" -> `66_codequests` "apply" -> `70_wall` "apply" -> `build/map/breakables.lua` -> `80_ridewalls` ->
`90_check`.

### (as of stage 2b) Still to do
- The dip; a signal at CO_HS; the old east wall's gap beside the highway.
- Sidewalks, buildings and landmarks (stage 3), balloons (stage 4: the summit pad and the field's pads are their places),
  quests (stage 5); street names, minimap, district labels.
- Nothing driven: the Halo at speed, the 12 % hairpins, the skyways' mouths, the wall.
- Phones: 916 + 216 + 100 more SurfaceGuis than the copy had, 879 lights: measure before this goes anywhere.

### Rebuild order with stage 2b
`20_terrain` "apply" -> `10_clear` -> `30_tunnel` -> `40_roads` -> `60_world` "edge", "net" -> `45_signals` ->
`50_sides` "all" -> `70_wall` "apply" -> `build/map/breakables.lua` -> `90_check` "road" / "net" / "traffic" / "count".

### (as of stage 2a) Stage 2 still to do
- The raised HALO expressway (planned: on piers above the Orbit's terrace) and its ramps; the flyover from the bridge top.
- The mountain road ("up mountains"), the dip.
- No sidewalks, no buildings (stage 3): the blocks between the streets are bare pavement / grass.
- Street names, minimap, district labels; a signal at CO_HS; 506 more paint SurfaceGuis is a phone cost to watch.
- Nothing driven: the crests at speed, AI cars on the climbs and at the lights, the signals' cycle in play.

### Rebuild order with stage 2
`20_terrain` "apply" -> `10_clear` -> `30_tunnel` -> `40_roads` (all chains; or `C.run("40_roads.lua", "City2")`) ->
`60_world` "edge", "net" -> `45_signals` -> `50_sides` "all" -> `build/map/breakables.lua` -> `90_check`.

## Stage 1: checked by code (`90_check.lua`)
- road: 453 surface samples every 10 studs (centre and both carriageways): 0 off its level (worst 0.10), 0 of the car
  boxes blocked; terrain above the road's surface at 0 of 640 points outside the tunnel, 0 of 165 in it and at its east mouth.
- net: the network loads (567 nodes, 599 edges); a path D1 (Downtown) -> BL_37: 5,008 studs (26 s at 190 studs/s, 42 s at
  120), and back; `RoadNetwork.route` from Downtown reaches the West Gate; CO_HS reads as a "ramps" highway junction.
- traffic: `Traffic.build` on the copy's own modules: 504 cars, 9 tours, none empty (the same as before the Bayline).
- Stills: `stills\stage1_junction_west_portal.jpg`, `stills\stage1_land_bridge_stops.jpg`.

## Not done / not checked
- Nothing was driven: the tunnel's wall ride on a turned copy, the two crests at speed, the canopy ramp, the crossing at
  CO_HS in a chase, phones.
- Planned for the highway but not built: the foothill kicker and billboard arch west of the tunnel, the summit balloon and
  launch ramp on the mountain, the balloons, the West Gate's stacked interchange (comes with the Halo), signs / gantries.
- AI traffic is off on the Bayline (a dead end until the city's streets exist). Police and GPS use it.
- The visible east wall has three panels out: wider than the road on its south side.
- The land between the old east wall (x 3380) and x 4000 is now inside the world (three mountains, woods): nothing built.
- Minimap ground picture (`UI/MapData`), road names, district labels, signals, coins (`CoinConfig.points` spreads its coins
  over the whole network's length, so some now lie on the Bayline), streaming settings.
- City 2 itself: stages 2-5.

## Rebuild (edit mode, city2.rbxl only; file server `python -m http.server 58761 --bind 127.0.0.1` from the project root)
`local C = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/%5Bupdate%202%20tree/city2/common.lua", true))()`
then `C.run(<file>, <mode>)` in this order (each is idempotent; background jobs report in `_G.C2_Terrain` / `_G.C2_Roads`):
1. `20_terrain.lua` "apply" (undo: "undo", tiles east of x 4192 only)
2. `10_clear.lua` "dry" then "apply" (undo: "undo")
3. `30_tunnel.lua` "apply" (re-cuts the bore; run 40 after it)
4. `40_roads.lua` (also caps the terrain under every level deck)
5. `60_world.lua` "edge", then "net" (undo: "edge-undo", "net-undo")
6. `50_sides.lua` "all" (or "charge" / "field" / "trees"; "undo" empties Map.City2Land)
7. `build/map/breakables.lua` (the game's own pass, whole map)
8. `90_check.lua` "road" / "net" / "traffic" / "count"
After any terrain re-run, run `40_roads.lua` again (its terrain caps).
