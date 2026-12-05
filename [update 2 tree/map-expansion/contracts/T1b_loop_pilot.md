# Contract T1b: THE LOOP's pilot under Jackpot City (2026-11-23). FILES ONLY: a builder, a layout, the staged code.

Binds with `contracts\_COMMON_2026-11-22.md` and `contracts\T1_tunnels_underground.md`; your own plan is
`reports\T1.md` + `reports\T1_plan.png` + `tools\t1_design.py`.

## The user (2026-11-23), shown your plan picture and asked which part to build first
**"Jackpot Loop pilot"**. Before that, of the whole job: "ok continuye till done", and of the buildings: "look good
enough, have to see in game at this point when fully done": they want to PLAY it next. So: everything you deliver
must be safe to run in a play test the first time; where a piece is risky, prefer the plain version that works.

## Scope: exactly the pilot of your plan, nothing more
THE LOOP's VAULT LINE: the WEST GATE (the T on AvWest and its cutting through the Skyway Park), the west tube,
THE VAULT (the round hall under the bank and the Strip with its roundabout and vault drum), the east arm, THE
SPIRAL down the Skyway Car Park's shaft to the T on AvEast. NOT in this contract: the south arm and THE WELL's
storm channel (leave the Vault's south mouth as a closed, finished portal a later build opens), the Harbour
Tube, the Ice Line.

## What stands today (changed since some of your reading: re-read before you write)
- `layouts\main.lua` is Starburst's layout (`main_z2b.lua`); `src\Shared\RoadNetwork.lua` is 502,202 bytes and
  holds the three districts; `ChaseConfig.Traffic.Seed` is 20261020 (every route on attempt 1). Jackpot's
  buildings were scaled or replaced by `76_scale_fix.lua` an hour ago (FillJ 11 scaled, StructJ 10 scaled, 4
  replaced, 6 taken out): **your footprints must be checked against what stands in the place at run time, not
  against an old dump: the builder's "dry" lists everything standing inside your cuttings, portals and shaft and
  stops if anything is there that you did not plan to move.**
- The planning session's build flow for a road change (you write for it; it runs it): the builder's `dry`,
  `clear`, `terrain`, `roads`; `60_world.lua` "net" + "slip" for main, then the rural's "net" (trap 1); pole
  sync; `45_signals.lua` for main; the builder's `apply`; `75_map.lua` for main then the east's (trap 2);
  `80_ridewalls.lua`; breakables; `73_road_fixes.lua` floors / ends / lanes / pads; the builder's `check`; the
  quest checks (`66_quests_mx.lua`, `67_quests_cities.lua`); the traffic gate and, if it needs more than 2
  attempts, a seed search. Name your builder `79_tunnels.lua` with those modes plus `undo`; `opt.piece =
  "vault"` (the only piece now; the table of pieces is data so the later ones are rows).

## Hard rules learned in this place today
1. **Terrain:** its surface stands at the top solid cell's bottom + (occupancy + 0.5) x 4, up to 2 studs inside
   the empty cell above. An Air fill "above a deck" leaves ground through it. Write voxels per column
   (`ReadVoxels` / `WriteVoxels`): inside a tube every cell that the inside box + 2 touches is Air; over the roof
   at least one full cell; at a cutting the surface cell set to the level you want. Keep every region you change
   as a TerrainRegion with its corner and order for `undo`. Rays and spatial queries do not see terrain or parts
   written in the same step: wait before measuring. Every loop over many parts or cells yields.
2. **No ground or daylight through seams:** the tube is closed parts (floor, two walls, roof), each piece
   overlapping its neighbour by 0.2 at joints, no z-fighting faces (offset coplanar faces 0.04).
3. **Roads:** the new chains carry `traffic = false`; where a gate splits a standing traffic street no traffic
   edge may be shorter than 6 studs; add no lit junction (the lights list must not move; if it must, say so:
   the session syncs every pole after "net"). No step over 0.05 at any joint; grades as your plan.
4. **The game's rules you found (your section 2):** deliver the guards as STAGED CODE with their `pre` copies and
   `push_rows.lua` (pattern `fixes\stage_activities\`): the two police spawn helpers, anything the put-back or
   the helicopter needs, the maps' dashed underground layer (minimap and big map). Each change small, marked
   `TUNNELS 2026-11-23`, additive, and off by data when no tunnel stands (the scripts must behave exactly as
   today in a place without `Map.MXLand.Tunnels`). The staged files start from today's `src\` (re-copy `pre`
   right before you finish: three other pushes happened today).
5. **Light:** no Neon material (the project's rule you found), at most the real lights your plan names; the
   hall and tube must be readable on the lowest graphics level (say how you know).
6. **Everything solid and crashable:** tube walls and the hall are solid; props inside are Breakable kinds the
   breakables pass knows; the vault drum is a solid landmark. Ride walls: say whether the tube and hall bodies
   should carry RideWall (a car riding a tunnel wall) and name the MORE rows for `80_ridewalls.lua`.
7. **Budgets** as your plan (Starburst's densest circle: 10,471 parts before; the fix did not add parts in
   Jackpot); report the builder's own count in `dry`.

## Proof without Studio
A fake-world run of every mode (your Lune harness; note: this Lune's `CFrame.lookAt` points backwards along Z,
another agent found today: correct for it in the harness, never in the builder); the carve proven on a voxel
model with the surface rule above (ground over every roof cell, none inside, the cuttings' surface levels);
the network proof and the planner on today's `src` with the gates in (cars, tours, dropped, attempts over your
seeds, and the config's own seed); compile every file.

## Output
`79_tunnels.lua`, `layouts\main_t1.lua` (today's `layouts\main.lua` + the pilot's block; do not edit `main.lua`),
`fixes\stage_tunnels\` (src, pre, push_rows.lua), `tools\t1_*`, `reports\T1.md` sections 3+ (the builder, the
code by file:line, the checks' real counts, the run order in the session's flow, undo, what only a play test
shows), and `reports\T1_pilot.png` (the pilot's plan and sections as it will be built, with the things that
stand today drawn from current data). Final message, five to ten lines.
