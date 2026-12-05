# Contract G: thinner AI traffic on the long new highways (a per-road density in the traffic planner)

You change one core shared script of the game "Tesla Roadster Chase" (the AI traffic planner) so a road can ask for
fewer cars, and extend the tool that measures it. Files only: no Roblox Studio or MCP call, no git, no agents of your
own. The planning session reads every line, measures in Studio, and pushes.

Project root: `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape`. Work folder:
`[update 2 tree\map-expansion\`. **Read first:** `HANDOVER.md` (the job, its rules, "Gotchas met"); in `NOTES.md` the
sections "GATE G1" and "STAGE 1 (SOUTH)" (the planner's numbers and the rule the new highways follow); `HIGHWAYS.md`;
`tools\g1_traffic.lua`, `tools\g1_network.py`; then all of `src\Shared\Traffic.lua`, the `Traffic` table of
`src\Shared\ChaseConfig.lua`, how `chain(...)` options are stored in `src\Shared\RoadNetwork.lua`, and who reads the
plan (`src\Client\Controllers\TrafficController.lua`, `src\Shared\Peds.lua`, grep for other readers). `CLAUDE.md` in
the root is 1.7 MB: never read it whole; grep it.

## Why
The planner fills every highway at the old Coast highway's density. On today's map that is right (1,469 cars). The
approved world adds about 150,000 studs of trunk highway, most of it long bridges between cities; measured on the
planned network the planner puts 5,113 cars on it. `ChaseConfig.Traffic.MaxCars` only cuts whatever is planned last,
so it is the wrong tool. Low-end phones are the limit: every client steps the whole plan.

## What to make
- **A per-road density:** a chain option in the road data (name it as the file's other options are named, for example
  `density = 0.35`) that the planner reads: on that chain the highway traffic is thinned to that share of what it
  plans today (wider gaps between cars or between clusters: whichever keeps the planner's own guarantees, read how it
  spaces them), evenly along the road, the same on server and every client (the plan is built on each machine from
  the same data: no randomness that is not seeded as today's is). Street traffic (`kind = "road"`) takes the same
  option the same way if that is cheap and safe; if not, highways only, and say so.
- **With no chain carrying the option the plan is identical to today's, car for car** (same count, same routes, same
  order, same spacing): prove it in the tool below, do not argue it.
- A route that runs over chains with different densities (a ring road is one chain; a trunk is three chains: stub,
  body, stub with `traffic = false` stubs) must still be valid: say which density a route takes and why.
- Whatever the planner guarantees today must still hold with the option: no two cars overlapping, crossings and
  lights, the pedestrians' crossing rule (`Shared/Peds` reads the plan: a thinner plan must not break its interval
  arithmetic), 0 dropped routes, 0 forced turns.
- Do not add a second planner, a cap per region, or any tuning of today's roads.

## Where to write (other sessions push `src\` files: you never touch `src\` or `build\`)
- Copy each script you change to `[update 2 tree\map-expansion\stage_traffic\src\<same path>` and edit the copy; the
  untouched originals go to `stage_traffic\pre\src\<same path>`.
- `[update 2 tree\map-expansion\tools\g1_traffic.lua` (copy it to `pre\before_density\` first): options to (a) load
  `Traffic` (and any other changed module) from `stage_traffic\src\` through the relay instead of from Studio's
  script, and (b) give chains a density by name or by kind for a what-if run; it reports cars per road, routes,
  dropped, forced turns, planning time, and a line-by-line comparison of the plan built by the old and the new
  `Traffic` on the same data with no density set (identical or the first difference).
- `[update 2 tree\map-expansion\reports\G.md`: the option and how the planner applies it; what you proved offline and
  how; every assumption you could not check without Studio, with its line; how to run the comparison; the per-frame
  cost on a client as the plan grows, from reading `TrafficController` (what scales with the number of cars, what with
  the cars near the player), so the planning session knows what to measure; what you were asked for and did not do.

## Done means
The staged script(s), the tool and the report exist and read cleanly. Then stop.
