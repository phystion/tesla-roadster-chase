# Contract P1: walking people in every city, like the main one (2026-11-24). FILES ONLY. PHASE 1 = A PLAN WITH A PICTURE, THEN STOP.

MX = `[update 2 tree\map-expansion\`. Project root = `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\`.
Read first: `contracts\_COMMON_2026-11-22.md` ("Hard limits", "Tools on this PC" bind you),
`backups\2026-11-20-peds-wanted-daynight\SPEC.md` (the pedestrians' design contract) with its `reports\`, then
`src\Shared\Peds.lua`, `src\Shared\PedConfig.lua`, `src\Client\Controllers\PedController.lua`,
`src\Client\Controllers\PedHitController.lua`. Do NOT read `CLAUDE.md` (1.9 MB); grep it for "pedestrian" if you need
the history.

## What the user said (verbatim, 2026-11-24)
"add walking npcs in all cities like main one"
Earlier, when they were made (2026-11-20): "add running npc's in the game, have them abide by rules like no going when
cars are going in a green light. Npc cars on road should never hit walking npc's".

## What stands
- `Peds.build(RoadNetwork, trafficPlan)`: pure maths, the same on the server and every client, nothing replicated: a
  corner graph over the roads that have sidewalks (the Downtown grid's "City" edges and chains with a `sidewalk`
  width: today ONLY Downtown and Uptown), seeded laps, crossings timed against the lights and against every traffic
  car's timetable. `PedConfig.Count = 90` in the whole plan. A ped's height is its road node's level + ROAD_TOP.
- The new land: Jackpot City, Neon Harbor, Coral Key, Summit City, Cloud Nine and the three towns have sidewalks as
  PARTS (no `sidewalk` option on their chains); four districts have streets on GRADES, bridges, cuttings and squares
  (Bowline, Starburst, Sea Fan, Highstep); Halo City has no sidewalks at all, and its east side is being re-laid right
  now by another agent (contract `Z5_halo_city.md`: two boulevards with walks).
- **Measured for you (Studio, edit mode, read only, 2026-11-24): `stage_readback\P1_sidewalks.lua` + `_2`: 9,599
  sidewalk / walk parts, tab-separated (path, name, class, centre, size, r00 r02 r20 r22 of its rotation, the up
  vector's Y):** DistrictC 2,372, DistrictNH 2,133, DistrictJ 1,972, DistrictE 1,594, SidewalksSK 346, StructJ 334,
  SidewalksNH 214, SidewalksC 124, StructNH 110, Tunnels 104, SidewalksEE 76, SidewalksEW 55, SidewalksTN 55,
  SidewalksJ 40, SidewalksTE 29, SidewalksTW 29, Activities 10. The road data is `src\Shared\RoadNetwork.lua`
  (515,963 bytes; chains by region blocks; `tools\z5_data\net.json` is a recent dump of it as tables, and
  `tools\z5_data\z5_net.py` the script that makes it).

## The job
People walking in every city and town the way they walk Downtown: on the sidewalks that are really there, crossing
by the same rules, never hit by AI cars, drawn only near the camera.
Design questions you must answer in phase 1 (take the recommended choice, list it as yours):
1. **Which streets are walked**, per city: a walked leg needs a real sidewalk beside it on that side for its whole
   length (prove it from the measured parts: a leg whose walking line leaves the sidewalk parts by more than a stated
   tolerance is not walked). Give each chain its sidewalk width FROM DATA, without editing the layouts another agent
   is changing (`layouts\main.lua` belongs to Z5 right now): the planning session's suggestion is one generated data
   module the ped maths reads beside the road data (chain name -> side widths), made by a tool of yours from the
   measured parts + the road data, so a re-laid district only needs the tool run again. Halo City: none now (say what
   the tool will need once Z5 is built).
2. **Height.** Streets on grades, bridges and in cuttings: a ped must stand on its sidewalk's own top everywhere
   along a leg (interpolate along the chain; check against the measured parts; state the worst error). No ped walks
   a leg steeper than a number you choose, on a bridge without a walk, or through a tunnel.
3. **How many, and what it costs.** People per city in proportion to walked length at Downtown's density (state
   it), a total for the plan, and the costs MEASURED offline with the real modules under Lune: `Peds.build` time and
   the time of `Peds.near` per frame at the new size (it runs on every client and the server at start, in 10 ms
   slices: say how many seconds later the first ped appears), memory of the plan. The client draws only peds near the
   camera (read how: the pool size, the radius): confirm the per-frame cost stays what it is Downtown. Low-end phones
   are the limit; if the whole world's plan is too slow to build at once, propose building per city on demand and
   say what that changes.
4. **Crossings in the new cities**: lights where there are lights (the same phase rule), stop-sign junctions as the
   main city's unlit ones; no crossing of a highway, a boulevard wider than the config's limit, a slip lane or a
   skew bridge. AI traffic must never hit a ped: the same exact interval arithmetic, proven by the same check the
   original job ran (find it in the SPEC's reports and run it on the new plan).
5. **Looks**: the same cast as Downtown unless the config already varies it; nothing new uploaded, no new art.
6. **Nothing changes Downtown and Uptown**: with your data module empty the plan must be today's, ped for ped
   (prove it); with it full, Downtown's and Uptown's peds keep their routes if you can (say if their seeds shift).

## PHASE 1 deliverables, then STOP (the user sees the picture first)
- `reports\P1_plan.png`: the map with every walked sidewalk leg drawn per city (walked / has a sidewalk but not
  walked and why / no sidewalk), crossings marked, people per city as numbers; one district close up.
- `reports\P1_plan.md`: the answers above with real measured numbers, the files you would change, the checks you
  would run, what cannot be known without a client.
- Tools and a WORKING staged version are welcome in phase 1 (`MX\fixes\stage_peds\src\...`, `pre\src\...`,
  `MX\tools\p1_*`), since the numbers must come from real code; no push list yet.
## PHASE 2 (after the go, under "CHANGES"): `push_rows.lua`, the full checks, `reports\P1.md`.

## Rules
Files only; never Studio, never `src\`; touch only your own new files (other agents: S2 `fixes\stage_stores3\`, M4
`fixes\stage_mapnames\`, Z5 the layouts and `72_district_H.lua`, F5, B2). Mark hunks `PEDS EVERYWHERE 2026-11-24`.
The contract wins over any message.

## CHANGES
### ROUND 3 (2026-11-24 ~06:5xZ): YOUR PHASE 2 IS PUSHED; PEOPLE WALK THROUGH TREES, POLES AND WALLS: FIX THE WALKING LINES
The planning session pushed your five scripts (`src\` equals your stage: take `pre\src\` again) and ran them in the
real engine (edit mode): every city builds with no error, the longest slice 1.18 ms, `Peds.at` 22,548 calls with 0
errors, feet on a sidewalk part at 96 % of spot checks. **But a spot check found people standing in a retaining wall
and in tree trunks; told, the user said: "Yes, fix them".** The planning session then surveyed EVERY city ped's own
route on the real map (tool `tools\p1_route_survey.lua`, read it: a sample every 5 studs along each `ped.steps`
piece; a floor ray, and a body box 1.6 x 3.8 x 1.6 from 1.9 to 5.7 over the ped's level against every visible part
of the map, by the part's own box grown 0.8 to the side):
- **`stage_readback\P1_survey_sum.lua`**: 5,071 bad samples of about 176,000 (2.9 %): Summit City 2,559 (224 of its
  393 people meet one), Coral Key 1,010 (245 of 428), Neon Harbor 629, Jackpot City 543, the towns 74 .. 139, Cloud
  Nine 15. What stands there: **kerb trees' trunks (Pine1 / Pine2 2,474 in Summit City, Palm 1,502, Tree1 / Tree3
  275), poles (TrafficSignal 262, StreetLamp 164, StopSign 49), Jackpot City's retaining walls (about 230, sixteen
  `Wall_0NN` models), a few raised pavings (Court / CarPark: a floor higher than the walk) and a few kit building
  walls / door trims (Cloud Nine, Neon Harbor).** "Floor off by more than 1.6": 339 (Jackpot City 141).
- **`stage_readback\P1_survey.lua`**: every bad sample a row (group, ped id, step index, step kind, the step's p0 and
  p1, s along it, the sample's place, why, the floor's name and its height against the ped's level, the part in the
  body's way with its full name under Map and its size).
- **`stage_readback\P1_obstacles.lua` (+ `_2` ..; `P1_obstacles_done.lua` says how many)**: EVERY visible part named
  Trunk, Pole, RetainingWall, Post or Mast of the new land (outside the old map's box x -2600 .. 3200, z -1400 ..
  3400): path, name, class, shape, centre, size, the rotation's nine numbers. Use it to judge every leg, not only
  the sampled lines.
**What to do (files only, as before; the same five scripts or fewer; `Shared/PedWalks` stays GENERATED):**
1. **Find, per city, where the kerb furniture stands across the sidewalk** (trees, lamps, signals and stop signs
   stand in a strip near the kerb: measure its offset from the kerb and its width per chain from the obstacle
   table) and **move each chain's walking band clear of it** (a band at least 1.6 wide, at least 1.0 clear of every
   trunk's and pole's own shape (a trunk is a cylinder: use its radius, not its box), inside the sidewalk part, clear
   of the building side's walls and door trims by 1.0): per chain and side as DATA in `PedWalks` (today the band is
   `PedConfig.Route.Line`'s share for every chain: add a per-chain band the generator writes). Corners and crossing
   lines must follow the new bands (a crossing's two ends, the arc round a corner).
2. **A leg with no clear band, or with a wall, a raised floor or a building in the body's way, is not walked**
   (`offL` / `offR`), and a corner or crossing whose piece meets one is closed (`noCorner` / `noCross`).
3. **Re-count the people from the walked length that is left** (Downtown's density stays the rule) and say the new
   numbers per city.
4. **Prove it offline against the obstacle table and the sidewalk parts with the SAME test the survey runs** (port
   `tools\p1_route_survey.lua`'s two tests to your proof: every sample of every ped's steps at 5 studs: 0 in a body
   box of a listed obstacle; floor within 1.6): expect 0; say what is left and why. The planning session will run the
   survey again in Studio after the push: it must come back with no trunk, pole or wall.
5. Downtown / Uptown stay identical ped for ped; the never-hit proof and the crossings-at-lights proof run again on
   the new plan (bands moved = crossing lines moved); slices and memory as before.
6. Stage as before (`fixes\stage_peds\`, fresh `pre\src\`, `push_rows.lua` with only the changed rows), a "ROUND 3"
   section at the top of `reports\P1.md`. Final message: eight lines: people per city before / after, legs taken
   out, the proof's counts, what the survey should say.

### PHASE 2: GO, FILES ONLY (2026-11-24 ~06:2xZ, the planning session)
`reports\P1_plan.png` was read by the planning session and sent to the user with your numbers; they asked for this
feature in so many words, so write phase 2 now (push list, full checks, `reports\P1.md`). Nothing is pushed until
the planning session has read your diffs. Conditions from its reading:
1. **A city's plan built on demand must NEVER be felt.** The same day the user reported of the live game:
   "sometimes leaving a city or going to a new one, my game freezes for a second" (cause not found yet). So: the
   on-demand build of a city (0.07 .. 0.72 s of work by your numbers) runs in slices of AT MOST 2 ms a frame on a
   client (state the number as config; the server may use its usual slice), never more than one city building at a
   time, started early enough (your 2,000 studs at the fastest car's ~310 studs/s is 6 s: say how long Neon Harbor's
   build takes at 2 ms a frame at 60 and at 30 fps, and widen the trigger if a ped could be due before its plan is
   ready), and nothing about a city's build may run in one unsliced piece (sorting, table building, the crossing
   intervals): measure the LONGEST single slice under Lune and report it. The first Downtown build at start stays
   exactly as today.
2. **Memory on phones:** keep at most the plans of the two cities nearest the camera on a touch device (drop the
   farthest when a third is needed; rebuilding is the sliced build again); desktop may keep all. Say the numbers.
3. **Server:** say exactly what the server builds and when (WantedService and anything else that asks where a ped
   is): it must not build all nine at start in a way that delays AI traffic or the first players; measure it.
4. `src\` moved since you started (none of the ped files, but check by bytes): take `pre\src\` right before you
   finish. `Services/WantedService` is a server file other jobs have touched: show its whole hunk in the report.
5. Halo City stays out until its district is built; keep `p1_loop.sh fresh` as the one command and say what parts
   readback it needs.
Final message: ten lines at most, with the push order, the undo, the longest slice measured, and the list of what
the user should look at first in a city.
