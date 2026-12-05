# Map expansion: notes (started 2026-11-21; the brief is `prompts\map-expansion.md`)

Nothing is built or planned yet. This file holds the user's words, what the two reference maps are, and their numbers.
Next: the user's answers to the opening questions -> measure the main place -> `PLAN.md` here -> their yes -> build.

## The user's words
- 2026-11-20: "we need a separate long prompt to really do 2 major updates. 1 to the map, expanding it a LOT to make it
  significantly bigger, and then also another for a numerous amount of car models i need to generate with meshy first".
- 2026-11-21: "for map expansion i need you to look at 2 local maps in map testing server. i think its called high way and
  night city. Dont use the same models as the buildings themselves are 2d images, not 3d models which is important
  because the car needs to climb on buildings and fly "not through" the buildings. High way is especially good for
  showing off the large size and connecting cities we need, and then the night city is a good structure of a city but
  with the 3d buildings -> you may create new buildings in similar style too".
- 2026-11-21: "dealership we dont actually need since we have the garage building already, but we do need the bank done,
  and also the map expansion". (The bank and garage stand since 11-20: `Workspace.Map.GarageBank`. Not part of this.)

## The user's answers to the opening questions (2026-11-21, word for word where they typed)
1. How the expansion relates to Halo City (keep and add beyond / grow Halo itself / rework it): **"expand way more, see
   how the other 2 maps are sigificantly bigger, we need to make it like those"**. No option picked. My reading (in the
   plan for their yes): Halo City is kept and itself grown a lot, and new cities are added beyond it.
2. Size: **"C: 60,000 x 24,000"** (about 24x today's area; three new cities, 80,000+ studs of highway, 5+ minutes end
   to end).
3. Direction: **"all around with sea bridges, but make it so the water at the edges of the map theres a boarder in
   place so players cant goo over the water anymore"**.
4. Weakest device: **"Low-end phones, as today"** (no area may put more parts or lights round the player than Downtown
   does today).
5. Sidewalks and pedestrians (new cities + Halo / new only / none): **"halo city is okay, the best is the main city we
   have in the middle, unless thats halo city"**. My reading: Downtown is the standard to build to (it has sidewalks,
   pedestrians, lights); Halo City is fine as it is. So new cities get Downtown-style streets with sidewalks and
   pedestrians; Halo City's existing streets are not reworked.
6. AI traffic: **"Everywhere, raise the cap"**.
7. Quests: **"yes add quests in the same structure for now. you can add unique quests if you see fit for a
   city/theme"**.
