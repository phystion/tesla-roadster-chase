# Prompt: the big map expansion (Tesla Roadster Chase)

Paste everything below into a new Claude Code session opened in
`C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape` (any account). It is written for a session that
has seen nothing of the earlier work.

---

You are taking on one major update of the Roblox game "Tesla Roadster Chase" (project folder
`C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape`): **making the map significantly bigger.**

## The user's words (2026-11-20)

"we need a separate long prompt to really do 2 major updates. 1 to the map, expanding it a LOT to make it
significantly bigger, and then also another for a numerous amount of car models i need to generate with meshy
first". This session is the map update only. The car models are another session's.

That is all the user has said about this expansion so far. Size, direction, theme and content are NOT decided:
you ask (step 1) before you plan.

## How the user wants this job run

- Plan it yourself, at full depth. Have Opus 5.5 subagents at max effort write the builders and scripts, and
  read their output before it goes in: the user asked that subagent code be checked for unneeded, redundant or
  poor code. Brief each subagent with a written contract (files it may touch, what done means), not a summary.
- The user works with several Claude desktop sessions at once in this folder. Before you write to `src\` or to
  Studio, look for `build\PORT_LOCK.txt`; if it exists and is not yours, wait. Take it (one line: who, what,
  since when UTC) for every push and delete it after the read-back. Push only your own paths with
  `build\tools\push_files.lua` (compare-and-swap) and run `build\tools\pack.py`.
- The user does all the visual testing. Do not start play tests to see whether something works; check rules by
  code (real modules on fakes, edit mode) and say plainly what only their eyes can judge.
- Never save or publish the main place; the user publishes.
- Read first: the global memory index `C:\Users\physt\.claude\projects\C--Users-physt\memory\MEMORY.md` and the
  linked files that apply (code conventions, optimize builds and NPC scripts, props from Toolbox / no extra
  decor, Studio hand edits survive rebuilds, overlapping parts = z-fighting, track-joint steps, terrain water,
  local copies stay out of the live game, plugin edits need undo waypoints, Studio MCP sandbox: no emoji
  literals in `execute_luau`).
- `CLAUDE.md` in the project root is 1.5 MB of history. Never read it whole: grep it.

## What exists today (measured 2026-11-14 to 11-20; verify before relying on it)

- **The world:** one continuous platform. The old map (Downtown grid, the ring highway, the coast highway and
  beach, suburbs, Uptown, the forest, stunt parks, the South Link expressway and four places south of the
  ring) spans about x -2300 .. 3600. East of it: the BAYLINE highway (tunnel, charge plaza, balloon field,
  a mountain with a summit road), the MIDWAY, a 12,116-stud BELTWAY, and HALO CITY (internal name City2) at
  (8900, 576): a terraced hill, six boulevards, three ring streets, a raised expressway, the Spire.
  `RoadNetwork.WorldBounds` = x -2300 .. 11,150, z -1550 .. 2950. Sea only along the south. Workspace about
  50,500 parts / 103,000 instances. StreamingEnabled, target radius 1024.
- **The map is not in `src\`.** It is built in Studio by builder scripts and lives in the place file:
  - the old map: `build\map\*.lua` (lib.lua = the shared kit: roads, lamps, buildings, materials);
  - City 2: `[update 2 tree\city2\*.lua`, staged `10_clear` .. `90_check`, with `layout.lua` (the height
    function and placements), `PLAN.md` (the approved plan) and `NOTES.md` (every stage, number, check and the
    user's words: read "STAGE 6" first);
  - the mid-map places: `[update 2 tree\mt2\*.lua` and `MID.md`.
  The builders run in a local copy and, only when a runner sets a flag, in the main place.
- **Roads are data:** `src\Shared\RoadNetwork.lua` (nodes, edges, chains, signals, stop signs, lanes). The
  builders lay asphalt from it and everything else reads it: AI traffic (`Shared/Traffic`, a timetable plan;
  `ChaseConfig.Traffic.MaxCars` 900), police AI routes, the GPS / minimap (`UI/MapData`, `MinimapPOI`,
  `MapRoadNames`), TELEPORT TO ROAD, races. New roads are appended in a marked block after the last one; an
  existing edge never changes its index.
- **New since 2026-11-20:** pedestrians (`Shared/Peds`, `PedConfig`) walk only where roads have sidewalks
  (the Downtown grid and Uptown chains with a `sidewalk` width) and cross at junctions by the lights; the
  day / night cycle runs again (lamps and windows carry the tag NightLight with day / night attributes).
  Anything you build has to work with both.
- **Studio:** the main place is the Team Create window "[UPD] Tesla Roadster Chase" (PlaceId 122379697375766).
  A second window "[MAPS] Testing Server" may be open: it is the user's maps test place (notes in
  `[update 2 tree\maps-server\NOTES.md`). Local copies live in `[update 2 tree\` (city2.rbxl, maptest2.rbxl,
  "map update.rbxl"). Tools fetch files through a relay: `python -I build\relay.py 58761`.

## What the user said about the last map work (keep these in mind; do not repeat the mistakes)

- On the first, small City 2: "there are too many weather balloons, this city isnt bad but it needs to be way
  bigger and take up more space", "needs to be furthur away and way bigger", "dont make it a cricle, expand
  the entire platform too" / "not just a section making it an island".
- "for city 2 like in gta add more depth interms of roads not all being flat going up and down/ up mountains/
  down etc. make sure to keep lights and cars that follow traffic laws".
- References they named then: the "night city map" for highway layout, and "Big USA city" plus the current
  city for a city's layout (`[update 2 tree\ref-map-car\README.md`).
- "fix new city a lot of the buildings are clipped into the ground" (buildings on slopes need foundations;
  see CLAUDE.md "CITY 2'S HILL BUILDINGS LIFTED").
- Standing rules: props come from vetted Toolbox models, no decoration nobody asked for; fewest parts, no
  small shadows, CanTouch off; no overlapping coplanar faces.
- City 2 was never driven by anyone before it went into the main place, and it has no sidewalks and no road
  names on the map. Ask whether this update should also finish those.

## Step 1: ask before planning (one round of clear questions, with your recommendation first)

1. How much bigger, and which way: e.g. double the land, or several times; north, further east, south over
   the sea (islands, bridges), all round.
2. What the new land is: a third city, towns, countryside, mountains and passes, desert, an airport, a port,
   a race circuit, off-road. What makes each place worth driving to (GTA-style variety was their last ask).
3. A reference map or screenshots to follow, as they gave last time.
4. Roads: more highway, long country roads, mountain switchbacks; AI traffic everywhere or only on main roads.
5. Sidewalks and pedestrians in the new places, and whether Halo City gets them now.
6. New quests / tasks / talk people in the new areas now, or map first.
7. Build in a local copy first and port when they have driven it (how City 2 was done), or straight in the
   main place.
8. Phones: the lowest device this must run on, so the part and light budget is a number.

## Step 2: measure and write the plan for approval

- Measure the current place by code: bounds, the edge walls and invisible blocks to move, terrain extents,
  part / instance / light / SurfaceGui counts per folder, what the streaming radius shows from the new edges.
- Write `PLAN.md` in a new work folder (`[update 2 tree\<name>\`): the layout as coordinates and a drawn
  overview the user can look at, road chains with kinds / lanes / widths / heights, junction controls, where
  traffic runs, the height function, what each area is made of (which existing kit pieces and Toolbox
  models, part cost each), budgets (parts, lights, traffic cars, build CPU) with today's numbers beside
  them, the stages, the checks, and what will be unseen until the user drives it. Get a yes before building.

## Step 3: build in stages (the City 2 method)

One builder per stage, re-runnable, with a dry-run mode and its own undo; each records what it moved or
removed (attributes or a ServerStorage folder) so it can be put back. Reuse `build\map\lib.lua` and the
City 2 builders' helpers; do not write a second copy of a road layer, lamp, signal or building maker.
Typical order: clear the bed -> terrain -> roads (RoadNetwork block first) -> signals and stop signs ->
buildings -> landmarks -> edge walls / bounds -> traffic check -> sides and trees -> map data -> breakables ->
ride walls -> final checks.

Everything that has to follow the new land (tick each off in your notes):
`RoadNetwork` (nodes, chains, `Signals`, `WorldBounds`, sidewalk widths), `ChaseConfig.Traffic` (MaxCars, no-
traffic roads), `UI/MapData` + `MinimapPOI` districts + `MapRoadNames` (and the originals kept in
`ServerStorage.MT2Assets.MapOriginals`), `Map.EdgeWall` / `EdgeBlock` / `Bounds` and `WallFaces` never-climb
names, terrain and sea level, lamps and windows tagged NightLight, breakables (`build/map/breakables.lua`),
the ride-walls pass (`80_ridewalls`, never the stock pass: it un-tags City 2), safe zones, TELEPORT TO ROAD,
police routes and helicopters' heights over new towers and mountains, free-cam range, coins and money-drop
spots, races' tracks untouched, missions' places untouched.

## Step 4: checks by code (before the user is asked to drive)

Road surface samples (0 off level, 0 car boxes blocked), the network reachable from Downtown with the
farthest point's drive time, `Traffic.build` on the new network (cars, tours, 0 dropped) and its CPU time,
pedestrians' plan still valid, no building in the ground or floating, overlaps / coplanar faces 0, part and
light counts against the budget, the minimap and world map bounds, and a before / after table. State what was
not checked.

## Step 5: hand over, then port

Tell the user where to drive first and what to look at. Port into the main place only on their word, under
the lock, with the same builders (never by copying instances by hand), Studio = disk for every script
afterwards, undo waypoints, and a PUBLISH STATE bullet at the top of that list in `CLAUDE.md` with: what
went in, the user's words, numbers, checks, what is unseen, how to undo. Keep the stage notes in your work
folder's `NOTES.md` as you go, so a later session can continue from them.

## Done means

The user has approved a written plan; the expansion is built by re-runnable builders; every system in the
list above follows the new land; the code checks pass with numbers recorded; the user has driven it and said
to port (or it waits in the copy, clearly marked); nothing was published by you.