8. Where to build: **"Straight in the main place"** (so: under `build\PORT_LOCK.txt`, stage by stage, waypoints, never
   saved or published by me; never while a heavy pass would freeze someone's play test).

## THE PLAN IS APPROVED (2026-11-21): `PLAN.md`, picture `plan_overview.png`
Asked with the plan in front of them (world 60,000 x 24,000, three new cities, eight highways, the sea border, Halo
City left as built), the user answered:
- Build it? **"Yes, build it"** (as drawn, Bayshore West / East included).
- The sea border: **"Outside the outer shores"** (one border round the whole world; the water between the lands stays
  open to a flying car).
- First region: **"South island"** (Coast Bridge + Halo Bridge + the island + City C).
- City names: **"You suggest names"** (three names per city are put to them before the first city's map data is made;
  until then CITY A / B / C).
So also settled by their yes: Halo City is not reworked and gets no sidewalks in this job; Downtown is the standard
for the new cities' streets.

## Today's main place, measured 2026-11-21 (edit DataModel, read only)
- Workspace 50,713 parts / 103,041 instances / 1,254 lights / 5,024 SurfaceGuis. Streaming target 1,024, min 64.
- Roads (RoadNetwork): 1,281 nodes, 1,349 edges, 86 chains, 105,289 studs (road 59,704, highway 41,844, dirt 3,740);
  93,079 carry AI traffic; 34 signals. WorldMin (-2300, -60, -1550), WorldMax (11150, 960, 2950).
- Within 1,024 studs: Downtown (0, 0) 14,570 parts / 213 lights; Downtown SE (300, 300) 14,816 / 228; Uptown 9,923 /
  193; Halo City's middle 4,694 / 192; Halo outer NW 3,237 / 142; the Midway 813 / 30; the beach 3,907 / 95.
- Per folder (parts): Roads 8,683 (City2 4,067 with 536 lights and 1,664 paint guis; Coast 1,407; Flyovers 1,117;
  Ring 992), Downtown 9,390, Forest 5,865, City2Buildings 5,743 (Outer 121 models = 3,785), Uptown 4,677, Coast 3,143,
  CityStunts 2,775, City2Land 2,484, MidPark 2,146, EdgeWall 1,294.
- Junction points used by the plan: Coast highway west side (-2000, 612), south side (700, 2150); Ring north (360,
  -1150); C2JE (10850, 576); BeltS south side (9800, 2050).
- A tool gotcha: `string.format("%d", x)` with a non-integer x fails the whole call as "Unknown error" (two calls lost
  to it): floor first.

## Fixed points (from those words; not open)
- Every building is a solid 3D body the Roadster can drive up (RideWall) and land on; nothing a car can pass through.
- Nothing is copied from the reference maps (their buildings are pictures on meshes with no solid body: measured below).
- No dealership. Garage and bank untouched.
- The testing-server place and the two map files are LOOK ONLY (nothing changed, saved or played there).

## Which maps "high way" and "night city" are (my reading, told the user)
The experience "[MAPS] Testing Server" has three places; the user named their buttons themselves on 11-14
(`..\maps-server\NOTES.md`): OPEN FIELD (Dayton County), NIGHT CITY, HIGHWAY.
- **"night city" = the start place** (PlaceId 89129405486061, the Studio window " [MAPS] Testing Server";
  file `D:\[Roblox Dev\Maps\Car city\Night City Map.rbxl`).
- **"high way" = the HIGHWAY place = the Shuto Expressway map** (PlaceId 117222574228254; file
  `D:\[Roblox Dev\Maps\Car city\Shuto Expressway.rbxl`). Its window was NOT open on 11-21 (only Night City's was, and
  the PC had 3.5 GB of RAM free), so it was read from the file, offline, never opened in Studio.

## How they were measured (read only)
`tools\dump_place.py` (the project's `build\tools\rbxl_parse.py`) reads a .rbxl into an .npz of every part;
`tools\analyse.py` / `widths.py` measure the colliders and draw the plans; `tools\compare.py` draws the scale picture.
Night City also: three edit-view stills (the edit camera was put back exactly) and one ray test.

## HIGHWAY (Shuto Expressway): numbers
- 280,625 instances; 257,934 collider wedges (`Hitbox_Folder`) + 2,607 picture meshes; StreamingEnabled false.
- **Extent 73,500 x 123,600 studs** (roads cover 70,900 x 109,900). Today's whole map is 13,450 x 4,500.
- **About 617,000 studs of road** (drivable area 44.4M studs2 / median width). Carriageway width: median 72,
  middle half 54 .. 92, widest ~145 (merges). Heights y -93 .. 247 (decks, dips, tunnels); grade median 2.8 %,
  p90 8 %, p99 11 %.
- **Shape (plan: `refs\highway_plan_24studs_px.png`):** two loops ~25,000 across, one in the north-east and one in
  the south-west, joined by TWO trunk highways ~55,000 and ~60,000 long that run apart and cross-link in the middle;
  a spiral interchange at the north loop; a few short links. Long sweeping bends, almost no straight grid anywhere.
  Three named parts: Mirai & Yokohane, Bayshore, C1 & Fukagawa.
- **Walls:** collider walls are barriers only: p50 5 studs tall, p90 13. No building has a body (1 of 8,431 scenery
  parts collides).
- What to take: the length between places, two routes between the same ends, loops at the ends, big-radius bends,
  rising and dipping decks. What not: its emptiness beside the road (nothing to drive on off the highway).

## NIGHT CITY: numbers
- 210,121 instances; 193,338 collider wedges (`Material.HITBOXES V2.obj`) + ~3,150 scenery parts (towers are
  `Underground 2.SpecialMesh1` parts with a SpecialMesh: a picture mesh on a small part), 4,079 PointLights, 1,147
  BillboardGuis; StreamingEnabled false; ground at y ~885.
- **Roads cover 9,500 x 5,800 studs; about 152,000 studs of road** (today's Halo City + its highways: 54,989).
  Road widths: two clear sizes, streets 50-70 and expressways 90-160 (median 96). Grade median 2.2 %, p90 10 %.
  Earlier measures (`..\city2\PLAN.md`): highways 80-112 wall to wall with medians, lamps every 56 both sides,
  tunnels 41-75 wide, decks 36-55 over what is below, streets ~366 apart.
- **Shape (plan: `refs\nightcity_plan_6studs_px.png`):** a ring expressway round the whole city (highest in the
  north-west), a street grid inside it bent to the shore (blocks ~350-400), one diagonal avenue across, a stacked
  multi-level interchange and shore expressway along the south, slip roads everywhere.
- **Look (stills `refs\nightcity_*.jpg`, brightened: the place's own lighting is near black):** dark towers
  packed close, lit window grids, white / cyan neon lines on edges and crowns, search lights, warm street lamps.
- **No tower is solid (ray test, 1,517 rays straight down over the core, x -2600..-400, z -1900..100):** 0 solid hits
  above street level, 509 on the ground, 1,008 on nothing. So a car flies through every tower: the user's point.

## Today's main place (from the records; to be measured again in step 2)
World x -2300 .. 11,150, z -1550 .. 2950 (WorldMin / WorldMax read 11-21). ~50,466 parts / 103,043 instances.
Halo City (internal City2) at (8900, 576) inside a 12,116-stud beltway; 174 buildings, all solid with ride walls.
Traffic cap 900 (832 used). Two heavy read calls to the main window failed with "Unknown error" on 11-21 while a
play test was running in it (light ones worked): measure when it is idle.

## GATE G1 (AI traffic on the planned network): PASSED, with a junction rule (2026-11-21, main window, edit mode, read only)
Tools: `tools\g1_network.py [full|south]` (the planned network as flat data from `plan_overview.py`, written to
`tools\g1_network.json`) and `tools\g1_traffic.lua` (the game's own ChaseConfig / RoadNetwork / Traffic loaded from
their Source with the planned block added after CITY2 END; nothing written to the place; progress `_G.MX_G1`;
options `maxCars`, `noTraffic`, `cut` / `cutEnd` = edges without traffic at a chain's start / end, `kindOf`, `base`).
- **Today (base):** 832 cars (696 express), 27 routes, 0 dropped, 1 short route with no car, 0.60 s of CPU: the same
  numbers as the 11-14 record, so the tool measures the real thing.
- **What fails:** a new highway joined to an old one WITH traffic to the junction. Stage 1 alone that way: 636 cars
  (one direction of the Coast highway and one of Halo's beltway lose their routes, 3 dropped; the new ring and bridges
  get none), 6 s of CPU (the planner retries). Cause, from the planner's own drop record: at a flat T between two
  highways the express band has to cross its own other direction ("turn ... blocked ... 3.4 s of 2.2"). The same with
  the bridges as 4-lane roads in the data (their cars stopping at the ring block its band).
- **What works = THE RULE: every trunk highway carries its own traffic, which stops one short edge (150 studs) before
  each end and turns round there; the ring expressways are closed loops; no traffic band ever meets another.** In the
  data: the trunk's first and last edge are their own chains with `traffic = false` (as the Bayline and the Midway are
  whole). Stage 1 that way: 1,424 cars (CRing 151 + 155, Coast Bridge 119, Halo Bridge 75; the old routes as today),
  0 dropped, 0.7 s.
- **The whole planned network that way (360,900 studs added: 189,600 highway, 171,300 street):** 69 routes, **0
  dropped, 0 forced turns, 1.5 s of CPU** (2.5x today's), **5,113 cars with no cap** (4,628 express: Northern
  Causeway 1,041, Bayshore West 469, Bayshore East 447, Eastway 360, Westway 233, North Spur 195, Coast Bridge 145,
  Halo Bridge 94; each ring ~310; the three cities' streets 347 on 31 routes).
- **So:** the planner copes. The number of cars is the open point: the planner fills every highway at the Coast
  highway's density, which gives 5,113. `MaxCars` cuts whatever is planned last, so it is the wrong tool: the long
  trunks need their own, thinner spacing (a per-road gap in `Shared/Traffic`, a small change to a core script: its own
  step, with the client's per-frame cost of a bigger plan measured first). Stage 1 needs none of that: about 1,424
  cars, cap 1,600.
- A generator bug found on the way (kept as an assert): a junction on a ring must lie on a straight side, 50+ clear of
  the rounded corners. The Coast Bridge now lands on the island ring's north side at (6500, 6400), not the west side.
- Seen in the numbers, not yet on screen: AI cars turning round on a bridge 150 studs before its end.

## STAGE 1 (SOUTH): design fixed, builders being written (2026-11-21)
- `STAGE1.md` = the design in numbers (what stands there today, the island, the ring, the grid, the two bridges and
  their profiles, the border, traffic, checks). Two things moved from the first overview after measuring the place:
  **the Coast Bridge leaves the Coast highway at its south-east corner, node C150 (3000, 2150), straight on where the
  highway bends north** (the whole south side from x -1,700 to 3,000 is beach, boardwalk, the Beachfront building and
  the harbour: nothing there is cut), and **the Halo Bridge leaves the beltway's south side at node C2BS_33
  (8900, 2050)**, mid-way between its two link mouths. Lengths: Coast Bridge 6,108, Halo Bridge 4,427.
- Gate G1 on exactly that network (the bridges' traffic stopping 450 / 150 and 150 / 150 studs short of their ends):
  **1,433 cars, 42 routes, 0 dropped, 0 forced turns, 0.8 s of CPU**; Ring 94, Coast 171 + 178, beltway 125 + 129 as
  today; the island's ring 151 + 155, Coast Bridge 114, Halo Bridge 89, its streets 97 on 12 routes. (With the turn
  point only 150 from C150 the Coast Bridge's route was dropped: it sat beside the old highway's bend.)
- Today's sea ends at z 3,580 (x -2,768 .. 4,096) and z 3,740 (to x 11,408); the bounds' south wall is at z 2,962.
- **Builders:** two Opus subagents at max effort, each from a written contract, writing files only (no Studio):
  `contracts\A_frame_roads.md` (common, layout, clear, terrain, roads, road data, border, checks) and
  `contracts\B_city_kit.md` (sidewalks, signals, buildings with the new night tower, the sample block, the solid
  check). Their reports: `reports\A.md`, `reports\B.md`. Every line is read by the planning session before it runs.
- Tick list for stage 1 (nothing ticked yet): RoadNetwork block + WorldBounds + Signals + sidewalk widths / district;
  ChaseConfig MaxCars 1,600; MapData + MinimapPOI district + MapRoadNames (+ MapOriginals); Map.Bounds / EdgeWall;
  WallFaces never-climb; terrain + sea; NightLight tags; breakables; ride walls (`80_ridewalls`); safe zones;
  TELEPORT TO ROAD; police routes + helicopter heights over the bridges and towers; free cam range; coins / money
  drops; pedestrians (PedConfig is another session's: agree first); quests for City C; the city's name.

## THE CITIES' NAMES (the user, 2026-11-21, picked from three suggestions each)
- The island city (City C, stage 1): **CORAL KEY**.
- The west city (City A): **NEON HARBOR**.
- The east city (City B): **SUMMIT CITY**.
These are the names on the world map and minimap (`MapData.districts`, `MinimapPOI` DISTRICTS, as HALO CITY is).
Internal names (folders, node ids, `district = "CityC"`, the builders) stay as they are, as "City2" did.

## FROM THE COORDINATOR SESSION (2026-11-21 ~09:50Z): the map UI changed; holds for this job's map-data builder
(Another session's text: facts to respect, checked against `src\` before the map-data step is written.)
- `UI/MinimapPOI` now has `MinimapPOI.Marks` (which kinds both maps mark: people, bank, garage, home on; course starts
  off; the user: "only mark important things like bank, interactive npcs, garage") and `MinimapPOI.PLACES` (Home,
  Garage, WalkInGarage, Bank with positions). `DISTRICTS` is names only. `UI/WorldMap` reads `PLACES`: a MinimapPOI
  without it stops the world map from opening.
- `ServerStorage.MT2Assets.MapOriginals.MinimapPOI` was updated to the new file minus its four mid-map rows.
- **For this job's map-data builder (not written yet):** start from the current `src\Client\UI\MinimapPOI.lua`, only
  INSERT rows into `DISTRICTS` (CORAL KEY etc.; the UPTOWN and STUNT PARK rows it anchors on are unchanged), never
  replace the file from stored text. A new city's bank or garage would go in `PLACES` with a `kind`; course starts
  stay unmarked (so the new cities' quest courses get no map marks).
- In the place since that morning: one more `Map.Roads.Uptown.UptownNorth.Sidewalk` (`SidewalkFill`, x 1167..1240,
  z -800..-786); pedestrian, police radio and Admin Abuse scripts changed (CLAUDE.md's top three PUBLISH STATE
  bullets). Traffic gate numbers above were taken before those pushes: run G1 again before the road data goes in.

## CITY KIT BUILDERS WRITTEN (subagent B, 2026-11-21) AND READ LINE BY LINE; NOT RUN YET
Files: `45_signals.lua`, `50_sidewalks.lua`, `55_buildings.lua`, `80_ridewalls.lua`, `92_solid_check.lua`; its report
`reports\B.md`. City 2's `45_signals`, `55_buildings`, `80_ridewalls` got options (originals in `pre\city2\`); each
diff read: with no option passed every statement is the old one (55's new mode "kit" returns its placing functions
and builds nothing; `tower` / `pack` return the model, which City 2's callers only test for truth).
- **The night tower as written:** one solid body (near-black glass, or dark concrete), a low solid roof box, thin
  light lines (four vertical edges, or a crown, or the two front corners), and per street face a window grid drawn in
  ONE SurfaceGui (up to 12 Frames, each cut into four floor ribbons by a UIGradient: the game has no window image,
  and nothing was uploaded). 5 .. 9 parts, 1 .. 3 SurfaceGuis. **Day / night:** the game's switch drives only parts and
  lights, so the lit grid sits behind a thin glass panel (NightLight) that is dark by day and unseen at night: one
  more part a lit face. (A two-line change in `DayNightController` could switch the gui itself and save those parts:
  not made; that file changed in another session today.)
- **Sidewalks:** 4 rectangles a block (no separate corner parts, nothing overlapping) + the grid's outside = 170
  parts. The grid has 10 x 4 = 40 blocks (my "about 66" in the contract was wrong: it counted the ring's whole box).
- **Lots:** 3-4 a street side, 1-2 an avenue side between the corner lots, the block's middle open; kinds by a seeded
  Random per block (55 % night, 25 % pack, 20 % kit towers), heights 60 .. 420 rising toward the island's middle line
  and the boulevards; the budget (6,500 parts / 150 lights within 1,024, roads counted 1,300 / 110) is planned before
  anything is built and swaps a block's heaviest pack building for a night tower where it breaks.
- **Read, to be proven by running:** the gradient's hard edges (keypoints 0.001 apart, at most 18 of the 20 allowed),
  the panel hiding the grid by day from 0.3 in front of it, `kit.free` against the new layout's `W.sdf` / `W.roadGap`,
  pack models of 26-29 parts existing in `ServerStorage.MapProps.Buildings.Pack`, the sample block's indexes
  (avenues 4-5, streets 2-3, 1-based: x 7,278 .. 7,764, z 7,185 .. 7,650).
- **Rule from now on:** run THIS folder's `80_ridewalls.lua` on the main place, never City 2's alone (it would take
  the RideWall tag off the new buildings); `build\map\finish.lua` re-run would drop the window panels' tags.

## FRAME BUILDERS WRITTEN (subagent A), READ LINE BY LINE, DRY RUNS PASS IN THE MAIN PLACE (2026-11-21; nothing applied yet)
Files: `common.lua`, `layout.lua`, `10_clear.lua`, `20_terrain.lua`, `40_roads.lua`, `60_world.lua`, `70_border.lua`,
`90_check.lua`; report `reports\A.md`. City 2's `common`, `40_roads`, `60_world`, `20_terrain`, `90_check` got options
(originals in `pre\city2\`); each diff read: with none set, City 2's own run is unchanged.
- **My contract was wrong in one place and I changed the agent's files for it (`tools\fix_fork.py`; the agent's
  versions: `pre\agent\`):** it had the Coast Bridge's deck start where it clears the Coast highway's deck (223 out),
  which leaves a hole in the road between the two decks. **THE COAST FORK now:** the bridge's deck begins AT node C150,
  66 wide (the Coast's own width), 0.05 under the Coast's deck (as the Bayline leaves at CO_HS), straight on where the
  highway bends north, widening to 96 between 250 and 400 studs out; the bend's outer barrier is opened from C150 to
  where it crosses the bridge's own left barrier (210 studs out); from there the bridge's left barrier begins. The
  first piece of each bridge (the 450 / 150 studs without traffic) is a ground-level deck (terrain capped under it, no
  piers, lamps beside it); each climb starts no later than that piece's end.
- **Found by the dry runs (`tools\fix_dry1.py`):** the Coast's barrier pieces are 4.1 .. 4.3 tall (the filter wanted
  4.2 exactly and missed two of the four in the fork); the Coast's own lamp at (3005, 2112), behind its inner barrier,
  stays (a lamp goes only if it would stand on the deck); today's sea west of x 4,000 ends at z 3,600, not 3,580
  (slab 1 starts there: 0 tiles should now read as holding terrain).
- **Dry numbers:** 74 chains, 72,121 studs (ring 14,957; Coast Bridge 450 + 5,457 + 150; Halo Bridge 150 + 4,128 +
  150; streets and links 46,680), 228 new nodes, 19 junctions with lights; terrain 2,319 tiles (1,464 sea, 855
  shaped); to move out of the bridges' beds: 6 pines, 4 Coast barrier pieces (1 copy laid), 2 beltway barrier pieces
  (2 copies laid); 7 old south bound pieces; the border 20 runs, 31,657 studs.
- **Order agreed for the real run (under the lock):** clear -> terrain (20 tiles timed first: gate G2) -> roads ->
  road data + traffic cap (then `90_check` traffic: if any old route changed, "net-undo") -> scripts read back to
  `src\`, pack, Studio = disk -> border -> signals -> sidewalks -> the SAMPLE block -> ride walls -> checks.
  From the moment the bridges' mouths and the border are open the main place holds an unfinished region: the user is
  told not to publish until stage 1 is done (closing it again = `10_clear` "undo" + `70_border` "undo").

## STAGE 1's FRAME IS IN THE MAIN PLACE (2026-11-21 10:25-10:33Z, under the lock; the record: CLAUDE.md's top PUBLISH STATE bullet)
Applied in this order: `10_clear` -> `20_terrain` -> `40_roads` -> `60_world` net + traffic (scripts read back to
`src\`, packed, Studio = disk 284 / 284) -> `70_border` -> `45_signals` -> `50_sidewalks` -> `55_buildings` sample ->
`80_ridewalls`. Numbers and checks are in that bullet. Extra to it:
- **Gate G2 (terrain): passed.** 2,319 tiles (855 shaped) written in under 24 s in the background; the whole planned
  world (about 5,100 shaped + 11,500 sea tiles) is minutes, not hours.
- The road layer's lamp culling took out one of this plan's own lamps (489 of 490 left); the old roads' lamp counts
  are unchanged (Coast 81, City2 536).
- **The sample (gate G4), first look by me in the edit view:** the night towers' windows came out as full-width
  stripes (tall towers got one Frame a floor row); fixed with dark uprights over them (up to 14 plain Frames a face),
  rebuilt, ride walls measured again. The Pack has 12 designs of 11 .. 44 parts (the contract's 26 .. 29 let two in):
  all 12 are used now. Plan for the whole city: 403 lots, at most 4,261 parts and 110 lights within 1,024 of a block.
- **Pedestrians: the island's streets carry no `sidewalk` width in the road data** (`layout.lua` `PEDS = false`):
  `Shared/Peds` spreads the 90 people of `PedConfig.Count` evenly over every sidewalk, so Downtown and Uptown would
  have lost most of theirs the moment the block went in (it was in for about four minutes, unpublished). Open with the
  session that owns PedConfig: a count per district, or more people.
- Stills: `stills\stage1_coast_fork.jpg`, `stage1_sample_block.jpg`, `stage1_halo_bridge_from_island.jpg`.
- **Do not publish the main place as it stands** (the bridges are open, the island has roads and one block).

## THE USER ON THE HIGHWAYS (2026-11-21, while the frame was going in)
**"can you make highways more complex like the highway map -> you dont even have it open either"**
- True on both counts: the first highways were lines with two bends, drawn from a top-down plot of that map's file.
  The map is open now: Studio window "Shuto Expressway.rbxl" (`instance:991-pkh` on 11-21; opened by me from
  `D:\[Roblox Dev\Maps\Car city\`, look only, camera put back, not saved; it takes 1.4 GB: the PC had 1.4 GB free
  after it opened).
- What it shows and the redesign proposed: `HIGHWAYS.md` (S-bends everywhere, stacked and split decks, spiral and
  fork interchanges, the highway raised through the cities, a cable-stayed landmark bridge). Tool:
  `tools\highway_features.py` (stacked places, close-up plans `refs\highway_place_*.png`); stills
  `refs\highway_*.jpg`.
- Waiting for the user's yes on `HIGHWAYS.md`; then stage 1's two bridges and the ring are rebuilt from a new layout.

## THE USER ON THE HIGHWAY PROPOSAL (2026-11-21; typed into the futuristic-cars session by mistake, forwarded word for word)
**"need more highway merging , doesnt have to be off the ground like that though it should be more realistic in a
city since the game isnt just a highway our game is the entire map"**
- Not an answer to "rebuild as HIGHWAYS.md describes?" (it came through another session): a direction on the design.
- My reading, put to the user in this session before anything is built: MORE MERGING = exits and merge lanes where
  roads meet highways and where highways meet each other; NOT everything raised (the proposal's raised rings, spiral
  ramps and upper decks, as in the Highway map's stills, are "off the ground like that"); the highways should sit in
  the cities the way a real city's do, because the game is the whole map, not a highway.
- **The game already has this, switched off:** `RoadNetwork.SlipRoads` (exit + merge lanes where a road meets a
  highway, and a two-lane highway-to-highway merge "the Coast meeting the Ring"), laid by `build\map\sliproads.lua`,
  driven by AI traffic along exactly those curves. Built on 2026-10-27 at nine junctions of the old Ring and switched
  off the same day (user then: "okay some change of plans, no middle section, revert to prior map, new npcs is
  fine"): `RoadNetwork.SlipRoads = {}`, the built list kept as `SLIP_ROADS_BUILT`. It was never tried on a network as
  big as the new one: a gate before use.

## THE USER'S ANSWERS ON THE HIGHWAYS, AND THE EXITS / MERGE LANES BUILT (2026-11-21 10:40-10:46Z, under the lock)
The whole record is `HIGHWAYS.md` (their words in order, what is built, numbers, limits). In short: ground-level
merges, every boulevard + every 2nd street, new roads only, "just lane merging onto highways and exits like actual
highways". The game's own slip roads (`RoadNetwork.SlipRoads` + `build\map\sliproads.lua`, off since 10-27) switched
on for 19 new junction sides only; the island's ring went from 6 flat joins to 16 exit / merge pairs.
- **Gate G5 (slip roads + the planner): passed** after one fix: with west / east joins on streets 1 and 5 the ring's
  nodes fell inside its rounded corners and both of its routes were dropped (the G1 lesson again; `layout.lua` now
  asserts a junction lies on a straight side). Bridges merging INTO the ring with traffic still fail (dropped): their
  traffic keeps turning round short of the ends.
- `tools\fix_merges.py` = the edit (layout 16 links + `W.Slips` + `W.CityC.links`; `50_sidewalks` breaks the outer
  sidewalk at every link; `60_world` modes "slip" / "slip-undo"); files before it: `pre\before_merges\`.
- **Studio = disk for RoadNetwork and ChaseConfig. `verify_all` after: 280 of 284 same; the 4 that differ
  (Shared.DriverPose, Visuals, VisualsV2 and one more) are another session's disk edits waiting for a push, not this
  job's.**
- The Highway map's Studio window ("Shuto Expressway.rbxl") is still open, untouched since its four stills.

## THE MAPS (2026-11-21): the user, through the coordinator session: "adjust map in top right so it adjust for new map"
- The coordinator's reading (its text, not the user's): the HUD minimap and the world map should draw what is built
  (land and sea, roads, footprints, the name CORAL KEY, bounds that hold it), now, and again as each stage lands;
  numbers wanted back: tile counts, frames built, the zoom at which the whole world fits, before and after.
- Today both maps already draw the new ROADS (they read RoadNetwork, which has the MX block), but `UI/MapData`'s
  bounds end at x 11,150 / z 2,950, so the island lies off the canvas: no sea, no land, no name there.
- Facts read from the code: `MapLayers` puts every item in a 768-stud tile by its centre (a tile's box grows with its
  items); the minimap's canvas is the whole world at (window half / 380 or 460 studs) px per stud; the world map's
  lowest zoom is computed from the bounds (`kMin` = the whole world in the window x 0.92), its highest `max(kMin * 6,
  0.85)`.
- Being written by a subagent from `contracts\C_map_data.md`: `75_map.lua` (marked insertions into MapData,
  MinimapPOI DISTRICTS, MapRoadNames NAMES, and the stored originals in `ServerStorage.MT2Assets.MapOriginals`),
  `94_map_check.lua` (the numbers, before and after). No new badge or marker (the user's rule of today).

## THREE MORE NOTES FROM THE USER (2026-11-21, typed to the coordinator session, forwarded word for word)
1. **"expand map in all directions now also the . for the highhways dont add a breakdown lane"**
   - Plain: no breakdown lane (hard shoulder) on highways. FACT: mine have one. The ring road and both bridges are 96
     wall to wall = the 66 of six lanes + a 15-stud paved shoulder each side (the look of Halo City's beltway, which I
     took as "the game's highway"; the old Ring and Coast highways are 66 with none). To take out: deck 96 -> 66,
     barriers 15 further in, the exit / merge lanes laid again; the road data does not change (it already says 66,
     six lanes), so traffic does not change. Halo City's beltway, the Midway and the Bayline's east part (11-14) have
     the same shoulders: asked whether those go too.
   - "expand map in all directions now": the coordinator reads it as the world growing north, east, south and west now,
     not the south first. "also the ." breaks off: asked what was meant.
2. **"the new city isnt bad but its way too simple and i dont like the buildings used they dont look detailed
   enough"** (their look at the island: the frame and the one sample block).
3. **"there also needs to have more things to do like quests., parkour for car, etc"**
The coordinator's advice with them (its text, not the user's): look at what "detailed" should be beside Night City's
street views and the game's best buildings, build three or four sample buildings in clearly more detail and let the
user pick the level with part counts; put a short plan for a richer city (street variety, districts, landmarks,
things to do: quests with new people, car parkour over the solid towers, proven hop by hop) and for the directions
to them and get a go before the expensive part; say what happens to what stands.

## THE USER'S ANSWERS ON THE SECOND PLAN (2026-11-21; `PLAN2.md`)
- "expand map in all directions now": **"Frame everywhere now"** (land, sea, highways with merge lanes, ring roads,
  street layouts and the border for west, east and north now; buildings and things to do after the building style is
  picked). The cut-off "also the .": **"The minimap too"**.
- Shoulders: **"Halo's highways too"** (the beltway, the Midway and the Bayline's wide part are narrowed to 66 as well
  as my ring road and bridges).
- Buildings: **"use ones i have , im looking in toolbox now but if you can make more like the ones i provided that
  would be great -> and in different styles based on the city. that means adjusting the futuristic city too the
  buildings dont look as good as initial city in spawn"**.
- Layout: **districts with their own look, street variety, landmarks** (not "hills and levels").
- Things to do: all four ticked (quests with new people, car parkour, a stunt park or bowl, a landmark climb with a
  reward), with: **"be careful with stunt park and landmark to climb. I mean like make a snowy city that is snowing,
  and another one with futuristic buildings . we have this city already but its poorly made the futuristic buildings
  dont look futuristic, add cool more things like sports stadiums, ramps , jumps , different style of buildings,
  maybe houses and streets with houses, so varying rural/suburban cities, etc a beach city, almost like miami, vs new
  york, vs las vegas"**.
- The mapping of themes to cities (PLAN2's table): **"Yes, that mapping"**: Coral Key = Miami beach city, Neon Harbor
  = New York, a new strip city in the mainland's north = Las Vegas, named by them **JACKPOT CITY**, Summit City = the
  snowy city where it snows, Halo City = futuristic with every building redone, 2-3 towns of houses by the highways.
- Detail level and its cost (about 54,000 parts -> roughly 170,000 .. 190,000): **"Yes, Downtown's level"**.
- "The ones I have / provided" (my reading, from the place): `ServerStorage.MapProps.Buildings.Prefab` (the Downtown
  kit towers A, B, E, G, H, I, K, M: 108 .. 456 parts each; Downtown has 46 of them) and `.Pack` (12 designs, 11 .. 44
  parts), plus what they bring from the Toolbox.

## SHOULDERS OUT: prepared, not built yet (2026-11-21)
- City 2's layout is edited on disk (`tools\fix_shoulders_city2.py`; before: `pre\city2_shoulders\`): the Bayline's
  wide part, the Midway and the beltway 96 -> 66; the roads that met their deck edge at 48 (Midway's end, AeroWest /
  AeroEast, Link1 / 2 / 4 / 5, the Summit Road's start) meet it at 33; the beltway's two outer openings for the Midway
  52 -> 37. NOT yet run in the place.
- To do with it, in ONE lock session, in this order (the slip roads and the bed-clearing hold pieces of the beltway's
  barrier, which a rebuild of the beltway would double): `build\map\sliproads.lua` with `_G.SlipRevertOnly = true` ->
  `10_clear` "undo" -> City 2's `40_roads` for Bayline, Midway, BeltN, BeltS, AeroWest, AeroEast, Link1, 2, 4, 5,
  SummitRoad (`_G.C2_PORT_MAIN = true`) -> the two "Apron" parts of the charge plaza and the balloon field stretched 15
  toward the road in place (their builder hard-codes the old edge; the places are not rebuilt: hand edits there stay)
  -> this folder's layout at 66 (ring and bridges; the ring gets its flat mouths back, half the meeting road + 10: the
  slip builder's nose fills exactly that gap; today its noses stand 15 inside the ring's own barrier) -> `40_roads` ->
  `10_clear` (the Coast fork only: a bridge that meets a highway by slip lanes opens no barrier) -> `60_world` net +
  slip -> the slip builder -> signals, sidewalks -> checks, traffic, Studio = disk.
- Waiting for the map builder's subagent first: it may still be editing `layout.lua`.

## GROUND BOOSTS (the user, 2026-11-21, to the coordinator session, word for word): "boosts are also good the ground boosts"
- The game HAS them: the race's boost pad (`Shared/Race/TrackKit/Pieces` `boost`: a dark plate tagged RaceBoost with
  three cyan chevrons, 7 parts, nothing solid, no shadow), pushed by `Controllers/RaceFeatureController` on the local
  player's own car, racer or not (+60 studs/s over 0.5 s, never past TopSpeed x 1.85: `FeatureConfig.Boost`). Used
  outside races at the foot of the map's six loops (`Map.LoopBoosts`, `build\map\loopboosts.lua`, 2026-11-07).
- So the new land reuses that pad and that push as they are (no new system). Where: on the highways' long runs and
  before the big jumps of the car parkour lines, placed in each region's plan for the user's yes, not scattered.
  (Added to `PLAN2.md` under "Things to do".)

## NOT 1:1 (the user, 2026-11-21, to the coordinator session, word for word, after the ground-boosts line)
**"try not to do things 1:1 of whatalready exsists, take the premise, and do it unique in a similar style but not 1:1
the same"**
- This corrects what I wrote just above (reusing the race's boost pad and its push "as they are") and the plan's
  "quests ... as Halo City's were added".
- The coordinator's reading, which I take as mine too: SAME SYSTEMS, NEW CONTENT. The engines stay (the quest system
  and its data shape, how a pad pushes the car, the reveal, the reach checks, the config tables: no forked code just to
  be different); what the player meets is new and in the game's style: a ground boost with its own look and its own
  twist, quests whose ideas are not the old ones renamed, parkour lines that use what only that city has, buildings
  that are their own designs in the style of the user's, not the old ones re-stamped.
- For every new thing the plan says in a line what it shares with the nearest existing thing and what is different.
  Where something is best left identical (safety, fairness), it says so and the user decides.
- It fits what they said of the buildings: "make more like the ones i provided ... in different styles based on the
  city".

## TUNNELS (the user, 2026-11-21, to the coordinator session, word for word): "for thwee map add tunnels too maybe more undferground"
- Plain: the new map gets tunnels. "maybe more underground" is an idea to be offered with a size, not an order
  (the coordinator's reading, and mine).
- What exists: the Coast tunnel (old map) and Halo City's Summit Tunnel (a turned copy of it, `city2\30_tunnel.lua`,
  738 parts). By today's not-1:1 rule a new tunnel takes the premise and is its own design.
- What an underground road touches, each to be checked by code before it is called done (the coordinator's list,
  agreed): how the maps draw a road under ground or under another road (a flyover layer exists, an under layer may
  not); FLY and the fall / put-back floors (a car underground is not "fallen"; the free cam's floor at y -20;
  FallenPartsDestroyHeight); police and traffic routes and the cops' teleports (into the tunnel, not onto the surface
  over it); the police helicopter (a player in a long tunnel is unseen: say what it does); no pedestrians underground;
  streaming (the tube's parts in before the car); lights tuned against the night exposure, no small shadows; ride
  walls on tunnel walls and roof (a feature or a trap: decide and test); the third-person camera in a tube (the game
  never steers the camera: the tube has to be roomy).
- Put to the user as options with a size before the frames are designed (the frames need to know where they go).
- **The user's pick (asked in this session): all three.** "Highway tunnels through hills" (four: the two rock islands
  on the Northern Causeway, the snowy ridge at Summit City, the hills on the way to Jackpot City; about 250 parts each),
  "One tunnel under the sea" (my pick put to them: Bayshore East, Coral Key -> Summit City, diving under the water for
  about 3,000 studs; about 600 parts), "An underground level under one city" (under Neon Harbor's core: lower streets
  and underpasses with ramps down; about 1,500 parts; the maps, police and the helicopter need work for roads under
  roads: its own stage, after the frames).

## ROBBERIES, A PARACHUTE, A CITY IN THE SKY (the user, 2026-11-21, to the coordinator session, word for word)
**"add several stores/banks that players can rob, which they have to perform parkour to steal whatever item, and then
run a way for x amount of time, for one of the cities, add a place where you can buy a parachute, and then using that
parachute have a mission where the player can fly into the sky starting from a really high altitude, and sky dive
from their car, so that means lets have one of the cities in the sky or part of the city in the sky"**
- **A. Robberies:** several stores and banks; each: get in, parkour to an item, take it, get away and last a set time.
  The engine exists as ONE hard-coded bank in Downtown (`Shared/BankHeist`, `Services/BankHeistService`,
  `Controllers/BankHeistController`, the giverless chase quest `bankjob`, `MissionService.startDirect`); the
  garage-bank session is changing those files now: NOT mine to edit. Wanted from it (through the coordinator): the
  engine made data-driven (a table of places: kind, where, its course, its item, getaway length and police, pay,
  cooldown), the Downtown bank as its first row. Each new place its own idea (not five laser halls), per the not-1:1
  rule. "x amount of time" is open again: asked.
- **B. Parachute + skydive + sky city:** a shop that sells a parachute; a mission that starts very high and has the
  player skydive "from their car"; so a city or a district in the sky. New movement code either way (free fall,
  steering, opening, landing), beside FLY and the air quests' fall-and-put-back, with the camera never steered.
  Asked: whether the player leaves the car or the car dives, and which city gets the sky part.
- The coordinator also says a separate session is adding a train on the existing rail line: tell it if the new land
  carries rail (it does not, so far).
- **The user's answers (asked in this session, 2026-11-21):**
  - Skydive: **"Jump out, fall on foot"** (drive off the sky city's edge, bail out in the air, free-fall as the
    character, steer through rings, open the parachute, land on a target; the car waits where you land).
  - The sky part: **"Its own floating city"** (a small city in the sky over the sea, reached by a long climbing road
    from the mainland; the parachute is sold there).
  - Robbery numbers, typed: **"lets do 2 min for stores, every 10 min for 5k, and 10min for banks for 25k every
    30mins"** = stores: 2:00 on the run, $5,000, once per 10 minutes; banks: 10:00 on the run, $25,000, once per 30
    minutes.
  - Places, typed: **"make it vary per city so 1 bank, and 1-3 stores per city"**.
- **Open, not asked yet:** whether Downtown's own bank (today 2:00, $5,000, 15 minutes: the user's "5k every 15 min"
  of 11-20) moves to the new bank numbers: it is the garage-bank session's; to be put to the user by whoever changes
  it. **To be modelled before any robbery is built (the rule "progression models must be adversarial"):** a player
  looping every bank and store of four cities against the chase pay and the cash multipliers (a 2x pass with the
  30-minute boost is x4): $25,000 a bank is five times the Downtown job.

## FROM THE COORDINATOR (2026-11-21 ~11:40Z): story quests pay triple (another session's push; facts for this job's numbers)
- The user: "make story quests give triple the amount of money". `Shared/Missions/Config`: the 25 quests with a giver
  pay $1,800 .. $9,000 on a first clear (GETAWAY $15,000), $140,700 in all (was $46,900); a repeat is still 25 % once
  per 10 minutes. THE BANK JOB ($5,000 / 15 min) and the QUESTS panel's tasks were not changed.
- **For this job:** price the new cities' quests on that scale (a typical story quest $4,500 .. $7,500); the robbery
  model compares a store ($5,000 a clear, full pay on every repeat) with a quest (a quarter on repeat).
- **NEVER re-run `..\city2\65_quests.lua` or `66_codequests.lua`** (they hold Halo City's eight quests at the OLD
  pay); any quest builder of this job starts from the current `src\Shared\Missions\Config.lua`.

## THE MAPS REACH THE SOUTH (2026-11-21, under the lock; `75_map.lua` by a subagent from `contracts\C_map_data.md`, read line by line; its report `reports\C.md`)
- **Written (Studio = disk for the three; before: `backups\2026-11-21-map-expansion-stage1\pre_map\`, as written:
  `stage_map\`):** `UI/MapData` (bounds x -2300 .. 15412, z -1550 .. 10712; between `--[[MXB]]` .. `--[[MXE]]`: water
  +143 rects = the south sea in 96-deep bands round the island + a ring along its shore, sand +47 = the beach,
  urban +1 = the city's paving, buildings +10 = the sample block's footprints, `CoralKey = {8250, 7650}`),
  `UI/MinimapPOI` (one row in DISTRICTS: CORAL KEY, after HALO CITY's; Marks and PLACES untouched),
  `UI/MapRoadNames` (one row in NAMES: Coast Bridge x3 chains, Halo Bridge x3, CRing = "Coral Loop": my name, told
  the user). The same three changes in `ServerStorage.MT2Assets.MapOriginals` (so `mt2\mapdata.lua` keeps them).
  No badge, icon or marker added. Undo: `75_map.lua` "undo".
- **Numbers, before -> after (`94_map_check.lua`: the place's own map modules on fakes, edit mode):**
  - whole map: tiles holding items 132 -> 176; frames built with every tile shown 2,486 -> 2,687 (0.039 -> 0.042 s);
  - minimap, PC 1920 x 1080 HUD: canvas 3,948 x 1,322 px -> 5,198 x 3,598 px (0.2935 px a stud, unchanged); tiles
    shown / frames built at Downtown 13 / 527 -> 14 / 528, at Halo City 11 / 508 -> 12 / 509, at Coral Key's middle
    14 / 126 -> 20 / 146;
  - minimap, phone 852 x 393 HUD: canvas 2,069 x 692 -> 2,724 x 1,885 px; Downtown 11 / 441 -> 12 / 442, Halo City
    11 / 508 -> 12 / 509, Coral Key 6 / 62 -> 12 / 82;
  - world map: the whole world fits at zoom 0.0880 -> 0.0468 on a PC (kMin 0.0810 -> 0.0431) and 0.0610 -> 0.0274 on
    the phone (kMin 0.0562 -> 0.0252); at that zoom a highway's fill draws 5.4 -> 2.9 px (PC 1080), 3.8 -> 2.0 px
    (1366 x 768), 2.5 -> 1.1 px (phone); a 36 street 1.4 -> 0.6 px on the phone; kMax 0.85 and the opening view (2,200
    studs across) unchanged; pans to every corner;
  - the island's middle and both bridges' far ends: off the canvas -> on it; CORAL KEY's anchor inside the bounds and
    on land; the seven chains' names resolve.
- **Known / to do as the world grows:** the corner of the new bounds east of x 11,150 and north of z 2,950 draws as
  land (it is behind the east wall: nothing there yet); **at the full 60,000 x 24,000 the whole-world zoom on a phone
  falls to about 0.013, where a highway would draw about 0.5 px: the road layer needs a least drawn width in px
  before the frames of the other regions go on the map**; the builder is run again after each stage (it replaces its
  own blocks) and when Coral Key's buildings are built.
- **Not seen by anyone:** either map on screen with the new land (the check builds them on fakes); a canvas 5,198 px
  wide on a real device.
- `verify_all` after: this job's scripts same; 2 differ (Shared.BankHeist, Controllers.BankHeistController) and 4 on
  disk are not in Studio: other sessions' pending pushes.

## NO BREAKDOWN LANES: DONE IN THE MAIN PLACE (2026-11-21 11:48-11:51Z, under the lock)
The user: "for the highhways dont add a breakdown lane"; asked about Halo City's: "Halo's highways too".
- **Every highway of this job and of City 2 is 66 wide now (six lanes, the barrier at their edge), as the old Ring and
  Coast are.** Was 96 (a 15-stud paved shoulder each side).
- **City 2** (`..\city2\layout.lua` edited by `tools\fix_shoulders_city2.py`; before: `pre\city2_shoulders\`; its
  own `40_roads.lua` run chain by chain in the main place with `_G.C2_PORT_MAIN = true`): Bayline (its part east of
  the tunnel; 189 -> 165 parts), Midway, BeltN, BeltS re-laid at 66; AeroWest, AeroEast, Link1 / 2 / 4 / 5 and the
  Summit Road re-laid to meet the narrower decks (their ends 48 -> 33 from the highway's line); the beltway's two
  openings for the Midway 52 -> 37. `Map.Roads.City2` 4,067 -> 4,076 parts, 536 -> 538 lights. **The charge plaza's
  and the balloon field's "Apron" parts were stretched 15 toward the road in place (attribute MXApron = 15; the places
  themselves were NOT rebuilt, so hand edits there stand); their builder `..\city2\50_sides.lua` still hard-codes the
  old edge (46 from the axis): fix it there before it is ever run again.**
- **This job** (`tools\fix_shoulders.py`; before: `pre\before_shoulders\`): `layout.lua` `RING_W = 66`; the ring has a
  flat opening at each junction again (half the meeting road + 10), which the slip-road builder's nose barrier fills
  exactly (at 96 its noses stood 15 inside the ring's own barrier); the Coast fork is one width now. Order run:
  slip roads reverted (44 pieces back) -> `10_clear` "undo" -> City 2's chains -> the aprons -> `40_roads` ->
  `10_clear` "apply" (5 pines, 6 barrier pieces, 3 copies; the beltway's opening for the Halo Bridge is 43 each side
  now, was 52) -> `60_world` "net" + "slip" -> `build\map\sliproads.lua` (385 lane pieces, 44 barrier pieces trimmed,
  19 noses, 1,033 strokes; **one beltway lamp, `Roads.City2.BeltS.HighwayLamp` at (8989, 2087), stood in the Halo
  Bridge's merge lane and is in `ServerStorage.TrafficOverhaul2026_10_27_Removed`**).
- **The road data moved a little:** the Coast Bridge's nodes MXCB_02 .. shifted (its level start is shorter now);
  RoadNetwork read back to `src\`, packed. Road rows, lanes and widths in the data are as before (it always said 66),
  so traffic is as before.
- **Checked by code:** road 21,561 samples, 0 off level; the 38 "car boxes blocked" are the 19 noses at the closed
  mouths (each sampled twice: every one is `SlipRoads.SlipNose`, by design); 79 chain ends reached; border closed;
  Traffic.build 1,469 cars, 47 routes, 0 dropped, 0 forced, the old routes unchanged. Workspace 54,462 parts,
  117,637 instances.
- **NOT done, because a play test started in the main window while this ran (the user's; nothing heavy is run while
  it does):** `verify_all` (RoadNetwork and ChaseConfig were compared by hand: = disk); City 2's own `90_check` on
  its re-laid chains; **the breakables pass (`build\map\breakables.lua`): the lamps of the re-laid City 2 highways
  and all of this job's lamps are not breakable units until it runs**; stills of the narrowed roads. Not seen or
  driven by anyone.
- Undo: the Studio waypoints of 11:48-11:51Z; or `pre\city2_shoulders\layout.lua` back + City 2's `40_roads` for the
  same chains, the aprons' size back by their attribute, `pre\before_shoulders\layout.lua` back + this job's roads.

## AFTER THE SHOULDERS: the passes that had waited, and a scar fixed (2026-11-21 ~12:05-12:12Z, under the lock)
- `build\map\breakables.lua` run: Breakable tags 4,931 -> 5,594; 4,996 units (Lamp 1,549, Tree 3,285 ...). The new
  and re-laid lamps break now.
- `verify_all`: 285 of 288 same; the 3 that differ (Shared.DriverPose, Controllers.CameraController,
  DriverPoseController) are the first-person-arms session's pending work. RideWall tags 408.
- City 2's `90_check` "road" on its re-laid chains: 58 chains, 15,843 samples, 0 off level, 0 car boxes blocked.
- **A scar the narrowing left, seen in a still (`stills\halo_bridge_start_before_grass_fix.jpg`): bare brown strips
  15 wide beside every narrowed highway** (the ground under the old 96-wide decks had been stripped to bare Ground,
  1.2 lower). Fixed: (1) old land: grass filled back along both sides of the Midway, the beltway, the Bayline east
  of its tunnel and the two bridges' first pieces (452 strips, 34 .. 50 off each line, top at the ground), then the
  terrain capped again under every level deck of `Roads.City2`, `Bayline`, `MXSouth`, `SlipRoads` and under the
  charge plaza / balloon field; (2) the island: `20_terrain` "undo" + "apply" (its ground is written from the layout,
  now 66 wide). Road check after: 0 off level; the 38 blocked are the 19 noses. Still after:
  `stills\stage1_junction_66_wide.jpg`. **Not looked at: the Midway through its hill cuttings and the beltway's
  far sides (the grass strips follow the road's own height there: the user's eyes, or stills, next session).**
- `..\city2\50_sides.lua`: the two aprons' hard-coded edge 46 -> 31 (disk only; the place's aprons were stretched in
  place earlier).
- HANDOVER.md "NEXT" step 1 is done; step 2 (the other regions' frames) is next.

## SECOND SESSION (2026-11-21 from ~12:08Z; started from HANDOVER.md): the user's two notes, and the THIRD LAYOUT
**The user, word for word, while the session was reading in:**
1. **"also if you make a neighborhood make it so you can crash into fences , etc and other items whatever you use in
   the cities"**
   - Plain: in a neighbourhood (the towns of houses) fences can be crashed into, and so can the other items used in
     the cities. In the game's terms: every fence, mailbox, bin, bench, sign, lamp, hydrant and the like that this job
     lays is a BREAKABLE unit (`build\map\breakables.lua`'s pass after each stage; a new prop kind gets its row
     there), never a solid block that stops the car dead. Buildings stay solid (the standing rule).
   - To check when the first town is designed: which kinds the breakables pass knows today (Lamp, Tree ... were
     counted in the last run: 4,996 units) and what a fence needs (a run of panels, each its own unit).
2. **"put downtown dead center, and halo more top right in that gap"** (said right after the first overview,
   `plan_overview_small.png`, was shown again in the transcript: in that picture the world's centre is Halo City and
   Downtown sits left of it; the empty part of the grown mainland is up and to the right of where Halo stands).
   - My reading, drawn for their yes before anything is built: (a) the WORLD BOX is centred on Downtown: x -30,000 ..
     30,000, z -12,000 .. 12,000 (was x -22,000 .. 38,000, z -13,000 .. 11,000); the west and east cities sit the
     same distance out (23,500); (b) HALO CITY IS MOVED, as built, up and to the right onto the grown mainland.
   - What (b) costs (told the user): it is a built city. One rigid shift of everything inside its beltway (roads,
     buildings, landmarks, balloons, signals, the road data's CITY2 nodes there, the eight quests' places east of the
     Midway, the ferry's two ends, the map data), its terraced hill written again at the new place by City 2's own
     terrain builder, the old ground reshaped, the highway to it re-laid. Halo City is not published.

**THE THIRD LAYOUT (`tools\frame_overview.py` holds every coordinate and prints the sizes; picture
`frame_overview.png` / `_small.png`). APPROVED by the user 2026-11-21 ~12:18Z, asked with the picture in front of
them: build the frames from it? "Yes, build this" (Halo City where the picture shows it; offered and not taken: twice
as far out, half as far); Coral Key: "Leave it" (stays south-east of Downtown as built; offered and not taken: laid
again due south). Nothing of it built yet.**
- World 60,000 x 24,000, centre (0, 0); Downtown's map anchor is (-160, -235), the Ring's middle (150, -50).
- **Halo City:** shift (+2,048, -4,608) (whole terrain tiles): centre (8900, 576) -> (10,948, -4,032); beltway box
  x 8,998 .. 12,898, z -5,658 .. -2,558; 11,700 straight from Downtown. Its old ground (x 6,950 .. 10,850,
  z -1,050 .. 2,050) becomes rolling mainland with the east town on it.
- **Highways (new, 151,000 studs; with the two built bridges 163,000, of it 97,000 sea bridge):** Westway 19,500
  (Coast highway (-2000, 612) -> the west town -> sea -> Neon Harbor's east side); Eastway 14,600 (from the Midway's
  end (6950, 576) along Halo's old main line -> sea -> Summit City's west side; the Bayline and the Midway stay and
  are its start); Halo Spur 3,100 (Eastway -> the beltway's south side, at the opening made for the Halo Bridge);
  North Spur 8,500 (Ring north -> hills + tunnel -> past Jackpot City's west side -> the north cape); Mesa Road
  7,700 (Jackpot City's east side -> Halo's west junction: my name); Northern Causeway 52,100 (Neon Harbor ->
  rock island + tunnel -> the mainland's north cape, where the North Spur meets it on land -> rock island + tunnel ->
  Summit City); Bayshore West 30,400; Bayshore East 15,300 (3,000 of it under the sea); the Halo Bridge grows 1,500
  north from (8900, 2050) to the Eastway.
- **Cities:** NEON HARBOR ring box x -25,700 .. -21,300, z -3,600 .. 0 (long narrow blocks, a diagonal avenue, a
  central park, docks on the east shore); SUMMIT CITY x 21,200 .. 25,800, z -3,900 .. -100 (two halves on the flanks
  of a north-south ridge, a crest road, switchbacks, the ring's north side through the ridge in a tunnel); JACKPOT
  CITY x -500 .. 1,500, z -7,400 .. -4,200 (no ring road: the Strip 3,200 long down its middle, five rows of big
  blocks, desert round it); CORAL KEY as built; three towns (west by the Westway at (-6800, 500), east on Halo's old
  ground at (8600, 1300), north by the Spur at (1900, -2500)).
- **Land:** mainland 225 M studs2 (x -9,800 .. 14,600, z -9,500 .. 2,290), west land 66 M, east land 85 M (all snow),
  Coral Key 46 M: 325 M of new land = about 4,950 terrain tiles of 256; sea inside the border about 8,600 tiles.
  Border 139,000 studs round.
- **Sky city:** drawn south-west over the sea at (-6500, 7400) with its road up from the south shore: a marker only,
  its own later stage.
- Open with this layout: whether Coral Key stays south-east of Downtown (as built) or moves due south (its frame is
  re-runnable; the Halo Bridge would then be replaced by a second fork off the Coast highway's south-west corner).
  ANSWERED: "Leave it".

## AFTER THE YES: facts measured, one nudge, two contracts out (2026-11-21 ~12:18-12:35Z by this PC's `date -u`; nothing built yet)
- **Halo City's shift is T = (+2,048, 0, -5,120), not the picture's (+2,048, -4,608): MY change after the yes, 512
  further north (told the user).** Why: today's terrain ends at z -2,560; at -4,608 the moved beltway's south side
  (z -2,558) sat on that edge with City 2's old hills (up to ~22) under its deck. At -5,120 the beltway box is
  x 8,998 .. 12,898, z -6,170 .. -3,070 and the 500 of shifted ground round it stops at z -2,570: no tile of today's
  is involved. Centre (10,948, -4,544), 11,850 straight from Downtown. After the move `C2JW` = (8998, 0, -4544),
  `C2BS_33` = (10948, 0, -3070). The mainland's north-east corner and the stage border moved out for it
  (`tools\frame_overview.py`, redrawn).
- **Today's terrain, in 256 tiles (two columns read per tile):** land x -2,816 .. 11,520, z -2,560 .. 2,304; the sea
  south of it; nothing west of -2,816, north of -2,560, east of 11,520. **Backdrop mountains (100+ high) stand
  outside the old walls: the band x -2,816 .. -2,300 down the old map's west side and the band z -2,560 .. -1,792
  along its north side, with level gaps** (one at x 256 .. 512, where the North Spur's line runs: read from two
  columns a tile, to be confirmed by `10_clear` "dry"); City 2's hills along z -2,560 .. -1,600 east of x 4,800.
  So the "hills on the way to Jackpot City" exist already: the North Spur's cutting through that band is where its
  tunnel goes, and the Westway gets one through the west band.
- Parts in Halo City's region (the beltway's line grown by 120), main place: City2Buildings 5,743 (Outer 3,785,
  Lower 728, Core 366, Market 348, Shore 315, Landmarks 108, Spire 93), City2Land Signals 384 / StopSigns 54 / Woods
  381 (+415 within the next 280), Roads.City2 3,477 (+60), Roads.MXSouth 5 (+18), Roads.SlipRoads 23.
- **Contracts written and given to two Opus subagents at max effort (files only, no Studio):**
  `contracts\D_halo_move.md` -> `35_halo_move.lua` + `reports\D.md` (the rigid shift of what stands in the beltway,
  and of every number in scripts that says where it is: RoadNetwork's CITY2 nodes with a new node `C2MW_61` so the
  Midway stays, the quests' places, the ferry, the map data);
  `contracts\E_mainland_frame.md` -> the region switch (`layout.lua` a loader, `layouts\south.lua`, `layouts\main.lua`),
  the builders generalised (`10_clear`, `20_terrain` with "reshape" and "cut", `40_roads`, `60_world`, `70_border`,
  `90_check`), `reports\E.md`. The mainland's roads in that contract: Eastway (from the Midway's end along z 576 to
  the east shore), Halo Bridge North (the bridge's start carried up to the Eastway), Halo Spur, Mesa Road, North
  Spur, Westway, Jackpot City (Strip x 400, frontage x -300, back street x 1,300, six cross streets, four joins to
  the Spur), three towns (west box x -7,400 .. -6,200 / z 200 .. 1,000; east x 7,300 .. 8,500 / z 800 .. 1,600;
  north x 700 .. 1,900 / z -3,500 .. -2,700), a closed stage border round the mainland and Coral Key.
- **Order agreed for the real run (one lock session where marked):** main terrain "apply" -> [slip roads reverted ->
  `35_halo_move` apply + data -> south's Halo Bridge change (roads for that chain, "net")] -> main terrain "reshape"
  (Halo's old ground) -> main `10_clear` -> "cut" -> roads -> "net" + "slip" -> the slip builder -> border (old west,
  north and east walls out) -> breakables, `80_ridewalls`, checks, traffic gate, `75_map`.
- **Measured along the new highways' lines after the contracts went out (told both agents; contract E updated):**
  the North Spur's corridor (x 320 .. 400) is level ground from the Ring to the terrain's end at z -2,400, a pass
  between two backdrop mountains (11 Forest trees and the north wall in it): no cutting, and no tunnel by necessity
  there; **the Westway cannot leave the Coast at z 612: a wall-ride course (`Map.CityStunts`, `Map.StuntGates`) and a
  190-high mountain stand west of the highway there (mountains z 600 .. 1,000 and from 1,600 south; stunt parts z 200
  .. 700 and 1,300 .. 1,700). The band z 1,000 .. 1,300 holds only the edge wall: the Westway leaves at the Coast node
  nearest z 1,150**, runs west to x -4,000, then to z 0. The Halo Spur's line crosses City 2's hills (up to 30) between
  z -2,400 and -1,600. The old walls are four folders: `Map.EdgeWall` (1,314 instances), `EdgeWallNorth` (246),
  `EdgeBlock` (16), `Bounds` (33).
- **Two more contracts out the same hour (Opus subagents, files only, staged copies, never `src\`):**
  `contracts\F_maps_min_width.md` -> `stage_maps\src\...` + `94_map_check.lua` + `reports\F.md` (the world map draws
  a highway never under 2 px and a street never under 1 px; the minimap unchanged);
  `contracts\G_trunk_traffic.md` -> `stage_traffic\src\Shared\Traffic.lua` + `tools\g1_traffic.lua` + `reports\G.md`
  (a per-road density option; with none set the plan must be identical car for car). Why now: the mainland's stage
  alone adds about 35,000 studs of highway, about 700 cars at the Coast's density, over the 1,600 cap.
- The breakables pass (`build\map\breakables.lua`) stores world positions on every unit (`Base` ...): it must run
  again after Halo City moves. It already knows a `Fence` kind (single-part, from `escapes.lua`): the towns' fences
  can be that.
- **Not in these two contracts (next ones):** the four hill tunnels as tubes over the cuttings; signals, stop signs
  and sidewalks for Jackpot City and the towns (the kit builders read `W.Grids`); the east and west lands with
  Summit City and Neon Harbor; the Northern Causeway and its rock islands; Bayshore West / East with the sea tunnel;
  the trunks' thinner traffic; the maps' least drawn width; the towns' houses and breakable fences.

## THE WORLD MAP'S LEAST ROAD WIDTH: PUSHED (2026-11-21 12:45Z, under the lock; contract F, report `reports\F.md`)
- `UI/MapLayers` (19,327 bytes) + `UI/WorldMap` (67,819): `MapLayers.LEAST = { highway = 2.0, road = 1.0, step = 1.15 }`
  (screen px); `layers:zoom(px)` from WorldMap on every view change; widths change only when the zoom crosses a x1.15
  step, then only the tiles in view are resized. The minimap never calls it. The diff was read line by line.
- `94_map_check.lua` "stage" before the push (Studio's scripts against the staged ones): minimap 0 frames differ;
  0 fills drawn otherwise where the real width is larger; today's world, phone, whole-world zoom: highway 1.13 ->
  2.09 px, 36 street 0.62 -> 1.05; a pretend 60,000 x 24,000 world, phone: 0.56 -> 2.10 and 0.31 -> 1.05 (PC 1080:
  1.21 -> 2.24, 0.66 -> 1.12). One zoom step at the whole-world zoom writes up to 1,584 road frames; from the whole
  world to the zoom where no road is clamped: 11 steps on the phone in the big world. Its cost on a low-end phone is
  unmeasured; nobody has seen it.
- Studio = disk for the two (push read back), `pack.py` run. Before: `backups\2026-11-21-map-expansion-stage1\
  pre_minwidth\`. The gate "the maps need a least drawn width" is closed.

## USAGE LIMIT HIT (2026-11-21 ~12:58Z): the three subagents still writing were cut off; resumed 13:02Z
- "You've hit your 5-hour limit, resets 8:50am (America/New_York)" (= 13:50Z) ended the agents of contracts D, E and G
  and this session's turn. State found at 13:01Z: the place holds nothing new but the map-width push; the lock absent;
  `35_halo_move.lua` on disk (40,764 bytes) without its offline validation or `reports\D.md`; `stage_traffic\src\
  Shared\Traffic.lua` + `RoadNetwork.lua` staged mid-edit, `tools\g1_traffic.lua` not yet changed; contract E's agent
  had written no file (no `layouts\`, `layout.lua` and the south builders untouched).
- All three were resumed in their own contexts (SendMessage to the same agents: they continue, not restart). If one
  is cut off again: resume the same agent after the reset, never start a new one on a half-written file.

## `35_halo_move.lua` WRITTEN (subagent D), READ LINE BY LINE, DRY RUN PASSES IN THE MAIN PLACE (2026-11-21 ~13:15Z; nothing applied)
- 975 lines; report `reports\D.md` (what it does, 12 assumptions with their lines, the order to run). Modes dry /
  apply / undo / data / data-undo / check. T = (2048, 0, -5120), one constant (line 36).
- **Dry run (1.6 s, writes nothing):** 55 chains of `Roads.City2` move, the Midway alone crosses the region's edge and
  stays (16 of its parts lie in it); what moves, things / parts: Core 12 / 366, Landmarks 21 / 108, Lower 24 / 728,
  Market 6 / 348, Outer 121 / 3,785, Shore 11 / 315, Spire 93 / 93, Signals 64 / 384, StopSigns 27 / 54, Woods 364 /
  877, Roads.City2 2,483 / 3,461, 2 beltway barrier pieces in `MXRemoved.Beds` (+ 4 MX copies on the beltway);
  0 things taken whole with a part outside; balloons in the region 0; 946 breakable models, all pivoted on their Base;
  no value objects. Scripts: RoadNetwork 607 edits (605 nodes + `C2MW_61` + the Midway's last name), Places 32,
  MapData 207, its MapOriginals copy 207; RoadNetwork's CITY2 nodes against City 2's layout 0 off; Config, Cast,
  BalloonFerryController, MissionController, CineShots hold no place in Halo City. All as the agent's offline mirror
  said. "apply" refuses today, as meant: 32 slip-road pieces stand in the region (reverted first in the real run).
- World places kept as attributes move with their things: `Base` (946), `DeckTop` (4), `C2Rect` (174); `RideFaces`
  and `Crown` are relative to the model. After the move: `80_ridewalls` and `breakables.lua` again.
- Waits for contract E (the new ground must be written before the city is moved onto it).

## A ROAD'S SHARE OF AI TRAFFIC: PUSHED (2026-11-21 13:46Z, under the lock; contract G, report `reports\G.md`)
- `Shared/Traffic` (89,473 bytes): a chain option `density` (0 < share <= 1) in the road data; a route takes the largest
  share of the roads it drives; highway clusters stand 1 / share as far apart, street slots are filled share as often;
  the timetable never changes; a thinned route's cars come from their own seeded stream, so every other route keeps
  its cars. `Shared/RoadNetwork` (127,998): one marked line in `addEdge` carries `o.density` to the edges (+ 2 doc
  lines); the builders' block rewrites leave it alone. The diff was read line by line.
- **Proven in Studio before the push (`tools\g1_traffic.lua` `{ base = true, compare = true }`, Roblox's own Random):
  old and new planner on today's roads with no share anywhere: 1,469 cars, 47 routes, 0 dropped each; identical, 1,517
  plan lines; every car's pose identical at three moments.** The agent's offline runs (Lune) say the same for the whole
  planned network (5,072 cars) and give 3,175 with every trunk at 0.35.
- **Nothing uses the option yet:** no chain carries `density`; `city2\60_world.lua`'s `optsOf` does not write it. To do
  with the mainland's road data: the layout gives its trunks a share and the writer emits it (a small edit, then the
  gate with `density = { ... }` what-ifs first).
- Seen by the agent offline, with and without the option (so not this change's): car overlaps at Halo City's traffic
  lights. Not looked into; the tool's `overlap = { seconds = 120, dt = 0.25 }` measures it in Studio.
- Unmeasured: the client's 4 Hz `Traffic.query` on a low-end phone as the plan grows.
- Studio = disk for the two (push read back), `pack.py` run. Before: `backups\2026-11-21-map-expansion-stage1\
  pre_density\`; undo: push those two back.

## THE MAINLAND BUILD HAS BEGUN: NEW GROUND IN, HALO CITY MOVED (2026-11-21 13:54-13:59Z, under the lock; NOT published; DO NOT PUBLISH)
Contract E's builders (report `reports\E.md`) were read line by line; dry runs in the main place passed after one fix
of mine (`layouts\main.lua`: an `end` too many after an if-expression in the layout's own checks: the agent's mirror was
Python, so Luau never parsed it). The Westway was sent back once: the Coast's west side is a viaduct at y 30 (C028 ..
C041), so it now FORKS off the Coast at C003 (-1700, 0, -110), where the north leg begins its bend south, at ground
level, as the Coast Bridge does at C150 (corridor measured: level ground, Forest trees, the old west wall).
Region runs: `_G.MX_MAIN = true`, `_G.MX_REGION = "main"` (unset = south), `common.lua`, `C.run(file, mode)`.
- **Layout numbers in the place:** 74 chains (16 highway pieces 36,962 studs, 58 street pieces 44,364), 244 new nodes,
  8 junctions with lights, 11 slip sides; terrain 4,705 tiles (1,905 sea, 2,800 shaped), 14 held terrain already.
- **1. main `20_terrain` "apply" (13:54-13:56Z): 4,705 of 4,705 tiles, 14 merged with the backdrop mountains they
  held (their voxels before kept as TerrainRegions in `ServerStorage.MXRemoved.MainTerrain`), 0 errors.** Spot checks
  (voxel columns): Halo's new centre (10948, -4544) top 30 Pavement (as the old centre); the west backdrop mountain
  runs out over the seam 118 -> 98 -> 34 at x -2,804 / -2,900 / -3,100; Jackpot City, the towns and the north cape
  level; sea with water outside every shore.
- **2. slip roads reverted** (`_G.SlipRevertOnly = true` + `build\map\sliproads.lua`): 45 pieces put back, 1,068 of its
  own deleted; `Map.Roads.SlipRoads` is gone until step 9. **So today the island's ring has no exit / merge lanes.**
- **3. `35_halo_move` "apply" (1.7 s): 3,227 things moved by (2048, 0, -5120)**: Core 12 / 366, Landmarks 21 / 108,
  Lower 24 / 728, Market 6 / 348, Outer 121 / 3,785, Shore 11 / 315, Spire 93 / 93, Signals 64 / 384, StopSigns 27 /
  54, Woods 364 / 877, Roads.City2 2,482 / 3,462, 2 pieces in MXRemoved.Beds. **"data": RoadNetwork 607 edits, Places
  32, MapData 207, MapOriginals.MapData 207** (texts before / after in `ServerStorage.MXRemoved.HaloMove`).
- **4. south's change** (region unset): `10_clear` "undo" (11 back, 3 copies gone) + "apply" (5 pines, 4 Coast
  barrier pieces, 1 copy: the beltway opening is no longer south's); `40_roads` "apply" "HaloBridgeStub0"; `60_world`
  "net" (MXHB_01 (8900, 0, 2050) is the bridge's own first node; the block no longer names C2BS_33) + "slip" (18 rows).
- **Checks after:** `35_halo_move` "check": 0 things left behind, 3,225 moved things each by exactly T, none outside,
  946 breakable models pivoted on their Base, RoadNetwork's CITY2 nodes 0 off with the Midway ending at C2MW_61,
  Places 0 left / 32 moved, MapData and its copy 0 left / 207 moved, HaloCity's anchor (10948, -4544); **its one FAIL
  is the count line, as expected** (south's `10_clear` put the 2 beltway pieces back from Beds and removed its 2
  copies there). South `90_check` "road" HaloBridgeStub0: 0 off level, 0 blocked; "net": 1,515 nodes, 1,638 edges
  (as before), 79 chain ends reached from Downtown.
- **Scripts read back to `src\`** (receiver `..\city2\port\receiver.py` on port 58762 -> `stage_readback\`):
  RoadNetwork 129,380 bytes, Missions/Places 44,888, UI/MapData 32,651; `pack.py` run. Before:
  `backups\2026-11-21-map-expansion-stage1\pre_halo_move\`.
- **STATE OF THE PLACE NOW (unfinished):** Halo City stands at its new place on its new ground, cut off (no road
  reaches it; it lies outside the old north wall and the world bounds); its old ground still has the terraced hill and
  the trees left behind; the Midway ends dead at C2MW_61; the Halo Bridge starts at MXHB_01 with nothing north of it.
  Still to run: main "reshape", `10_clear`, "cut", `40_roads`, `60_world` net + slip, the slip builder, `70_border`,
  then breakables, `80_ridewalls`, checks, the traffic gate, `75_map`.

## THE MAINLAND'S FRAME IS IN THE MAIN PLACE (2026-11-21 13:59-14:05Z, under the lock, one take per step; NOT published)
After the new ground and Halo City's move (the section above), in this order, each `_G.MX_REGION = "main"`:
- **5. `20_terrain` "reshape":** 299 of City 2's tiles written again: Halo City's old terraced hill is level ground
  (spot columns: (8900, 576), (7900, 1200), (8492, 800), (10948, 0) all at the plain's level). No record: its undo is
  City 2's own terrain builder.
- **6. `10_clear` "apply":** 66 things to `ServerStorage.MXRemoved.MainBeds` (22 trees: 20 Forest, 2 left on Halo's old
  ground; 34 old wall parts standing in beds; 10 barrier / sound-wall pieces: the Ring's at RN_N, the Coast bend's at
  C003, the moved beltway's at C2BS_33), 7 copies laid.
- **7. `20_terrain` "cut":** 42 of 63 stretches cut, 1,323,684 studs^3 cleared (nearly all of it the Halo Spur through
  City 2's hills between z -2,400 and -1,600; the rest the beds), each kept as a TerrainRegion in
  `MXRemoved.MainCuts`.
- **8. `40_roads` "apply" (8 s): `Map.Roads.MXMain`: 74 chains, 2,374 parts (+ 26 MX pieces), 511 lights, 482 paint
  SurfaceGuis.** `90_check` "road": 23,631 surface samples, **0 off level**; 6 car boxes blocked = the three end walls
  (Eastway, North Spur, Westway: by design); terrain above a road 0 of 5,440.
- **9. `60_world` "net"** (block `-- MX MAIN`, 244 nodes, 74 chains; RoadNetwork 1,759 nodes, 1,910 edges, 61 junctions
  with lights; WorldBounds x -10,712 .. 15,412, z -10,312 .. 10,712), **"traffic" (MaxCars 1,600 -> 2,000), "slip"
  (11 rows between `-- MX MAIN SLIP` lines; 29 with south's 18); then `build\map\sliproads.lua`: 591 lane pieces, 29
  noses, 72 barrier pieces trimmed, 3 lamps moved, 0 things left in a lane's way; `Map.Roads.SlipRoads` 620 parts.**
  (That builder reads RoadNetwork from `src\`, not Studio: the read-back comes first.)
- **THE TRAFFIC GATE (the place's own planner, `tools\g1_traffic.lua` `{ base = true }`):** with the mainland at the
  Coast's density 2,242 cars (Eastway 146, Halo Spur 75, Mesa Road 160, North Spur 179, Westway 152 = 712 on the five
  trunks). **My choice: the five trunks carry `density = 0.35`** (`layouts\main.lua` `HW`; the writer now emits it:
  `tools\fix_density_emit.py`, a small fix of mine to `..\city2\60_world.lua`, before in `pre\before_density_emit\`):
  **1,781 cars (trunks 251), 66 routes, 0 dropped, 0 forced turns, 1.0 s; the 61 other routes identical car for car,
  no timetable changed.** `90_check` "traffic" after: 1,767 cars. South's two bridges keep full density.
  **Seen by the tool, not this job's: 16 car overlaps a minute at Halo City's lights (routes 13 / 14 / 15 against 20),
  the same with and without the share: a fault of Halo City's own traffic plan, to be looked at separately.**
- **10. `70_border` "apply":** the closed line round the mainland and Coral Key: 48 runs, 80,780 studs (28 of south's
  pieces kept, 12 to `MXRemoved.MainBounds`); **all the old walls out: 1,535 parts to `MXRemoved.MainWalls`**
  (EdgeWall, EdgeWallNorth, EdgeBlock, the old Bounds; with the 34 from the beds = all 1,569). `90_check` "border":
  walked 80,780 studs, widest stretch with no wall 0.0. Map attributes WorldMin (-10712, -60, -10312), WorldMax
  (15412, 960, 10712).
- **11. Passes:** `build\map\breakables.lua`: Breakable tags 5,594 -> 6,099 (a moved Halo lamp's Base = its pivot at
  the new place); this folder's `80_ridewalls` "apply": RideWall tags 408 -> 408, City 2's 174 buildings 714 faces.
  `90_check` "net": 97 chain ends reached from Downtown, the farthest C2JW (Halo City's west junction by the Mesa
  Road) 15,418 studs = 81 s at 190. "count": within 1,024 of Jackpot City's middle 218 parts / 67 lights; the towns
  220 .. 289 parts / 54 .. 57 lights. **Workspace 55,498 parts, 127,253 instances.**
- **Scripts: Studio = disk 292 / 292 (`verify_all`)**: RoadNetwork 152,788 bytes, ChaseConfig 109,113 (read back),
  `pack.py` run. Before: `backups\2026-11-21-map-expansion-stage1\pre_main_net\`.
- **NOT done in this stage (next):** the maps do not know the new land (`UI/MapData` bounds still end at x -2,300 /
  z -1,550: Halo City's new place, Jackpot City and the towns are off both maps); no signals, stop signs or sidewalks
  in Jackpot City and the towns (the kit reads only south's grid); no buildings, houses or props; the Midway's old stop
  line is still painted where the Eastway carries on (x 6,917); the four tunnels; trees on the new land; quests,
  safe zones, police / helicopter heights, free-cam range for the new land. Nothing was driven or seen.
- **Undo, backwards:** `70_border` "undo"; slip roads reverted + `60_world` "slip-undo", "traffic-undo", "net-undo"
  (then read RoadNetwork / ChaseConfig back, or copy `pre_main_net\` and push); `40_roads` "undo"; `20_terrain`
  "cut-undo"; `10_clear` "undo"; `20_terrain` "undo"; south: `pre\before_regions\layout.lua` as layout.lua and its
  steps; `35_halo_move` "undo" + "data-undo"; City 2's terrain builder for the old hill. Or the Studio waypoints.

## THE USER, DRIVING THE NEW LAND (2026-11-21 ~14:30Z, through the coordinator, word for word): "the intersection im at right now between cost bridge and coast highway the ground sticks out and it shouldnt"
- **Found by scan (rays at the roads and at the terrain, 4-stud grid, x 2,900 .. 4,350, z 1,950 .. 2,500): terrain
  stood 1.4 OVER the old Coast highway's deck at 148 points, x 3,032 .. 3,212, z 2,098 .. 2,114**: at the Coast fork,
  where the Coast Bridge leaves at C150 and the highway bends north.
- **Cause: this morning's grass fill beside the narrowed highways** ("AFTER THE SHOULDERS": 452 strips, 34 .. 50 off
  each line). It was written as a berm 1.8 over the road's node height (about 2 over the ground beside it, 1.4 over a
  road surface), 16 wide, along both sides of the Midway, the Bayline east of its tunnel and the Coast Bridge's first
  piece; at the fork it ran straight across the Coast's own bend. (The moved beltway and the Halo Bridge's start have
  none: new or reshaped ground.) Not the mainland stage, not the fork's move.
- **Fixed (14:44-14:48Z, under the lock, waypoints "Before MX grass berm fix" / "MX grass berm fix"):
  `tools\fix_grass_berm.lua` (dry / apply / undo): 6,681 terrain columns lowered** (Midway 4,484, Bayline 1,370,
  Coast Bridge's first piece 972): the band is a straight bank from the plain's level beside the barrier to the ground
  outside it; under another road's surface in the band (the Coast's bend at the fork) the game's bed, 1.8 under that
  surface. Never raises anything. Each stretch's voxels before are TerrainRegions in
  `ServerStorage.MXRemoved.BermFix` (its "undo" pastes them back) + `MXRemoved.ForkLump` (my first try's region).
- **A mistake of mine on the way, found by reading the cells back:** smooth terrain's surface in a column stands at
  the top cell's CENTRE + 4 x its occupancy (City 2's tile writer's rule), not its foot + 4 x occupancy. The first
  two writes used the foot, wrote the occupancy that already stood there and changed nothing; edit-mode rays were
  right all along.
- **After:** the fork box: terrain at or over a road surface at 0 points; the strip beside the bridge's first piece
  level at the plain (-0.2). A second dry run still lists 499 columns 0.3 .. 1.2 over the road's node height on the
  Midway and the Bayline: banks rising to the hills beside them, as meant.
- **The whole network, new tool `tools\terrain_over_roads.lua`** (every RoadNetwork edge, across the deck + 22 each
  side every 6 studs, 731,457 rays, background `_G.MX_TerrScan`): before the fix 199 points (the fork 150, the Midway
  10 at +0.3, the Summit Road 31 at +0.4, two Halo spokes at the surface); **after: 39 points on 3 roads, none of
  them this job's: the Summit Road 31 (+0.4 at most, City 2's mountain road as built), Spoke0 / Spoke3 4 each (0.1
  under the surface on Halo's terraces). The mainland stage's roads, both bridges and every slip lane: 0.**
  **Run this tool after every stage that writes terrain or lays roads** (`90_check` "road" only looks at the
  region's own decks).
- The user's play test was running in that window: the edit DataModel's terrain changed, their running test did not;
  they see it on their next start.

## THE USER (2026-11-21 ~14:55Z): "ok tell me when its done"; "you can use fable for this if its faster/better"
- Subagents may run on Fable as well as Opus (saved to the memory note on subagents). An agent already running
  keeps its model.
- **Under way, three subagents (files only):** contract H (the maps + the street kit for regions; the Opus agent that
  wrote E, resumed); **contract I `contracts\I_west_frame.md` -> `layouts\west.lua` + `reports\I.md` (Fable): the west
  land, NEON HARBOR's ring road, its grid of long narrow blocks (8 avenues x 11 streets), the central park, one
  diagonal avenue meeting the grid only at 4-way crossings of its own, three dock roads, the Westway's sea bridge
  from main's end wall at (-9400, 0), the border's west run; contract J `contracts\J_east_frame.md` ->
  `layouts\east.lua` + `reports\J.md` (Fable): the east land all snow, a north-south ridge 90 high along x 23,500,
  SUMMIT CITY's ring road (south side over the ridge at 6 % at most, north side through it in an open cutting, marked
  for the tunnel contract), two flank grids, three streets over the ridge, a crest road, one switchback, the
  Eastway's sea bridge from main's end wall at (14150, 120), the border's east run.** Build order: west, then east
  (the east's border line contains the west's).
- A small fix of mine for the east: `..\city2\20_terrain.lua` `MATS` knows `Snow` (before: `pre\before_snow\`).
- Tell the user when contract H's pieces are built and checked (the maps cover the new land; lights, signs and
  sidewalks in Jackpot City and the towns), and again after each region.

## THE MAPS AND THE STREET KIT FOLLOW THE MAINLAND (2026-11-21 15:02-15:04Z, under the lock; contract H, report `reports\H.md`)
Written by the subagent that wrote E; `75_map.lua` (570 lines) read line by line, the layouts' and City 2's diffs
read, `45_signals.lua` read, `50_sidewalks.lua` and `10_clear.lua`'s paint mode read at their heads and by what they
create (not every line); dry runs for BOTH regions first: south comes out as it stands (MapData 32,651 -> 32,651
bytes, 76 poles at 19 junctions, 8 stop signs, 180 sidewalk parts).
- **`75_map` "apply" (region main):** `UI/MapData` 32,651 -> 45,416 bytes between `--[[MXMB]]` .. `--[[MXME]]`: water
  +317 rects (the sea round the mainland), sand +125 (64 beach, 61 desert), urban +1 (Jackpot City's paving),
  `JackpotCity = {500, -5800}`; bounds x -10,712 .. 15,412, z -10,312 .. 10,712 with a note of the numbers under them;
  `UI/MinimapPOI` DISTRICTS + JACKPOT CITY (a name only); `UI/MapRoadNames` NAMES + Eastway, Halo Bridge (the north
  piece), Halo Spur, Mesa Road, North Spur, Westway, The Strip; the same in `ServerStorage.MT2Assets.MapOriginals`.
  The towns have no name and draw nothing (as the Suburbs). Its "undo" takes out only the mainland's.
- **`94_map_check` (main):** tiles holding items 235 -> 329; frames with every tile shown 3,021 -> 3,464; on the
  canvas now: Halo City's new centre, Jackpot City, all three towns, every new highway's far end; JACKPOT CITY's
  anchor inside the bounds and on land; the new chains' names resolve; minimap canvas PC 7,666 x 6,170 px, phone
  4,018 x 3,234 px (0.2935 / 0.1538 px a stud as before); the whole world fits at zoom 0.0273 on a PC and 0.0160 on
  the phone. (Its line "WRONG: ... the highway's fill is 0.66 px" is the check's older formula part, which does not
  know the least width; its least-width part gives 2.29 / 1.15 px a third of the way in.)
- **`45_signals` "apply":** Jackpot City 30 poles at 8 junctions (184 parts) + 3 stop signs; the towns' stop signs 1,
  1 and 11 (T-junctions only: the game's own rule puts none at their 4-way crossings, and AI traffic does not stop
  there either). **`50_sidewalks` "apply":** Jackpot City 49 parts, west town 29, east town 29, north town 55 (the
  towns' residential streets keep 60 clear beyond their sidewalks for yards). Folders `Map.MXLand.Signals<tag>` /
  `StopSigns<tag>` / `Sidewalks<tag>` (J, TW, TE, TN; south's C).
- **`10_clear` "paint":** the Midway's old stop line (one stroke at (6914, 0, 593)) is in `MXRemoved.MainBeds`.
- **Passes:** `breakables.lua` again: 6,145 tags, 5,477 units (Lamp 2,058, Tree 3,263, Pole 67, Umbrella 55, Bench 12,
  Cone 11, Fence 7, Crate 4). Scripts read back to `src\` (`tools\receiver.py`, port 58763: any script name; City 2's
  receiver refuses MapRoadNames): MapData 45,416, MinimapPOI 24,106, MapRoadNames 17,035; `pack.py`; **Studio = disk
  292 / 292**. Before: `backups\2026-11-21-map-expansion-stage1\pre_main_maps\`. Workspace 55,875 parts, 128,465
  instances.
- Note from the agent for the user: the old map already has a "Mesa Rd" (West3) beside the new "Mesa Road".
- Not seen on screen by anyone: both maps with the bigger canvas, the lights and sidewalks.

## THE SESSION IS MOVED TO THE USER'S SECOND ACCOUNT (2026-11-21 ~16:30Z)
The user (through the coordinator): "can we move the cars and map expansion to the physrion2 account open" (this
account's 5-hour limit was about to run out). Both layout subagents were told to make their files whole and write
their state: the west's finished (`layouts\west.lua` 905 lines, `reports\I.md` with "STATE AT STOP", the `W.EndWalls`
option in `10_clear.lua`); the east's `layouts\east.lua` stood at 1,002 lines (16:19Z): `reports\J.md` says how far it
is, if it exists. Neither is reviewed or run. Nothing was run in Studio after 15:04Z. The lock was not held. Records
brought up to date: HANDOVER.md ("STATE AT THE MOVE", the other sessions and their files, the steps and checks of a
region's stage, NEXT 2), `CLAUDE.md` (the berm fix + the maps / kit stage: `tools\claude_md_main_maps.py`), the shared
note. The user was told at ~15:1xZ that the maps piece is done, with two things to judge (the old "Mesa Rd" beside
the new "Mesa Road"; names for the three towns).

## THE WEST'S FRAME IS IN THE MAIN PLACE: NEON HARBOR (2026-11-21 16:35-16:41Z, on the user's second account)
The user, on the other account's window: "continue im on right desktop"; and while it ran: "use fable high to build
this too not opus agents" (every subagent of this job from now on: Fable, high effort). Layout `layouts\west.lua`
(contract I, `reports\I.md`), read line by line by the planning session; every dry run gave the report's numbers.
Two lock takes (16:35:28Z-16:37:4xZ and 16:39:40Z-16:41:0xZ; the garage-bank session held the lock just before).
- `20_terrain` apply: 3,975 tiles (sea 2,801, shaped 1,174; 0 held terrain), record `MXRemoved.WestTerrain`.
- `10_clear` apply: the Westway's end wall (`Map.Roads.MXMain.WestwayStub1.EndWall`) to `MXRemoved.WestBeds`.
- `40_roads` apply: `Map.Roads.MXWest`, 116 chains, 97,921 studs, 2,817 parts (2,855 with the kit's later count),
  590 lights: the ring road WRing (box x -25,700 .. -21,300, z -3,600 .. 0), 8 avenues x 11 streets with the park
  (no street between avenues 4-6, streets 4-8), the diagonal avenue in ten chains (skew joints: the minor deck starts
  0.05-0.10 lower under the through deck), 14 links, 3 dock roads, the Westway's sea bridge (12,114 studs, top y 57).
- `60_world` net: RoadNetwork 152,788 -> 185,161 bytes, block `-- MX WEST` (274 nodes, 116 chains); 2,033 nodes,
  2,271 edges; WorldBounds x -29,612 .. 15,412. "slip": 18 sides; `build\map\sliproads.lua` laid again for all 47
  sides (953 lane pieces, 110 barrier pieces trimmed, 47 noses, 3 props moved, 0 things left in a lane's way).
- `70_border` apply: 72 runs along 120,810 studs; 22 of the mainland's west pieces to `MXRemoved.WestBounds`.
- Traffic gate (`tools\g1_traffic.lua` `{ base = true, maxCars = 20000 }`, Studio's own modules): 2,353 cars, 77
  routes, 0 dropped, 0 forced turns; WRing 314, WestwayBridge 87 (249 without its 0.35), the grid 150 or so; two
  routes with no car (WDock2 and the east town's TESt2); adding a region moves some older streets' cars by a few
  (one shared random stream). Cap: `W.TrafficCap` 2000 -> 2600 (`tools\fix_west_cap.py`), `60_world` "traffic".
- The kit: `75_map` apply (MapData 45,416 -> 54,544 bytes, NEON HARBOR, the bridge named Westway; bounds
  x -29,612 .. 15,412), `45_signals` (104 poles at 27 junctions, 20 stop signs), `50_sidewalks` (290 parts) after
  three lines were added to it that read `W.Grids[n].diagonal.cuts` (before: `pre\before_cuts\`), so no strip lies
  across the diagonal. No lights or signs on the diagonal's own 12 junctions (the planner gives two roads one phase
  under 45.6 degrees; the kit's poles are placed for square corners), no sidewalk along it, none on the dock roads.
- Checks: `90_check` road 27,921 samples, 0 off level, 36 car boxes "blocked" = the 36 slip noses that close each
  street's old mouth (0 other), terrain over a road at 0 of 7,220 points; net: 120 chain ends reached from Downtown,
  the farthest MXWR_60 at 29,760 studs (157 s at 190 studs/s); border gap 0; `tools\terrain_over_roads.lua`: the same
  39 points on 3 roads as before, none this job's; breakables 6,067 units (6,859 tags); ride walls 408 -> 408;
  `verify_all` 292 / 292; within 1,024 of Neon Harbor's middle 562 parts, 78 lights (Downtown 14,816 / 228);
  Workspace 60,119 parts / 143,986 instances; `94_map_check`: every west spot on the canvas, 374 -> 428 tiles,
  3,948 -> 4,249 frames.
- One edit-view still of a skew joint, looked at by the session: `stills\west_neon_harbor_diagonal_at_street8.jpg`
  (the diagonal over street 8: no hole, sidewalks stop at the diagonal). Nothing driven.
- Scripts read back: RoadNetwork (186,799), ChaseConfig (109,132), MapData, MinimapPOI (24,235), MapRoadNames
  (17,180). Before: `backups\2026-11-21-map-expansion-stage1\pre_west_net\`, `pre_west_maps\`.
- NOT done in the west: buildings, the park's trees, piers at the docks, the ring road's name on the map, the
  underground level. Undo backwards as `reports\I.md` "Order to run" says.

## THE EAST'S FRAME IS IN THE MAIN PLACE: SUMMIT CITY (2026-11-21 16:43-16:48Z)
Layout `layouts\east.lua` (contract J, `reports\J.md`), read line by line by the planning session; every dry run gave
the report's numbers. Two lock takes (16:43:36Z-16:46:0xZ, 16:46:58Z-16:48:2xZ).
- `20_terrain` apply: 3,117 tiles (sea 1,637, shaped 1,480; 0 held terrain), all Snow on land (Ground under decks,
  Sand at the shore), the north-south ridge along x 23,500 (90 high), record `MXRemoved.EastTerrain`.
- `10_clear` apply: the Eastway's end wall (`Map.Roads.MXMain.EastwayStub1.EndWall`) to `MXRemoved.EastBeds`.
- `40_roads` apply: `Map.Roads.MXEast`, 60 chains, 71,784 studs, 2,901 parts, 492 lights: the ring road ERing
  (box x 21,200 .. 25,800, z -3,900 .. -100; its south side climbs over the ridge at 6 % to y 90, its north side
  runs through it level in an open cutting 90 deep: `W.Tunnels` marks MXER_10 .. 18 for the tunnel's contract), two
  flank grids of 3 avenues x 9 streets (EW, EE), three streets over the ridge (EOver1..3, the middle one the
  boulevard z -2,000, up to 12.3 %), the crest road (ECrestN / S at y 90), one switchback on the east flank
  (ESwitchback, 7.5 % at most, no AI traffic), the Eastway's sea bridge (7,488 studs from MXEW_31 (14150, 120)).
- `60_world` net: RoadNetwork 186,799 -> 232,194 bytes, block `-- MX EAST` (576 nodes, 60 chains); 2,609 nodes,
  2,892 edges; WorldBounds x -29,612 .. 29,612. "slip": 9 sides; `build\map\sliproads.lua` laid again for all 56
  sides (1,134 lane pieces, 130 barrier pieces trimmed, 56 noses, 0 things left in a lane's way).
- `70_border` apply: 89 runs along 145,311 studs; 20 pieces of the mainland's east run to `MXRemoved.EastBounds`.
- Traffic gate: 2,775 cars, 88 routes, 0 dropped, 0 forced turns; ERing 323, EastwayBridge 52 (156 without its
  0.35), the flanks and the ridge 74; five routes with no car (old Birch+Maple+Pine, the west town's TWSt1 and
  TWSt2, WDock2, WDock3: each a one- or two-car route whose slot the shared random stream now leaves empty; wire
  168 KB, inflate 0.25 s on this PC). Cap: `W.TrafficCap` 2600 -> 3000 (`tools\fix_east_cap.py`).
- The kit: `75_map` apply (MapData 54,544 -> 63,810 bytes, SUMMIT CITY, the bridge named Eastway, the ring "Summit
  Loop" = the subagent's name, not the user's; bounds x -29,612 .. 29,612; marks `--[[MXEAB]]` .. `--[[MXEAE]]`),
  `45_signals` (28 poles at 7 junctions on the boulevard incl. the crest crossing, 20 stop signs; the ridge's stand at
  y 90), `50_sidewalks` (EW 75 + EE 76 parts; none on the ridge's roads: the kit lays level rectangles only).
- Checks: `90_check` road 20,742 samples, 0 off level (worst 0.16 on the switchback's hairpins), 18 car boxes
  "blocked" = the 18 slip noses, terrain over a road at 0 of 12,420 points; net: 70 chain ends reached, the farthest
  MXER_35 at 29,082 studs (153 s at 190 studs/s); border gap 0; `tools\terrain_over_roads.lua` on the whole network
  (2,892 edges, 1.19 M rays): the same 39 older points, none on a road of this job; breakables 6,559 units (7,399
  tags; every signal, stop sign and lamp of the east tagged); ride walls 408 -> 408; `verify_all` 292 / 292; within
  1,024 of the east flank's middle 510 parts, 84 lights (Downtown 14,816 / 228); Workspace 63,602 parts / 157,316
  instances / 3,300 lights; `94_map_check`: every east spot on the canvas, 472 -> 537 tiles, 4,631 -> 4,949 frames.
- Two edit-view stills, looked at by the session: `stills\east_summit_city_east_flank_and_ridge.jpg`,
  `stills\east_summit_city_boulevard_up_the_ridge.jpg` (the boulevard climbs to the crest's lights, the switchback
  beside it; the snow reads very white in edit view). Nothing driven.
- Scripts read back: RoadNetwork (233,045), ChaseConfig (109,151; MaxCars 3000), MapData (63,810), MinimapPOI
  (24,364), MapRoadNames (17,348). Before: `backups\2026-11-21-map-expansion-stage1\pre_east_net\`.
- NOT done in the east: buildings, trees, the tunnel tube over the ring's cutting, falling snow, sidewalks on the
  ridge's roads, snow on the maps (they draw land one way). Flags from `reports\J.md`: the approved picture lands
  the Northern Causeway in the middle of the 90-deep cutting and Bayshore East on the crest, where slip lanes have no
  room: both need a decision before their contracts; `75_map.lua` keeps ONE bounds note for all `overBounds` regions,
  so a region's map "undo" must be followed by the others' "apply"; `build\map\lib.lua:1042` caps the ground under a
  sloped piece to its middle's height (kept small here by short pieces).

## NEXT PICKED BY THE USER: THE NORTHERN CAUSEWAY (2026-11-21 ~16:5xZ)
Asked "What should I build next?" (Northern Causeway / Building sample row) after the west and the east were in, the
user: "Northern Causeway". Contract `contracts\K_north_causeway.md` (region "north"), one Fable subagent at high
effort writing `layouts\north.lua` + `reports\K.md` since 16:55Z. The planning session's two changes to the approved
picture, told to the user: the Causeway lands on Summit City's ring at MXER_08 (21960, -3900), not in the middle of
the 90-deep cutting, and on Neon Harbor's ring at MXWR_08 (-23231, -3600), an existing node, not at (-23500, -3600).
The building sample row on Coral Key comes after it. Bayshore: still the user's to keep or drop (asked, not answered).

## HOW FAR THE CITIES ARE, AS BUILT (measured 2026-11-21 17:1xZ in Studio: shortest way over `Shared/RoadNetwork`'s edges)
The user, after driving (to the coordinator, word for word): "neon harbor is way too far, summit city is too far too.
same with coral loop a little." Speeds: stock top speed 120 studs/s (`Config.stats`: 120 + 8 a speed level), with
BOOST x1.35 = 162. "Edge" = the last junction of the old map on the way. Home = the Home lot (-73, 520), node S_1.

| to | from Home: studs, stock, BOOST | from the old map's edge: studs, stock, BOOST | the way (studs) |
|---|---|---|---|
| NEON HARBOR, ring (MXWR_25) | 22,269 / 186 s / 137 s | C003: 20,055 / 167 s / 124 s | Westway 7,941 > Westway bridge 12,114 |
| Neon Harbor, middle | 25,922 / 216 s / 160 s | 23,708 / 198 s / 146 s | + ring and streets 3,650 |
| SUMMIT CITY, ring (MXER_128) | 23,052 / 192 s / 142 s | CO_HS: 18,601 / 155 s / 115 s | Bayline 1,537 > Midway 2,339 > Eastway 7,237 > Eastway bridge 7,488 |
| Summit City, crest | 25,356 / 211 s / 157 s | 20,906 / 174 s / 129 s | + streets 2,300 |
| CORAL KEY, ring (MXCR_03) | 10,782 / 90 s / 67 s | C150: 6,057 / 50 s / 37 s | Coast Bridge 6,057 |
| Coral Key, middle | 13,782 / 115 s / 85 s | 9,057 / 75 s / 56 s | + ring and streets 3,000 |
| HALO CITY, beltway (C2BS_33) (the yardstick: no complaint) | 15,970 / 133 s / 99 s | CO_HS: 11,520 / 96 s / 71 s | Bayline 1,537 > Midway 2,339 > Eastway 3,998 > Halo Spur 3,646 |
| Halo City, centre | 18,240 / 152 s / 113 s | 13,789 / 115 s / 85 s | + beltway and streets 2,270 |
| Jackpot City, the Strip's middle | 8,141 / 68 s / 50 s | RN_N: 5,871 / 49 s / 36 s | North Spur 4,131 > streets |

What limits a move (the lands as built): the mainland's west shore is x -9,800, the west land's east shore x -20,200
(10,400 of sea, 12,114 of bridge); the mainland's east shore x 14,600, the east land's west shore x 19,000 (4,400 of
sea, 7,488 of bridge); Coral Key's north shore z 5,500 against the old south shore z 2,290 .. 3,600. Pulling each
land in until about 2,000 of sea is left and leaving the mainland as built gives: Neon Harbor's ring about 11,950
from C003 (100 s / 74 s), Summit City's about 16,200 from CO_HS (135 s / 100 s), Coral Key's bridge about 4,300
(36 s / 27 s). Summit City and Neon Harbor cannot come under Halo City's 96 s without trimming the mainland's empty
west and east ends (the Westway is 7,941 and the Bayline + Midway + Eastway 11,113 before any sea). NOT MOVED YET:
put to the user as a choice of how close (a redraw of the world picture comes first for anything beyond the bridges).
The Northern Causeway's subagent was stopped at 17:13Z (it had written only `reports\K.md`'s first lines and the
copies in `pre\before_K\`; the three layouts are unchanged): its line follows the cities' places.

## THE USER'S ANSWERS ON DISTANCE, AND THE SAMPLE BLOCK IS OUT (2026-11-21 17:1x-17:19Z)
- Asked with the measured numbers (AskUserQuestion): how long the drive to Neon Harbor and Summit City should be from
  the old map's edge at stock top speed: **"About 1 min 30 s (Recommended)"** (= Halo City's today; the mainland's
  empty ends trimmed, short sea bridges; a new world picture shown before any rebuild); Coral Key: **"About 35 s
  (Recommended)"** (the island about 1,800 north); the Northern Causeway: **"Hold until cities move (Recommended)"**.
- The user, of Coral Key's sample block (word for word): "coral key buildings you made the textures are completely
  messed up, only good building is the builkding you ported from main area", and: "i really hope the buildings you
  are implementing look more like buildings from main area and are detailed like that or at least pulled from toolbox
  that look good". Rule for every building of this job: the main area's own kits / pack (re-dressed per city) or a
  vetted Toolbox model that looks good, at Downtown's detail; never a tower drawn from plain parts with made-up
  textures (`55_buildings.lua`'s `nightTower` is dead). `Map.MXBuildings.Sample` REMOVED 17:18-17:19Z under the lock
  (`55_buildings` "sample-undo", then `80_ridewalls`: RideWall tags 408 -> 398); waypoints "Before removing the Coral
  Key sample block" / "Coral Key sample block removed".

## THE ONE-HOUR DEADLINE: WEST AND EAST DOWN, JACKPOT CITY AND CORAL KEY FILLED (2026-11-21 17:24-17:41Z)
The user, in this session, word for word: (asked how long the whole map takes, told 1.5-2 weeks) "i need it done in
less than an hour"; "what were you doing for so many hours then?"; "we can spend the next day or two once done to
polish things, but i need a finished product for thousands of players within the next hour"; of phones: "if its in
the world, and not ui, then doesnt matter ... just make sure you arent over doing polygons, we can have some culling
system we implement later though, right now the current city is pretty solid though". Through the coordinator: "im at
jackpot city right now and its completey empty"; "im guessing coral key isnt done either since its also empty ...
just add more things to the sides and around the map when driving to each of these areas".
- The picture `frame_overview_v4_small.png` (cities pulled in) was approved ("Yes, rebuild like this") at ~17:22Z.
  **17:24-17:30Z, under the lock: THE WEST'S AND THE EAST'S FRAMES WERE TAKEN DOWN** with the builders' own undo
  modes backwards (kit, maps, traffic cap, border, slip rows, road data, roads, end walls back, terrain): RoadNetwork,
  MapData, MinimapPOI, MapRoadNames came back BYTE FOR BYTE as before the west (`pre_west_net\`, `pre_west_maps\`);
  ChaseConfig only differs by another session's edit (MaxCars 2000 again); the mainland's map bounds laid again
  (`75_map` main "apply": the one-note quirk); slip roads laid again for south + main (29 sides, 591 pieces);
  breakables 5,477 units. The Westway and the Eastway end at their end walls at the shore.
- **The closer layouts are NOT written:** contract `contracts\L_cities_closer.md`; its Fable subagent was stopped at
  ~17:30Z for the deadline (whatever it left is in `layouts_v4\` and `reports\L.md`, if anything: unreviewed). The
  as-built layouts are kept in `layouts_v3_as_built\` (= `layouts\`, which still holds them).
- **17:31-17:41Z, under the lock: BUILDINGS.** New builder `57_fill.lua` (written directly: the deadline; modes dry /
  apply / undo, arg = a grid's tag): Downtown's own catalogue (`build\map\city.lua`: City Building Pack + Modular Kit
  prefabs) laid by the game's `L.realBuilding` along every block's street fronts, each stood by City 2's kit (clear of
  roads, shore, each other; a Foundation where needed). Prefab weights 0.4 / 0.25 (Downtown 1 / 0.7) to keep parts
  down. `Map.MXBuildings.FillJ` (JACKPOT CITY): 159 buildings; `Map.MXBuildings.FillC` (CORAL KEY, where it stands
  today: not moved): 366 buildings; 39,207 parts built before 6 were removed (they stood into a sidewalk). `80_ridewalls`
  knows both folders (before: `pre\before_fill\`): every one tagged with faces, RideWall tags 923. Checked: 0 parts
  unanchored, 0 CanTouch, 0 floating or sunk, 0 touching a road deck. Within 1,024: Downtown 14,315 parts / 205
  lights; the Strip's middle 6,413 / 76; Coral Key's middle 12,591 / 155 (west 9,270, east 8,662). Workspace 94,880
  parts / 205,183 instances. Still (the session's look): `stills\jackpot_strip_filled.jpg`. Not driven.
- The towns were NOT filled (their blocks are for houses: the catalogue's city blocks came out as 97 mostly-prefab
  buildings on the north town; the west and east towns' grids are in the other axis and the builder read them as one
  street). The sample block was removed earlier.
- `verify_all` 17:41Z: 292 of 294 same; the 2 that differ are another session's (Shared/DoorConfig,
  Controllers/DoorController: disk newer than Studio).

## ROADSIDE TREES ALONG THE MAINLAND'S HIGHWAYS (2026-11-21 17:36-17:39Z, under the lock)
The user, asked "Add roadside trees along the new highways before you test?": "Add trees now". New builder
`58_roadside.lua` (written directly: the deadline; dry / apply / undo; region by `_G.MX_REGION`): the game's own fall
trees (`L.fallTree`, Tree1 / Tree3, palms on sand) in groves beside every ground-level highway of the layout, 34 ..
125 off the deck's edge, off the shore, out of the cities' and towns' boxes, off the rail line, no shadows.
`Map.MXLand.Roadsidemain`: 1,600 planted (3,705 parts); 57 removed after a check found them within 8 studs of a
road part the layout does not know (43 at a mainland deck, 9 at Halo City's, 5 at old roads / a slip lane): 1,543
stand, none unanchored, none floating or sunk (worst 1.4). `build\map\breakables.lua` after: 7,077 units (Tree
4,863): every one of them is crashable. Workspace 97,195 parts / 207,284 instances. Still (the session's look):
`stills\mesa_road_roadside_trees.jpg`. Not driven. The west and east regions get theirs when they are rebuilt.

## ROAD BLOCKS ON THE WESTWAY AND THE EASTWAY (2026-11-21 17:43-17:46Z, under the lock)
The user, asked "Block off the two highways that end at a wall before you publish?": "Yes, block them".
`Map.MXLand.RoadBlocks`: two copies of the highways' own end wall (2 x 4.2 x 70 concrete, attribute Road), across the
deck: the WESTWAY at (-2040, -110), 340 past its fork off the Coast highway, inside its no-traffic first piece
(WestwayStub0, 450 long), so no AI car meets it; the EASTWAY at (11270, 576), 320 past the Halo Spur's junction (the
Eastway must stay open to there: it carries the roads to Halo City, the east town and the Halo Bridge).
For the Eastway's block the road data was changed by hand, two lines in `Shared/RoadNetwork`'s `-- MX MAIN` block
(marked `-- MX ROADBLOCK 2026-11-21`): chain "Eastway" now ends at MXEW_17 (11148, 576) and "EastwayStub1" (no AI
traffic) runs MXEW_17 .. MXEW_31. Proven before the write: the module loads, 1,910 edges, every edge the same two
nodes in the same place, 13 edges now of EastwayStub1. Planner after: 1,743 cars, 66 routes, 0 dropped (the Eastway
29 cars on 8,096 studs, was 50). 152,788 -> 152,955 bytes, read back, `verify_all` 294 / 294. Before:
`backups\2026-11-21-map-expansion-stage1\pre_roadblocks\`. **The mainland's `60_world` "net" lays the old two lines
again (the block is generated from the layout): after it, either the block is taken out or the two lines are edited
again; the approved fourth layout ends the Eastway at (11900, 576) anyway.** The Westway's 55 AI cars still shuttle
west of its block, where only a player who drives round it sees them. A car can drive round either block over the
open ground or fly over it: they mark the road as closed, they do not seal it. Undo: delete the folder and push the
backup's RoadNetwork (or the waypoint "Before MX road blocks").

## STYLES PER CITY, HOUSES, FARM, WINDMILLS, STUNT SPOTS, BOOSTS; A BAD ASSET REFUSED (2026-11-21 17:52-18:1xZ, under the lock)
The user, in this session, word for word, as they looked: "the cities arent good -> they look the exact same copies of
each other, with just a bunch of space between each city now with nothing to show"; "make the glow look less \"ai\" like
this means make the glow have different bloom settings to look more smooth"; "make sure you dont add potential harmful
scripts but add a farm \"7854363911', ill keep providing you assets"; "add windmills \"2000947800\" make them spin";
"did you add the stores + banks in each city?"; "are you adding the quests, and everything else we needed too for each
city?"; "see south philly urban roleplay map ,use buildings layouts from this"; "new hampshire build open also has good
builds -> make sure its overall in same style - new hampshire game though is so laggy i think its because of the many
trees, also cities are so far apart"; "what about the open space, what about the loops, and the fun things , and
jumps we said we were going to add, why so empty near roads"; "and the boosts too, use what we have, and make new
unique assets too"; "make sure to be careful of scripts but winter zone use \"87936946028361\""; "not sure if you put
clouds in the floating city yet \"71885479\""; earlier: "use assets in \"103067503889697\"".
- **`57_fill.lua` has a STYLE per grid:** `beach` (tag C, Coral Key: low-rise, pastel walls, white trims, green palms
  on the kerbs: 483 buildings, 678 palms), `strip` (tag J, Jackpot City: big blocks, dark walls, a thin soft neon ring
  round each roof and a neon sign slab on the tall ones, palms: 134 buildings, 282 palms), `town` (TN / TE / TW: small
  buildings in warm colours + up to 14 HOUSES each, kerb trees: 89 / 96 / 96). Walls are recoloured by part name
  ("wall", "trim" / "divider" / "cap"): the pack's and the kit's parts are plain coloured meshes. The neon was first a
  full slab (it lit the whole roof from the air) and too hard: now four 0.8 strips, colour softened, Transparency 0.3.
  **The game's bloom was NOT changed** (`DayNightConfig` looks: the user tuned them over many rounds): told the user.
- **THE HOUSE:** from the user's reference file "New Hampshire.rbxl" (its one house design 1SG_House1, 540 parts, 0
  scripts), exported through `kit_intake\nh_house.rbxm`, furniture / lights / seats out: `ServerStorage.MXKit.House`
  (268 parts), laid at x0.8 by `57_fill` in the towns. The two reference files are far too heavy to take whole (South
  Philly 303,583 parts, 226,642 decals, 6,253 scripts; New Hampshire 473,724 parts, 33,110 tree models, 6,215 lights):
  taken from them = the house, and the idea of tight rows of buildings. Nothing else of them is in the place.
- **Creator Store assets (inserted by `mcp__Roblox_Studio__insert_asset` into `ServerStorage.MXKitIntake`, every script
  read, then destroyed):** the windmill 2000947800 (1 script: a turn loop) -> `MXKit.Windmill`, 13 stand in
  `Map.MXLand.Windmills` (7 east of the Halo Spur's junction, 6 north of the Mesa Road), rotor = its own Model tagged
  MXSpin, turned by each client: new `Controllers/SpinController` (pushed 18:0xZ, 2,541 bytes); the farm 7854363911 (1
  script: a comment; 4,514 parts, ~1 M triangles) -> `Map.MXLand.Farm` at (6500, -4000) beside the Mesa Road with its
  pumpkin patch (2,467 pieces), 6 SpawnLocations, sky, sound, lights and barrier parts out: 3,240 parts; the cloud
  71885479 (no script) -> `MXKit.Cloud`, for the sky city (not built). **REFUSED AND DELETED: 87936946028361** ("Ohio
  House City Sand Town ...", by a deleted group; its page says "No scripts"): 8 scripts hidden four times inside
  meshes: a server `Runtime` and a 35 KB LocalScript `ScreenBuilder` ("overlay window ... procedure page and code
  sample"), 4.18 M triangles, not a winter set at all. Nothing of it is left (checked by name over the whole place).
  **NOT LOADED: 103067503889697** ("Massive Low Poly City Kit", paid, $3.99): the account does not own it.
- **`59_fun.lua` (new; dry / apply / undo):** 16 copies of the game's own stunt pieces beside the mainland's open
  highways (3 loops, 2 plaza loops, 3 ramp sets, 2 half pipes, 2 wall-ride tunnels, 2 bowls, the beach and industrial
  stunt lines; 2,012 parts; their Stick / Ramp tags came with them) and 40 ground boost pads (the game's `RaceBoost`
  pad) on the decks, one a direction every 1,500 studs: `Map.MXLand.Funmain`. The jump lane found no level spot.
- Numbers after: Workspace 124,297 parts / 240,235 instances; 0 scripts inside `Map.MXLand`, `Map.MXBuildings`,
  `ServerStorage.MXKit`; the last full pass (ride walls, breakables, per-city weights) ran before the stunt spots.
- **Answered to the user, plainly:** no stores, banks or quests in the new cities yet; the sky city is not built.

## THE LOOSE STUNT PIECES ARE OUT AGAIN (2026-11-21 18:09-18:10Z, under the lock)
The user, minutes after `59_fun.lua` ran: "you have some random loop randomly placed not incorporated in the road,
randomly in the huge gap". Right: a stunt piece set down on open ground beside a highway is cut off from it by the
highway's barriers and reads as random. All 16 pieces deleted from `Map.MXLand.Funmain` (waypoints "Before taking the
loose stunt pieces out" / "... out"); its 40 boost pads stay (they lie on the decks). **`59_fun.lua` "apply" must not
be run again as it is: the rule for any stunt on the new land is that it is PART OF A ROAD: a gap in the barrier, a
paved lane off the highway into it and back on (as the old map's loop entries: `Map.CityStunts`, tags
`...LoopEntry...`), or it stands inside a city on a street.** To be built that way by its own contract. The CLAUDE.md
line written a minute before still says 16 stunt pieces: they are gone; the pads are there.

## STUNT BAYS AND ROADSIDE STOPS BUILT INTO THE HIGHWAYS; FOUR SUBAGENTS STARTED (2026-11-21 18:12-18:2xZ)
The user, word for word: "Road stunts first"; "add things like side walls to drive off too, be more unqieu then just
adding what we already have"; "fill the empty space across the entire mapp too either sections with buildings on the
sides, or other roads/sideroads, or other places and activities where the players can go"; "make sure to add the
quests, and banks/stores in each city ive said it many times"; "did you look at urban role play and new hampshire to
import assets from there into this game in similar structure to the urban role play map in specific and the city
style of new hampshire?" (answered honestly: looked at both, took only the New Hampshire house; now being done).
- **`61_stuntbays.lua` (new; dry / apply / undo), built 18:13Z: `Map.MXLand.StuntBaysmain`, 8 bays** on straight
  stretches of the mainland's open highways: the barrier opened (30 pieces kept in `MXRemoved.StuntBaysmain`), a paved
  apron beside the deck with stepped tapers and an outer barrier, a boost pad, then a copy of a game stunt in the line
  of travel: 2 loops (Mesa Road, Halo Bridge North), 2 half pipes, 2 wall-ride tunnels, 2 kicker + landing jumps. 768
  parts. Checked: deck-to-apron step 0.03 at all 8, no highway barrier left across any, their Stick / Ramp tags came.
- **`63_stops.lua` (made by `tools\make_stops.py` from 61; dry / apply / undo), built 18:17Z: `Map.MXLand.Stopsmain`,
  6 roadside stops** (Halo Spur, Eastway x 2, Mesa Road x 3): the same road work 170 deep, 4-5 small buildings and
  houses along the far side, a boost pad on the way out; 3,488 parts. The ground under each is levelled by
  `Terrain:FillBlock` (Ground to 7 under the deck's top, Air from 6 under it up: smooth terrain swelled over the slab
  at the first try); NOT recorded for undo. A ray check after still found terrain at or over the lot at 78 of 378
  points over the six: not looked into (the one stop looked at in a still is clean).
- Workspace 125,900 parts / 243,152 instances. Stills: `stills\stunt_bay_jump_mesa_road.jpg`,
  `stills\roadside_stop_eastway.jpg`. Nothing driven.
- **Subagents running (Fable, high effort), files only unless said:** contract `N_road_stunts_unique.md` (NEW stunt
  pieces: side walls to drive up and off, an over-the-road piece, a jump with rings ... -> `62_roadstunts.lua`,
  `reports\N.md`); `M_quests_new_cities.md` (4 quests + 2 people each for Jackpot City and Coral Key ->
  `66_quests_mx.lua`, `reports\M.md`); `P_reference_buildings.md` (reads ONLY the two reference Studio windows,
  South Philly and New Hampshire: building exteriors stripped and exported to `kit_intake\refs\` with
  `catalogue.json` and `layout_notes.md`; `reports\P.md`); `L_cities_closer.md` (resumed 17:46Z: `layouts_v4\`,
  `reports\L.md`). A new process cannot resume them: read each report's STATE and restart from the files.
- **Banks and stores:** asked of the bank's owner through the coordinator (18:2xZ) with two cleared-on-request lots:
  Jackpot City (287, -5626) 134 x 134 facing east (`FillJ.J_025`), Coral Key (8129, 7737) 61 x 83 facing north
  (`FillC.C_231`; the island moves later).

## THE USER'S CITY KIT LOADS NOW; 70 OF ITS TOWERS STAND IN JACKPOT CITY (2026-11-21 18:23-18:3xZ)
The user: "you used referenced low poly kit too?" (the kit of "use assets in "103067503889697"", refused at 17:5xZ
as paid and not owned). Tried again: it loaded (`ServerStorage.MXKitIntake.Intake_LowPolyCityKit`, 9,359 instances,
0 scripts of any kind; Creator Store "Massive Low Poly City Kit (Skyscrapers & Suburbs)" by Estonian_Developer).
- **What it is:** a city-builder's set of 4 .. 24 stud tiles; each building ONE MeshPart (Box collision) on an unseen
  tile part, 432 meshes, most sharing one texture 123851167600540. Mesh names (SC_Bld, SPW_Urban, SPB) read like a
  commercial low poly city pack re-uploaded: **licence not confirmed, told the user.** 4,828 of its parts are flags.
- **Its texture mapping is wrong on many pieces:** rainbow bands over roofs and walls (houses, shops, the mall: the
  `CityBuildings2_*` and `*Fixes_*` families throughout; the tower families `CityBuildings_SC_Bld_<nn>` and
  `CityBuildings_SPW_Urban_Bldg_<nn>` mostly at roof edges, a few over a whole face). Stills at x12:
  `stills\lowpoly_kit_towers_x12.jpg`, `lowpoly_kit_houses_x12.jpg`, `lowpoly_kit_contact_sheet_1.jpg` (the first 20
  of the 97 tower prototypes, alphabetical).
- **`64_lowpoly.lua` (new, written directly; dry / apply / undo, arg = a grid's tag):** the 97 tower / block
  prototypes of the two families (`ServerStorage.MXKit.LowPoly`, one MeshPart each) scaled x8 .. x14 onto spots of
  the grid's box that hold nothing (no part from 4 over the ground up, no road within half the footprint + 10, level
  ground, 14 apart). **Built: `Map.MXBuildings.LowPolyJ` = 70 towers in Jackpot City (70 parts; mean height 136,
  tallest 430; 12 of the white "Bright" variants); 0 overlap anything, all anchored. Workspace 125,970 parts.**
  Still: `stills\jackpot_with_lowpoly_towers.jpg`. NOT tagged RideWall (their walls cannot be ridden; the box is
  solid, the roof is the box's flat top, so a stepped tower's roof is higher than it looks). Not in Coral Key (it
  moves). Undo: `C.run("64_lowpoly.lua", "undo", "J")`.
- **Open with the user:** keep them as textured, recolour them flat (texture off, one glass colour each), or take
  them out.

## THE CITY KIT IS OUT AGAIN (2026-11-21 18:30Z)
The user, seeing the three stills: "a lot of these houses and buildings almost all look really weird dont use them". Under the lock: `64_lowpoly.lua` "undo" "J"
(`Map.MXBuildings.LowPolyJ` gone), `ServerStorage.MXKit.LowPoly` and `ServerStorage.MXKitIntake.Intake_LowPolyCityKit`
deleted; 0 parts with the kit's texture left anywhere in the place; Workspace 125,900 parts. The kit is not to be
used. What the user has now refused twice: buildings whose textures look wrong. A building source is shown to them
in a still BEFORE anything of it is placed in a city.

## CORAL KEY CLOSER; THE SHIP DEADLINE (2026-11-21 18:36-18:5xZ)
CORAL KEY IS REBUILT CLOSER (18:36-18:5xZ, one lock take; layouts by a Fable subagent, contract `contracts\L_cities_closer.md`, report `reports\L.md`; the user had approved the picture, then at ~18:40Z: "we only have 10 minutes to ship, make sure its shippable ... then let the car instance run"): the island, its ring road, grid and both sea bridges moved by (-800, 0, -1600) (the Coast Bridge 4,258 studs = about 36 s at the stock 120 studs/s, was 50 s; the Halo Bridge 3,414). Done with the builders' own undo / apply: `57_fill` C, sidewalks, signals, slip roads, `40_roads`, `20_terrain` (2,319 tiles) out and in again from `layouts\south.lua` = `layouts_v4\south.lua`; `60_world` "net" + "slip" (RoadNetwork 151,407 bytes, 205 new nodes, 84 chains, 18 sides; the mainland's road-block line kept); slip roads laid again (29 sides); `75_map` south + main (MapData 56,641 bytes); lights 76 poles at 19 junctions, 8 stop signs, 180 sidewalk parts; `FillC` 483 buildings (13 that stood into a sidewalk removed); the coordinator's two Coral Key quest people moved with it in `Shared/Missions/Places` (`spot_coral_north` (7426, 6208), `spot_coral_east` (7783, 6083): each stands on a sidewalk at 0.80, a road ahead); roadside trees planted again (1,600, 291 removed on roads, bays, stops), the 6 roadside stops built again; breakables 7,952 units; ride walls 1,296 tags; the planner 1,682 cars, 67 tours, 0 dropped. Workspace 125,756 parts / 242,699 instances. THE MAINLAND'S TRIM, NEON HARBOR AND SUMMIT CITY ARE NOT BUILT: `layouts\main.lua` is the AS-BUILT third layout again (the fourth is `layouts_v4\main.lua`), `layouts\west.lua` / `east.lua` are the fourth's and unbuilt; the Westway and Eastway stay closed by `Map.MXLand.RoadBlocks`. `verify_all` was cut short by HttpService's request limit: the five changed scripts' sizes equal disk; it listed the bank session's six scripts as differing (its own unpushed work). The bank lot offered in Coral Key is now centre (7329, 6137). Nothing driven.

## THE MAINLAND IS TRIMMED, ITS TWO HIGHWAYS OPEN AGAIN; THE WEST HAS ONLY ITS GROUND (2026-11-21 18:47-19:0xZ)
One lock take, released for the user to publish ("ok are we good to publish? its been 10 minutes"). From reports/L.md:
- Mainland (layouts/main.lua = layouts_v4/main.lua now): 20_terrain "reshape" 534 tiles (sea 0, all shaped); the four
  chains Westway, WestwayStub1, Eastway, EastwayStub1 laid again (ends (-7950, 0) and (11900, 576), an end wall at
  each); 60_world "net" (RoadNetwork 150,420 bytes, 228 nodes, 74 chains; the road-block line gone) + "slip" (11);
  Map.MXLand.RoadBlocks deleted; slip roads laid again (29 sides); 75_map main (MapData 57,234 bytes, read back).
- 58_roadside again (1,600 planted, 196 removed on roads / bays), 63_stops again: ELEVEN stops now (the Westway is
  open: 3 on it, Eastway 3, Mesa Road 3 or 4, Halo Spur 1); breakables 7,836 units; ride walls run; the planner on
  the pushed data: 1,677 cars, 67 tours, 0 dropped, 0 forced turns. Workspace 128,442 parts.
- WEST: only 20_terrain "apply" (1,855 tiles) and "reshape" (155) ran: the west land is bare ground across 1,600 of
  sea from the Westway's end, behind the mainland's border, no road to it. NEXT there: reports/L.md step D from
  10_clear on (the end wall MXMain.WestwayStub1.EndWall), then E. Undo of the ground: 20_terrain "undo" for west
  and `_G.MX_RESHAPE = "sea"` + "reshape".
- Agents finished meanwhile, NOT reviewed, NOT run: contract M (66_quests_mx.lua, reports/M.md: six more quests in
  blocks MX QUESTS 2), contract P (27 building shells in kit_intake/refs/, reports/P.md: no stripped model was ever
  looked at; South Philly holds backdoor scripts in its originals, none in the shells by count). N still running.

## NEON HARBOR STANDS (CLOSER); TWO BUILDERS REVIEWED AND WAITING (2026-11-21 18:54-19:1xZ)
- **West built under one lock take (18:54Z on), from reports/L.md step D:** 10_clear (the Westway's end wall to
  MXRemoved.WestBeds), 40_roads (295 segments, 116 chains), 60_world "net" (RoadNetwork 180,669 bytes, read back to
  src) + "slip" (18), slip roads (47 sides, 954 lane pieces), 70_border (14 of the mainland's pieces to WestBounds),
  60_world "traffic" (ChaseConfig MaxCars 2000 -> 2600: IN STUDIO ONLY, src still says 2000), lights 104 poles at 27
  junctions + 20 stop signs, 290 sidewalk parts, 75_map west (MapData 66,189 bytes, NOT read back), 57_fill "NH"
  with a NEW style "harbor" (57_fill.lua: cold dark walls, cold neon, pack buildings at 0.5 .. 0.74, few prefabs:
  the first tries came to 127,000 and 104,000 parts; as built 405 buildings, about 26,800 parts; 2 into a sidewalk
  and 45 palms on the diagonal avenue removed: 403 buildings, 542 palms), 58_roadside west (764 trees). A style
  "summit" for the east grids is written in 57_fill.lua, not run. The planner on the pushed data: 2,171 cars, 76
  tours, 0 dropped.
- **The user stopped the session there ("STOP FATAL ISSUE", "we need to publish again!", then: "Not the map").** NOT
  RUN for the west: breakables, 80_ridewalls, 90_check, terrain_over_roads, 94_map_check, verify_all, the read-backs of
  ChaseConfig / MapData / MinimapPOI / MapRoadNames, the part count within 1,024 of Neon Harbor's middle. No Studio
  write until the user says their publish is done; the bank session held the lock from 18:57Z (bank v8a).
- **66_quests_mx.lua (contract M) read line by line: sound.** Run it only after the bank session's push (it edits
  Missions/Config in Studio): "dry" first; the roof run may not place. It adds six quests to the two arcs that
  already hold GETAWAY back: told the user.
- **62_roadstunts.lua (contract N) read line by line: sound.** Before running: add the roadside stops' folder
  (Stops<tag>) to its `bays` list (it only knows StuntBays<tag>); run it after 61 and 63 and undo it before either
  runs again; the corkscrew sets a car down on the oncoming side and lays six flat boost pads in the lanes
  (`_G.MX_ROADSTUNTS = { ribbon = 0 }` leaves it out). Offline: 9 to 12 pieces, about 750 parts.
- **Contract P's 27 building shells (kit_intake/refs/): not looked at by anyone.** Stills for the user first.

## THE CLOSER WORLD IS WHOLE (2026-11-22 01:31-01:5xZ)
THE CLOSER WORLD IS BUILT WHOLE: THE MAINLAND TRIMMED, NEON HARBOR AND SUMMIT CITY BACK IN THEIR CLOSER PLACES WITH BUILDINGS (2026-11-21 18:47Z .. 11-22 01:5xZ, several lock takes; `reports\L.md` steps C, D, E; all four `layouts\*.lua` are the fourth layout now = `layouts_v4\`). THE USER PUBLISHED TWICE ON 11-21 (after Coral Key's move ~18:45Z, and again after ~19:00Z with Neon Harbor in but before its crash-prop pass); everything after is NOT published. MAINLAND: `20_terrain` "reshape" 534 tiles (the empty west and east ends are sea), Westway and Eastway laid again to (-7950, 0) and (11900, 576), `Map.MXLand.RoadBlocks` deleted and the road-block line gone from RoadNetwork; ELEVEN roadside stops now (3 on the Westway). WEST (Neon Harbor, ring box x -15,300 .. -10,900, z -3,600 .. 0; the Westway's sea bridge 3,643 studs; about 1 min 24 s from the old map's edge at the stock 120 studs/s): 1,855 terrain tiles + 155 reshaped, 116 chains, 18 exit / merge sides, lights 104 poles at 27 junctions, 20 stop signs, 290 sidewalk parts, `FillNH` 403 buildings in a NEW `57_fill.lua` style "harbor" (cold dark walls, cold neon; pack buildings at 0.5 .. 0.74: the first tries came to 127,000 parts), 542 palms, 764 roadside trees. EAST (Summit City, ring box x 15,000 .. 19,600, z -1,700 .. 2,100, ridge along x 17,300, snow; the Eastway's sea bridge 3,136 studs; about 1 min 40 s): 1,638 tiles + 196 reshaped, 60 chains (579 segments), 9 sides, lights 28 poles at 7 junctions, 20 stop signs, 151 sidewalk parts, `FillEW` 152 + `FillEE` 157 buildings in a NEW style "summit" (low and mid rise, pale stone and dark timber; `57_fill.lua`'s seed now takes a tag's second letter so the two flanks are not twins), 882 roadside trees; ITS KERB TREES WERE REMOVED (240 stood in the lanes: `57_fill.lua`'s kerb line is wrong for the east's grids, not fixed). SCRIPTS (read back to `src\`, packed): `Shared/RoadNetwork` 223,491 bytes (2,457 nodes, 2,740 edges, 56 slip sides, WorldBounds x -19,212 .. 24,212), `Shared/ChaseConfig` MaxCars 3000, `UI/MapData` 76,490 (NEON HARBOR, SUMMIT CITY in `UI/MinimapPOI`, the bridges' names in `UI/MapRoadNames`). CHECKS BY CODE: the planner 2,565 cars, 88 tours, 0 dropped, 0 forced turns; `90_check` road 0 off level in both regions (the only blocked car boxes: slip noses at the links' ends), every chain end reached from Downtown (the farthest 22,444 studs = 187 s at 120), the border closed round the whole world (gap 0); terrain over a road: the same 39 points on 3 old roads as before; breakables 11,294 units; ride walls 1,981 buildings (`80_ridewalls.lua` knows FillNH / FillEW / FillEE); within 1,024 studs: Downtown 13,146 parts / 171 lights, Coral Key 10,393 / 92, Jackpot City 6,936 / 124, Neon Harbor 6,630 / 107, Summit City 5,756 / 81 and 6,142 / 84. Workspace 185,789 parts / 360,965 instances / 3,438 lights (it was 125,756 before the west and east). The bank session built `Map.Banks` (2) meanwhile and took `FillJ.J_025` / `FillC.C_231` out. NOT RUN: `94_map_check`, `verify_all`. NOT DONE: the Summit ring's tunnel tube, falling snow, banks / stores / quests in the two new cities, the Northern Causeway. Written and reviewed, not run: `62_roadstunts.lua` (seven new stunt pieces), `66_quests_mx.lua` (six more quests). Nothing driven by anyone.

## NEW STUNT PIECES AND FIVE MORE QUESTS (2026-11-22 ~01:55-02:1xZ)
SEVEN NEW ROAD STUNT PIECES AND FIVE MORE QUESTS (2026-11-22 ~01:55-02:1xZ, under the lock; builders by Fable subagents from `contracts\N_road_stunts_unique.md` / `M_quests_new_cities.md`, read line by line; reports `reports\N.md` / `M.md`; NOT published). STUNTS (the user: "add things like side walls to drive off too, be more unqieu then just adding what we already have"): `62_roadstunts.lua` (dry / apply / undo / check) built `Map.MXLand.RoadStuntsmain` = 7 pieces made from parts by code, each part of a highway (its edge barrier opened, kept in `ServerStorage.MXRemoved.RoadStuntsmain`): 2 LONG WALLS (the deck's edge curls up into a wall 30 high: North Spur (-261, -8251), Halo Spur (10948, -988)), 2 WAVE WALLS (three peaks 36 high: Westway (-3401, -279), Mesa Road (6806, -4686)), 2 KICK WALLS (the wall's end bends 12 degrees toward the road and throws the car back over its lanes: Westway (-4880, -460), Mesa Road (7567, -4544)), 1 GAP JUMP with three lit hexagon rings (Eastway (9834, 576)); 305 parts, 16 lights; tags Stick / Ramp / StuntGate / StuntRing / NightLight, no new script. Its own checks in the place: 0 pieces flagged (nothing in the lanes under 9 studs, foot steps at most 0.03, no faces in one plane, all anchored, CanTouch off); no stunt part touches a stop or bay. NO ROOM was found for the corkscrew (boost pads lie on the decks where it fits), the half tube and the glide (the ground beside the decks is not level). `APART` was lowered 900 -> 600 and the roadside stops were added to its list of bays. ORDER RULE: 61, then 62, then 63; undo 63 before 62 and 62 before 61 (a barrier piece two of them trimmed would come back twice). The 11 roadside stops were taken out and built again after it. QUESTS: `66_quests_mx.lua` "apply" with `skip = { highwire = true }` wrote blocks `-- MX QUESTS 2 BEGIN .. END` (and the order mark `--[[MX2]]`) into `Shared/Missions/Config` (66,666 bytes), `Places` (50,325), `Cast` (23,200), read back to `src\`: arc `jackpot` + NEON MILE (ACE, ten ring gates over the Strip, 85 s, $5,400) and LONG ODDS (DICE, reach the stunt bay `pipe_04` on the Mesa Road, 50 s, $6,600); arc `coral` + BEACH BALLS (KAI, balloon tokens down the boulevard, 55 s, $5,400), OVER THE TOP (a NEW person FINN, ferry captain, at (7474, 5330): reach the Halo Bridge's top, 60 s, $6,600), ISLAND RECORD (REEF, twelve gates round the ring road, 280 s, $9,000); $33,000 of first clears, the two arcs $78,000. 358 of the builder's own checks, 0 failed (every person on a sidewalk, every gate / ball over a road deck, rows as Rules pays them, nothing outside its blocks changed). LEFT OUT: the roof run HIGH WIRE and its person LUX: of 121 roof-to-roof hops over Jackpot City none passed the game's own reach rules. Two fixes by the planning session: the builder's test copy is of the whole `Shared` folder (in edit mode a plain require of the standing `Shared.BankHeist` hands back the copy cached before the bank session's last push), and Coral Key's offset is written (-800, -1600) ("auto" read (-831, -1631)). These five lengthen the two arcs that hold THE BOSS's GETAWAY back (ten quests there now). Undo: `66_quests_mx.lua` "undo" BEFORE the coordinator's `MX QUESTS` block is ever taken out. Nothing played; no stills (Studio's viewport would not draw).

## AFTER THE CLOSER WORLD (2026-11-22 ~02:2xZ)
- The user: "you can offset some workload onto the second instance account open for claude"; brief written for it:
  prompts/second-instance-reference-buildings.md (the 27 shells: stills for the user in a spare baseplate place, then
  a row builder 68_rows.lua; files only for the main game); the user: "Yes, I'll paste it". Its report: reports/Q.md.
- 94_map_check west + east: clean but for its known formula line (a highway's fill 0.66 px on a phone at the
  whole-world zoom: it does not know the least width). The maps draw NO building footprints in Neon Harbor and
  Summit City (their layouts set no W.Map.buildings; Coral Key's 415 are drawn): open.
- Contract R (contracts/R_quests_neon_summit.md) started on a Fable subagent at high effort: 67_quests_cities.lua
  (blocks MX QUESTS 3; arcs neon / summit; 2 people + 4 quests a city), report reports/R.md. Files only.
- OPEN, mine: 57_fill.lua's kerb line for the east grids (trees stood in the lanes: 240 removed); level ground
  beside decks so the half tube / glide find room; the corkscrew (the user has not said whether they want it: it
  sets a car down on the oncoming side); banks / stores in the two new cities are the bank session's.

## THE KICK WALLS ARE THE PLAIN SIDE WALL NOW (2026-11-22 02:57-03:0xZ, the COORDINATOR, under the lock, in place)
- The user, their Studio camera on `Map.MXLand.RoadStuntsmain.kickwall_2`: "why is this ramp cut off fix that" (bands 4..6 ending
  on a slant before the lip, the hollow under it; still `stills\kickwall_2_cut_as_the_user_saw_it.jpg`). The relay to this
  session came back undelivered, so the coordinator did it. A first try (an infill under the lip, `tools\kickwall_fill.lua`)
  was taken out again on the user's "why did you fill it like that we already had a side wall bujilt just use that".
- Now: both kick walls are the long wall's side wall over their whole length E = 334 (nine bands (i - 1) F .. E - (i - 1) F
  with the slanted ends, the backing under all of it, one top rail nF .. E - nF), made in place by `tools\kickwall_plain.lua`
  (dry / apply / undo): the 15 lip parts and 3 old band ends of each are in `ServerStorage.MXRemoved.KickwallPlain`, changed
  parts carry KWSize / KWCFrame, new ends KWPlain, the kick's GuideAxis is off (kept in KWGuide). Part census = longwall_1's
  but for one rail in place of two. Still after: `stills\kickwall_2_plain_side_wall_after.jpg`.
- `62_roadstunts.lua`: `kickwall`'s build is `sideWall(B, B.fr, KICK_E)`; `kickWall` is no longer called. A rebuild by 62
  gives the same shape (its apron is 12 studs shorter than the standing one: the kick's `wallEnds` tail was kept in place).
- NOT run: 62's own "check" on the changed pieces, breakables, ride walls. Not driven.

## AFTER A RESTART (2026-11-22 05:37-05:5xZ)
- The session was restarted about three hours after 02:2xZ. The Fable subagent on contract R had written nothing; the
  second instance has written nothing yet either (no reports/Q.md, no kit_intake/refs/review/).
- **The user: "use opus to deploy code now".** Contract R started again on an Opus subagent (high effort). Memory
  note updated (the latest word on the subagents' model wins).
- **The main Studio window is `instance:c4r-f2c` now** (Studio was reopened twice since xs7-ckp: z0g-kwh, then
  c4r-f2c; the place's name reads "Tesla Roadster Chase"; same PlaceId 122379697375766). The Roblox_Studio MCP's
  studio id must be read again with list_roblox_studios before its next use. `_G.MX_*` helpers are gone with the
  old process. The read-back receiver (port 58763) was down: started again (tools/receiver.py stage_readback).
- **The coordinator changed the two kick walls at 02:57-03:52Z on the user's word** ("why is this ramp cut off fix
  that", then of a first fix: "why did you fill it like that we already had a side wall bujilt just use that"):
  both are the long wall's plain side wall over their whole 334 studs now (tools/kickwall_plain.lua; the lip parts
  in ServerStorage.MXRemoved.KickwallPlain), and 62_roadstunts.lua's `kickwall` builds `sideWall(B, B.fr, KICK_E)`.
  THE USER'S RULE FROM IT: where a part of the map looks wrong they want the thing the game already has, not a new
  shape. 62's own "check" run here at 05:5xZ: 7 pieces, 281 parts, 14 lights, 0 pieces to look at.
- **57_fill.lua has `TAKEN`** (lots other sessions build on: the two banks' footprints; the bank session asked for
  it in its note bank-lots-for-map-session.md). The bank session moved FillJ.J_025 and FillC.C_231 to
  ServerStorage.MXRemoved.BankLots itself. It wants store lots next: 34 wide x 30 deep on a side street, 2 in
  Jackpot City, 1 in Coral Key (position, facing, ground height): NOT GIVEN YET.
- Decided not to do unasked: drawing the new cities' building footprints on the maps (south's W.Map.buildings takes
  every C2Rect model under Map.MXBuildings: a re-run of south's 75_map would add about 1,500 rects = frames on every
  phone's world map).

## QUESTS FOR NEON HARBOR AND SUMMIT CITY (2026-11-22 05:58-06:0xZ)
QUESTS FOR NEON HARBOR AND SUMMIT CITY: FOUR NEW PEOPLE, EIGHT QUESTS (2026-11-22 05:58-06:0xZ, window `instance:c4r-f2c`, under the lock; builder by an OPUS subagent at high effort from `contracts\R_quests_neon_summit.md`, read by the planning session; report `reports\R.md`; NOT published; the user that hour: "use opus to deploy code now"). `67_quests_cities.lua` (dry / apply / undo / check, modelled on 66) wrote blocks `-- MX QUESTS 3 BEGIN .. END` and the order mark `--[[MX3]]` (before GETAWAY) into `Shared/Missions/Config` (76,157 bytes), `Places` (56,412), `Cast` (25,033), read back to `src\` (before: `backups\2026-11-21-map-expansion-stage1\pre_quests3\`); the `MX QUESTS`, `MX QUESTS 2` and the bank session's `ROBBERY PLACES` blocks untouched. NEON HARBOR, arc `neon` ($27,900): NIKO, crane operator, (-11196, -1060) on avenue 8's sidewalk by the docks; OPAL, night-market cook, (-13345, -1950) on the park's west edge; CARGO SPILL (NIKO, tokens along the three dock roads, 200 s, $6,000), MARKET RUN (NIKO -> OPAL, 75 s, $5,400), BROADWAY (OPAL, a ring gate over each stretch of the diagonal avenue, 165 s, $7,500), LIGHTS OUT (OPAL, escape 150 s, police stage 2 .. 4 a stage every 45 s, $9,000). SUMMIT CITY, arc `summit` ($33,000): BRAM, ski patrol, (15784, 400) on the west flank; ELKE, hut keeper, (18424, -400) at the switchback's foot; HIGH PASS (BRAM, reach the crest road at (17300, 90, -326), 55 s, $5,400), HAIRPINS (ELKE, ring gates up the switchback, 70 s, $6,600), SNOWDRIFT (ELKE, tokens along the ring road's cutting, 100 s, $6,000), LONG HAUL (BRAM -> NIKO in Neon Harbor, 27,019 studs straight, no clock, $15,000). Both arcs are open from the start. The builder's own checks in the place: 656, 0 failed (each person on a sidewalk at 0.80 with a road 6 ahead and nothing in their box; every gate / token / zone over a road deck; rows as Rules pays and unlocks them; no clock over 38 studs/s in straight lines; the bank block byte for byte unchanged). One change by the planning session: the switchback's gates stand LEVEL (the builder leaned them with the deck; every ring the game has is level). The 18 new-city quests pay $138,900 in first clears; repeating them all as often as the 10-minute rule allows is $208,350 an hour at most (not reachable: the drives are long). FOUR ARCS now hold THE BOSS's GETAWAY back (jackpot, coral, neon, summit: 18 quests). Studio = disk 295 / 295. NOT played: the four people's looks, every clock at real driving speed, police routing in Neon Harbor for LIGHTS OUT, turning round at the dock roads' dead ends. A tunnel tube in the cutting would fail SNOWDRIFT's "nothing over the road" check: run its "check" after any tunnel work. Undo: `67_quests_cities.lua` "undo". ALSO (files only): `57_fill.lua` `TAKEN` = the lots other sessions build on (two banks, three store lots offered to the bank session: `FillJ.J_100`, `FillJ.J_069`, `FillC.C_273`, its note `store-lots-from-map-session.md` in the group's notes).

## TWO OPUS SUBAGENTS; LOTS FOR THE BANK SESSION (2026-11-22 ~06:1x-06:2xZ)
- The user again: "use opus agents to deploy". Two Opus subagents (high effort), files only:
  contract S (contracts/S_roadstunts_more_room.md): 62_roadstunts.lua finds room on every region's highways (a
  junction closes only its own side; ring roads count for one-sided pieces on their outer side; near-level ground is
  levelled and recorded for undo; the corkscrew's want = 0), report reports/S.md. Why: a dry run of 62 on south, west
  and east placed NOTHING (the 400-from-a-junction rule on ring roads; snow hills in the east).
  contract T (contracts/T_fill_kerb_trees.md): 57_fill.lua's kerb trees on the kerb in every grid (Summit City's 240
  stood in the lanes, Neon Harbor's 45 on the diagonal), a pine or nothing in snow, modes "trees" / "dry-trees";
  report reports/T.md.
- Lots measured and written for the bank session (its notes folder, store-lots-from-map-session.md): Neon Harbor
  bank NH_166, stores NH_208 and NH_256; Summit City bank EW_033, stores EW_044 and EE_045.
  **TO ADD to 57_fill.lua's TAKEN once contract T's agent has finished (it is editing that file):**
  NH = { { -13860, -13741, -1658, -1559 }, { -13054, -12972, -2484, -2428 }, { -12795, -12706, -1172, -1083 } },
  EW = { { 15578, 15645, 64, 154 }, { 15356, 15419, 491, 554 } }, EE = { { 18436, 18502, 476, 542 } }.

## EIGHTEEN STUNT PIECES ACROSS THREE REGIONS (2026-11-22 07:45-08:0xZ, one lock take; Studio instance:c4r-f2c)
Contract S (an OPUS subagent, high effort; report reports/S.md; every changed line read): 62_roadstunts.lua now lets a
junction close only its own side of a highway, takes the cities' ring roads for one-sided pieces on their outer side,
levels near-level ground beside a deck (Terrain:CopyRegion boxes kept in ServerStorage.MXRemoved.RoadStunts<tag>,
pasted back by "undo"), and has the corkscrew's want = 0. The planning session's own change after reading: LEVEL =
{ spread 10, over 6, under 6, to 2.4, clear 1.6 } (the agent's stops-like "7 under the deck" left 5 studs of air under
a wall's backing; smaller earthworks than a stop's).
- **Mainland (63 stops undone first, built again after: FIVE stops now, the pieces took their stretches):** "apply"
  took the 7 old pieces down and built `Map.MXLand.RoadStuntsmain` = 12: 2 long walls, 2 wave walls, 2 "kick walls"
  (= the plain side wall, the coordinator's change), 2 gap jumps, 2 half tubes, 2 glides; 568 parts, 30 lights; 142
  boxes of terrain copied before levelling (cuts up to 1.8, fills up to 1.6); 41 barrier pieces opened.
  ServerStorage.MXRemoved.KickwallPlain's parts belong to pieces that are gone: never run kickwall_plain "undo".
- **South:** `RoadStuntssouth` = 4 on the Coral Loop's outer side (2 long walls, 1 wave, 1 kick wall; run with
  `_G.MX_ROADSTUNTS = { kickwall = 1 }`: five walls in a row on one side read as too much), 162 parts, 9 lights.
- **West:** `RoadStuntswest` = 2 on Neon Harbor's ring (a long wall on its south side, a wave on its north), 86 parts.
- **East:** none (with these levelling limits; the agent's stand-in found one that cut 17.9 into the ridge).
- Checks in the place: 0 pieces flagged in all three (nothing in the lanes under 9 studs, foot steps at most 0.03, no
  faces in one plane, no terrain at or over a road within 40, all anchored, CanTouch off); no stunt part touches a
  stop or bay; terrain_over_roads: the same 39 points on 3 old roads; breakables 10,874 units; 66's "check" 362 / 0 and
  67's 652 / 0 after it. Workspace 182,107 parts. No script changed (Studio = disk as at 06:0xZ). Nothing driven.
- ORDER RULE stands: 61, 62, 63; undo 63 before 62, 62 before 61.

## SUMMIT CITY'S KERB PINES; THE KERB-TREE FIX (2026-11-22 ~08:1xZ)
SUMMIT CITY HAS KERB PINES; THE FILL BUILDER'S KERB TREES ARE PLANNED ON THE SIDEWALKS (2026-11-22 ~08:1xZ, window `instance:c4r-f2c`, under the lock; code by an OPUS subagent at high effort from `contracts\T_fill_kerb_trees.md`, read; report `reports\T.md`; NOT published). WHAT THE AGENT FOUND: the 240 trees removed from Summit City on 11-22 did NOT stand in the lanes (each stood on a sidewalk 4 studs from the road's edge; the road check's "7 across" is where it puts its car box): a Tree1's trunk mesh carries solid branches up to 17 studs out, which reached over the lanes. The three towns' kerb trees are planted the same way (not checked, not changed). `57_fill.lua` now: kerb trees planned on the sidewalk strips themselves (a copy of `50_sidewalks.lua`'s strip logic: keep the two in step), 6.5 in from the deck's edge, none at a crossing's corner, across the diagonal avenue, on a `TAKEN` lot or within 6 of a deck; at planting each stands on the `Sidewalk` part a ray finds and is dropped if a road part is within 6, something stands there, or its solid parts reach over its street's lanes at a car's height (125 rays at the tree, tried at four turns); the "summit" style plants the game's pines (`ServerStorage.MapProps.NorthPole.Pine1` / `Pine2`) or nothing; new modes "trees" / "dry-trees" replant only a grid's kerb trees; the building plan of every grid is unchanged (proved offline). The planning session's own changes: a pine's scale 0.3 .. 0.42 (the prototypes stand 95 and 109 tall); `TAKEN` + the lots offered to the bank session in Neon Harbor (NH_166 bank, NH_208, NH_256) and Summit City (EW_033 bank, EW_044, EE_045); `build\map\breakables.lua` `TREES` + `Pine1`, `Pine2` (before: `backups\2026-11-21-map-expansion-stage1\pre_pines\`). BUILT: `Map.MXLand.PalmsEW` and `PalmsEE` = 164 pines each (29 .. 49 tall, 2 parts each), none dropped at planting; all 328 tagged Breakable (breakables 11,202 units); the east's road check: the only blocked car boxes are slip noses. NOT replanted: Neon Harbor's palms (542 stand; the new plan would be 816) and every other grid. Not seen, not driven.

## CLOUD NINE, THE SKY CITY: THE PLAN APPROVED, TWO OPUS SUBAGENTS STARTED (2026-11-22 ~08:3x-09:0xZ)
The user picked "Sky city" as the next big piece. What was already theirs (11-21): "Its own floating city" over the
sea, reached by a long climbing road from the mainland, the parachute sold there, the skydive "Jump out, fall on
foot". Shown the picture sky_city_plan.png (tools/sky_city_plan.py) and asked, they chose, word for word:
"420 up (Recommended)", "One rising turn round it (Recommended)", "A floating rock island (Recommended)",
"CLOUD NINE (Recommended)"; then, asked how the road leaves the old Coast highway across the beach's boardwalk (and
told it moves to x 2,000 because the beach stunt loop stands at x 1,500): "Exit and merge lanes (Recommended)" (about
330 studs of boardwalk, 2 umbrellas and a bench come out, kept in storage).
- Measured in the place for it (edit mode): the Coast highway's south side runs z 2,150 .. 2,230 from x -1,400 to
  2,920 (nodes C073 .. C148 at y 0; C132 (1960, 2227), C133 (2020, 2225)); the boardwalk (Map.Coast.Boardwalk: Deck 18
  x 1 x 31, Post, Rail, benches) lies right behind its south barrier the whole way; sand to z 2,380, water (surface
  y -3.0) from z 2,420; the beach stunt park stands at x 1,100 .. 1,700, the pier at x 600 .. 700, the harbour from
  x 2,200; the world's top is y 960 (Map attribute WorldMax); the highest thing today is a sky course at y 303;
  MXKit.Cloud is one mesh part 3 x 3 x 3.
- FIXED NUMBERS (in both contracts): city centre (2000, 4700); street nodes y 420; the rock's top slab an oval 620 x
  500 (half-axes) at y 419.8; the road up: off the Coast highway's south side at x 2,000, level due south to the
  turn's foot (2000, 3940), one rising turn of radius 760 round the city at 9.5 % or less, landing at (2000, 4300);
  a spur to the landing islet (centre (2260, 3300), radius 110); the jump runway off the south rim from (2000, 5100)
  to (2000, 5400). From the Coast highway to the streets: about 6,150 studs = 51 s at the stock 120 studs/s.
- Contract U1 (contracts/U1_sky_frame.md; Opus, high): layouts/sky.lua (region "sky", root MXSky, grid tag SK, no AI
  traffic in this phase) + the marked builder changes a deck with no terrain needs (57_fill style "sky", ground height
  from W.height, 80_ridewalls FillSK, 10_clear for Map.Coast parts); report reports/U1.md.
- Contract U2 (contracts/U2_sky_rock.md; Opus, max: 3D design): 30_skyrock.lua (the rock, the rim, 36-44 clouds, the
  jump runway, the landing islet with a target; Map.MXLand.SkyRock); report reports/U2.md.
- PHASE 2, not started, needs its own plan: the parachute shop (a lot is reserved by U1), bailing out in the air, the
  on-foot free fall through rings, the parachute, the landing, the mission. New movement code.

## CONTRACT U1 IS IN (2026-11-22 ~10:0xZ): layouts/sky.lua + builder changes; NOT BUILT, waiting for U2's rock
- reports/U1.md has the exact run order (12 steps) and every number. Dry runs in the place (read-only) match it:
  10_clear "dry": 45 props of the old beach (boardwalk pieces, 2 umbrellas, a bench) and 2 Coast barrier pieces, 2
  copies; 40_roads "dry": 21 chains (road 15 / 6,849 studs; highway raised 3 / 6,441; highway 2 / 326; road raised
  1 / 180); 60_world "dry": 150 new nodes, 21 chains, 4 junctions with lights, WorldBounds unchanged.
- The planning session's one change: W.BedProps' beach box x 1,950 .. 2,090 (the agent's 1,870 .. 2,130 also took a
  hut, a palm and two more umbrellas that do not stand in the road's way; the user was told 2 umbrellas and a bench).
- The road as designed: off the Coast highway at C133 (2020, 2225) by exit / merge lanes 46 long (the road module's
  cap on the Coast's 60-stud edges), level over the sea on piers, a left bend of radius 400 onto the circle, then
  CLOCKWISE (the city on the car's right) at 8.65 % to y 420, a level right turn of radius 86 into the north notch,
  landing at (2000, 4300). 6,766 studs from C133 to the streets = 56 s at 120 studs/s (the picture said 51). The ring
  street is a 52-wide boulevard; avenues x 1,760 / 2,000 / 2,240, streets z 4,560 / 4,820: 12 blocks. The agent's
  stand-in catalogue put 38 buildings on them (the picture said about 70): the real number comes from 57_fill "dry".
- Sent to U2's agent (still running): the low bend's box to keep clear, the turn passing under the runway's end at
  y 223, the runway's top 420.4 (flush with the ring's deck), the islet's top under the spur at 0.3, the hang points,
  the shop's lot, the landing's clear zone.
- BUILD ORDER when U2 is in: everything in one lock take so no publish can catch a road to nowhere: steps 1-5, U2's
  30_skyrock, steps 7-12. Never run 60_world "traffic" or 70_border for the sky.

## CLOUD NINE STANDS (2026-11-22 10:58-11:2xZ)
CLOUD NINE, THE SKY CITY, STANDS (PHASE 1: THE PLACE) (2026-11-22 10:58-11:2xZ, window `instance:c4r-f2c`, one lock take; code by two OPUS subagents, `contracts\U1_sky_frame.md` (high effort) and `U2_sky_rock.md` (max: 3D design), reports `reports\U1.md` / `U2.md`; NOT published). THE USER (11-21): "lets have one of the cities in the sky or part of the city in the sky"; "Its own floating city"; on the picture `sky_city_plan.png` (11-22) they chose "420 up", "One rising turn round it", "A floating rock island", the name "CLOUD NINE", and for the junction on the old Coast highway "Exit and merge lanes". Region "sky" (`layouts\sky.lua`: root MXSky, grid tag SK, district CloudNine). WHAT STANDS: `Map.Roads.MXSky` (21 chains, 1,078 parts): the SKY ROAD leaves the Coast highway's south side at node C133 (2020, 0, 2225) by an exit and a merge lane (46 long: the road module's cap on the Coast's 60-stud edges; 57 slip sides in all), level over the beach and the sea on piers along x 2,000 with a 36-wide spur at z 3,300 to the landing islet, a left bend of radius 400, then ONE CLOCKWISE TURN of radius 760 round the city (the city on the car's right) climbing 8.65 % to y 420, a level right turn of radius 86 through the rim's north notch, landing at (2000, 4300); from C133 to the streets 6,766 studs = 56 s at the stock 120 studs/s. The city: a 52-wide ring boulevard inside the rim, avenues x 1,760 / 2,000 / 2,240, streets z 4,560 / 4,820 (12 blocks), 15 light poles at 4 junctions, 8 stop signs, 346 sidewalk parts, `FillSK` = 47 buildings (6,103 parts; style "sky": pale stone, gold-ochre trim, at most 120 tall), a 60 x 60 lot kept for the parachute shop (x 2,046 .. 2,106, z 4,660 .. 4,720). `Map.MXLand.SkyRock` (`30_skyrock.lua`, 293 parts + 39 clouds): the top slab (an oval 1,240 x 1,000 at y 419.8, 82 parts), a stone parapet round the rim (50 pieces; open at the north notch and the runway's mouth), the rock under it (93 big blocks and wedges in five strata of Slate and Basalt down to a point at y 160), THE JUMP RUNWAY off the south rim from (2000, 5100) to (2000, 5400) at y 420.4 with no wall across its end, THE LANDING ISLET at sea level (centre (2260, 3300), radius 110, a red and white target), 16 lit strips under the rim, 18 cables from the turn up to the rock, 39 copies of `ServerStorage.MXKit.Cloud` (the user's Creator Store 71885479) scaled 91 .. 230 across, not solid. THE OLD BEACH: 45 boardwalk pieces (330 studs), the umbrellas at (1968, 2333) and (2003, 2332), a bench and 2 Coast barrier pieces are in `ServerStorage.MXRemoved.SkyBeds` (`10_clear` "undo" puts them back); the hut, the palm and the other umbrellas stay. SCRIPTS (read back to `src\`; before: `backups\2026-11-21-map-expansion-stage1\pre_sky\`): `Shared/RoadNetwork` 235,256 bytes (block MX SKY: 150 nodes, 21 chains, every one `traffic = false`: NO AI CARS on the sky road or in the city), `UI/MapData` 76,582, `UI/MinimapPOI` 25,502 (CLOUD NINE), `UI/MapRoadNames` 17,528 (Sky Road). Builders changed for a deck with no terrain under it (marked `contract U1`; the four regions that stand come out the same, proved offline): `10_clear` (`W.BedProps`), `45_signals`, `50_sidewalks` (a ring street's mitred sidewalks), `57_fill` (ground from `W.height`, the style, buildings along a ring), `80_ridewalls` (+ FillSK). CHECKS IN THE PLACE: the planner 2,565 cars, 88 tours, 0 dropped (as before); the rock builder's own checks all ok (slab level at 200 points, no gap at 2,400 rays, no faces in one plane, the rim unbroken, nothing in the road's tube, the runway flush with the ring's deck at 420.4, the islet joined to the spur, the shell closed); every building clear of sidewalks, roads and the rim by rays over its footprint (a first check by part boxes wrongly removed 26: the ring's sidewalks are wedges; the fill was laid again); `90_check` road: 0 off level, the only blocked car boxes the slip nose at C133; all 24 chain ends reached from Downtown; terrain over a road: the same 39 old points; breakables 11,274 units; ride walls 2,028 buildings; Studio = disk 295 / 295; within 1,024 of the city's middle 7,810 parts / 83 lights (Downtown 13,146 / 171); Workspace 190,693 parts. NOT DONE (PHASE 2, its own plan): the parachute shop, bailing out in the air, the free fall on foot through rings, the parachute, the landing and its mission; quests, a bank or stores up there; AI traffic. NEVER run `60_world` "traffic" or `70_border` for region sky; a sky `75_map` "undo" needs the east's "apply" after it. NOT SEEN BY ANYONE (Studio's viewport would not draw: no stills; offline renders of the rock in `stills\sky_offline\`) and nothing driven: the last turn's radius 86 at y 420, the 46-stud exit and merge lanes, the clouds' real look and cost on phones, police and the helicopter at that height.

## THE SKYDIVE IS BEING WRITTEN; THE USER'S STANDING WORD (2026-11-22 ~11:4xZ)
The user on "Plan the parachute and skydive next?": "Yes, plan it"; then, mid-plan: "keep approving for me dont stop just make sure to use claude to deploy since fable usage is running out pretty fast -> if we hit 97% move it all to  second account", "we are at 87% right now".
- Choices taken for them (contract V lists them as PS; to tell them when it is in): the parachute $25,000 once, bought from a new person JETT's talk card at a kiosk on the reserved lot; bail-out by the game's own EXIT control, only in the air inside a jump zone south of the runway; the dive = free fall, then a parachute opened by the JUMP control (or by itself 90 over the sea), a glide EAST ROUND the rock and north to the built islet (about 2,700 studs along: the islet stands 2,100 north of the runway's end, so it is a long glide, not a straight drop: a flaw of the phase-1 plan, which put the runway south and the islet north); the quest LEAP OF FAITH, $9,000, kind "skydive"; free jumps for owners with no pay; no new HUD button.
- get_usage at 11:4xZ: Weekly Fable 87 %, all models 49 %; this session's context 91 % full (it compacts by itself at 97 %).

## THE PARACHUTE AND THE SKYDIVE ARE IN (2026-11-22 20:47-20:5xZ)
THE PARACHUTE AND THE SKYDIVE ARE IN (CLOUD NINE, PHASE 2) (pushed 2026-11-22 20:47-20:5xZ, window `instance:c4r-f2c`, one lock take; code by an OPUS subagent from `contracts\V_parachute_skydive.md` (report `reports\V.md`), reviewed line by line and fixed by a second OPUS subagent (`reports\V_review.md`: SAFE TO PUSH; the push steps `stage_skydive\APPLY.md`); NOT published, NOT played). THE USER (11-21): "add a place where you can buy a parachute, and then using that parachute have a mission where the player can fly into the sky starting from a really high altitude, and sky dive from their car"; asked: "Jump out, fall on foot"; on 11-22: "Yes, plan it", then "keep approving for me dont stop": EVERY NUMBER AND CHOICE BELOW IS THE SESSION'S OR ITS SUBAGENTS', TOLD TO THE USER, NOT CHOSEN BY THEM. Scripts (14 pushed; before: `stage_skydive\pre\src\`; Studio = disk 301 / 301): NEW `Shared/SkydiveConfig` (every number), `Shared/Skydive`, `Services/SkydiveService`, `Controllers/SkydiveController`, `UI/SkydiveHud`; CHANGED (marked `SKYDIVE 2026-11-22` / `SKYDIVE review`) `Shared/NetDefs`, `Shared/NoticeConfig`, `Services/DataService` (new saved field `profile.skydive = { chute, dives, best, hint }`), `Services/CharacterService` (EXIT in the air: `canBail` under a pcall), `Services/MissionService` (the kind "skydive"; a talk card that carries a price), `Controllers/OnFootController`, `Controllers/TalkController`, `UI/TalkPanel`, `UI/Notice`. In the place: `Map.MXLand.SkyShop` (`31_skyshop.lua`: a 52-part kiosk on the kept lot x 2,046 .. 2,106, z 4,660 .. 4,720, and 10 ring models, 172 parts in all); in `Shared/Missions/Config` (78,481 bytes), `Places` (56,754), `Cast` (25,700) the blocks `-- MX SKYDIVE` (`66b_quests_skydive.lua`; before: `backups\2026-11-21-map-expansion-stage1\pre_skydive\`). WHAT IT IS: JETT, jump instructor, stands at (2033, 4690) by the kiosk; his first talk SELLS THE PARACHUTE for $25,000 once (the card shows the price; ACCEPT buys and starts his quest). With a parachute the game's own EXIT control works IN THE AIR inside the jump zone past the runway's end (refused in a chase, a race, the tutorial, cuffed, or with a passenger): the player leaves the car where it is and the car is taken away. FREE FALL (toward 55 studs/s down, steered up to 40 across), then the PARACHUTE on the JUMP control or by itself at y 90 (80 studs/s forward, sinking 4.5; left / right turn, pull back brakes), through 10 RINGS east round the rock and north to the landing islet (two in the fall, eight in the glide, the last over the islet); on the islet the car appears beside the target; the sea or anywhere else = the game's fade and back in the car at the runway's head, no penalty. The quest LEAP OF FAITH (kind "skydive", IN NO ARC so it does not hold GETAWAY back behind a purchase): 6 rings and the islet, $9,000 then $2,250 a repeat, no clock (at most about $13,500 an hour). Owners may dive unpaid any time. No new HUD button: a small height readout while diving, one first-time hint. The camera is never moved. CHECKS: the rules on a fake world (`checks\skydive_sim.lua`: 102 passed, 0 failed: buying, every refusal, 30 / 60 / 120 Hz the same path within 0.32 studs, every ring reachable, the islet reachable after missing every ring, put-backs, a second player and a disconnect); the quest builder's 23 / 0 at apply and 22 / 0 at check in the place; the kiosk builder's checks: ONE FAIL, known and harmless: "nothing solid within 120 of any ring" names ring 10, which stands 35 over the landing islet by design. OPEN, WORST FIRST (from the review; none fixed): (1) A POLICE CHASE STARTED DURING A DIVE IS NOT REFUSED: a chased diver who lands in the sea is put back on the runway = a free escape: close before relying on it; (2) a cheater who passes 6 rings honestly can teleport to the islet and still clear the quest; (3) the touch JUMP button may be hidden while diving (the canopy still opens by itself); (4) two divers within 4 studs: the upper one is put back; (5) Despawn during a dive is not refused; (6) about 0.3 s of lag puts a diver back; (7) `build\tools\mission_sim.lua` does not know the kind. A FLAW OF THE PHASE-1 PLAN: the runway is on the south rim and the islet 2,100 studs north, so the dive is a 3,000-stud glide, not a drop (why the parachute sinks only 4.5). Undo: `stage_skydive\APPLY.md` "Undo". Nothing seen or played by anyone: the feel of every part of it, the poses (R15 guessed, R6 none), the kiosk, JETT, the price card, phones.
(The coordinator held the lock from 12:56Z for many hours; a message asking it to release was queued, never answered; the lock was free at 20:47Z.)
