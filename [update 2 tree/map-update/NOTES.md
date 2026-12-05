# Map update: the backbone (local copy `[update 2 tree\map update.rbxl` only)

Everything here is for the copy. Nothing is ported to the main or live game, and the main project's `src\` / `build\` are read only.
Paths below are relative to `[update 2 tree\map-update\` unless they start with the project root's `build\`, `src\`, `backups\`.

## STATUS: STOPPED at a safe point (2026-11-14, on the coordinator's word), waiting for the user to SAVE and reopen the file

Why stopped: that Studio window fails every asset download ("Authentication required to access Asset", 250+ ids in its log:
the tree foliage meshes 3184334637 / 430327350, Tree3's trunk 821828841, the kit buildings, DP Grass's maps). Trees draw as
bare trunks and textured ground as flat colour there, OLD land included (`shots\old_forest_bare_trunks.jpg` is the old forest
at (-823, -1241)). It is not the build. Nothing may be judged by a still from that window until it has been reopened.

Where the build stands (Studio = disk for every builder marked DONE; every builder ended with its waypoint; no test was ever
started; the edit camera is back at (-9.5, 804.8, 15.5), fov 40; `_G.MU_*` cleared; nothing under CoreGui):

| step | builder | state |
|---|---|---|
| room | `build\00_clear.lua` "apply" | DONE (undo + apply tested) |
| land | `build\10_terrain.lua` "apply" | DONE (5 runs; idempotent: same counts) |
| roads | `build\20_roads.lua` | DONE (24 chains, no dirt) |
| tunnels | `build\21_tunnels.lua` | DONE |
| things on the roads | `build\22_features.lua` | DONE |
| railway | `build\23_rail.lua` | DONE |
| trees, undergrowth | `build\30_land.lua` | DONE (the old forest's rules) |
| new bounds | `build\40_edge.lua` | written, NOT RUN: `Map.Bounds` is still the OLD one (walls at x -2300 / 3600, z -1550) |
| streaming, Clouds, file Lighting | `build\50_look.lua` | written, NOT RUN |
| scripts | `tools\push.lua` | written, NOT RUN: the place's RoadNetwork / DayNightConfig / DayNightController are still main's; no RailLine module yet |
| breakable tags, checks | `build\60_finish.lua`, `tools\check_*.lua` | NOT WRITTEN |

So the file as it is now is a build in progress: the new land is outside the old invisible walls, the game's scripts do not know
the new roads (no traffic, GPS, police there), new lamps and trees are not tagged Breakable yet, streaming and lighting are as before.

### Next steps when resumed (new instance id; always pass it; `tools\guard.lua` refuses any place not named "map update.rbxl")
1. `get_connected_instances`; check no test runs; start the file server (project root, port 58761) and `python tools\recv.py` (port 58763) if down.
2. If the save was lost: rebuild from disk in the order under "Rebuild from disk". If it was saved: nothing to rebuild; go on.
3. Stills from the reopened window: the viewpoint (-950, 169, -2394) looking to (-700, 20, -3300) ("before" = `shots\valley_before_redress.png`,
   taken with the first groves, bare crowns), the tunnel mouth, the toll plaza, the pass, Northgate Junction. Camera back after.
4. `tools\land_census.lua` again (old against new countryside) and put the numbers under "Countryside".
5. `build\40_edge.lua`, `build\50_look.lua`, `tools\push.lua` ("dry" first, then "push").
6. Write `build\60_finish.lua`: Breakable tags for the new lamps / trees with `build\map\breakables.lua`'s own code run on
   `Map.Roads.Expansion` and `Map.Expansion` only (fetch it, swap its `local map = workspace:FindFirstChild("Map")` line for the root, run it twice), never on the whole map.
7. Checks by code (none run yet): decks continuous along every new chain (ray every 10 studs, within 0.3 of the network's height, steps under 0.2), nothing solid on the roads
   (sweeps at 2 and 6 up; the tunnels' clear boxes), slopes and radii, rail continuous at gauge 5.2, no terrain through a deck or a tunnel floor, bounds contain the network,
   old network = main's (nodes 507, edges 1..538), `Traffic.build` on the copy's network (`wip\traffic-2026-10-28-fill\test_fill.lua`, `_G.TrafficTestBase` = the copy's src: needs ChaseConfig / Traffic copies or a loader that takes main's for those two), cars per kind, MaxCars 700, a route Home -> each new place.
8. `tools\export_network.lua` + `tools\export_rail.lua` + `python tools\draw_layout.py` -> `shots\layout.png` (the drafts in `shots\` are older layouts: they still show dirt trails).
9. Fill in the rest of this file (the hard-coded old extents list for the data agent, the Day look's effect on the grass), final report.

## Rebuild from disk (each builder is idempotent: it empties and rebuilds only its own folder)
```lua
local H = game:GetService("HttpService")
local G = loadstring(H:GetAsync("http://127.0.0.1:58761/%5Bupdate%202%20tree/map-update/tools/guard.lua", true))()
return G.load("build/00_clear.lua", G, "apply")      -- one builder a call; long ones in task.spawn, result in _G, poll
```
Order: `00_clear` "apply" -> `10_terrain` "apply" (40 s; `_G.MU_Terrain` = progress) -> `20_roads` -> `21_tunnels` -> `22_features` -> `23_rail` -> `30_land`
-> `40_edge` -> `50_look` -> `tools/push.lua` "push" -> `60_finish` (to write).
- `10_terrain` first pastes every old tile back from `ServerStorage.MapUpdateRemoved.TerrainBefore` (so it also undoes the tunnel bores): always run `21_tunnels` after it.
- Before the builders: `python tools\assemble_roadnetwork.py` (main's RoadNetwork + `src\parts\RoadNetwork.expansion.lua` -> `src\ReplicatedStorage\Shared\RoadNetwork.lua`)
  and `python tools\derive_scripts.py` (main's DayNightConfig / DayNightController + the edits in `tools\derive.json`). Both are already run; rerun after editing their inputs.
- Undo: `40_edge` "undo", `50_look` "undo", `tools/push.lua` "undo", `10_terrain` "undo" (old land back exactly, new land removed), delete `Map.Roads.Expansion` and
  `Map.Expansion`, then `00_clear` "undo" (walls, props and cut barrier pieces back; deletes `Map.Roads.ExpansionCuts`).

## Files
- `tools\guard.lua` (place check, loaders: `G.roads()` = the copy's RoadNetwork from disk, `G.lib()` = main's `build\map\lib.lua` pointed at it), `measure.lua`, `survey.lua`
  (terrain heights -> `tools\recv\`), `export_network.lua`, `export_rail.lua`, `land_census.lua`, `removed_list.lua`, `push.lua`, `recv.py`, `draw_terrain.py`, `draw_layout.py`
  (PIL: matplotlib is not installed), `diff_heights.py`, `assemble_roadnetwork.py`, `derive_scripts.py`, `patch.py` + `patches\` (my edit history).
- `build\world.lua` = the land's design (rim, hills, mounds, ridges, zones, stunt sites, corridors, materials); `terra.lua` = terrain tiles, copies, the tunnel bore;
  `kit.lua` = shared pieces (lamp, signs, materials).
- `src\` = the copy's changed / new scripts by DataModel path; `src\parts\RoadNetwork.expansion.lua` = the block inserted into main's RoadNetwork.
- `removed_props.txt` = every prop taken out and why. `shots\` = stills and drawings.

## What exists
World: bounds x -3700..4700, z -4700..2950 (was x -2300..3600, z -1550..2950); terrain x -3968..4992, z -4992..3584 (old slab x -2800..4000, z -2400..3600).
New roads 43,092 studs (expressway 16,904, roads 26,188; no dirt), old network untouched (edges 1..538):
- **NorthRoad** 490 (52 wide, from RN_N), **NorthTunnel** 620 (x 360, z -1640..-2260, 72 clear x 28, 13 wall lamps), **NorthAve** 2,909 (S-curve radius 420 to x 600, through
  Northgate, under the loop, round to its north side NJ_E).
- **Northgate grid**: avenues x 200 / 600 / 1000 / 1400, streets z -2900 / -3300 / -3700 (nodes NG_A1..NG_D3, mid-block NGm_*), sidewalks 12 (14 on the boulevard x 600), blocks flat and empty.
- **SportsRoad** 3,100 along z -2900 (NG_B1 -> SR_E at x -2500), **SportsDip** 591 (open cut, 8.4 %), **SportsUnderpass** 250 (floor y -42, 44 clear x 28, under the loop),
  **WestLoopRamp** 566 (a half loop radius 110 up to the loop's west side WJ).
- **SummitPass** 4,148: SV_5 -> a ramp on piers over the old railway (deck 30) -> 3 rows + 2 hairpins up the new ridge's south face -> saddle hairpin 136 -> 4 rows + 3 hairpins
  down -> SR_B. Hairpin radius 38, grade 7.7-8.4 %, barrier on the drop side, a viewpoint lay-by on the top south row.
- **OuterLoop** 15,657 (66 wide): Coast NW corner (node C003) north, west through the West Gap (z -1180), west side x -3200, north side z -4350 (raised 28 over NorthAve at
  x 600: Northgate Junction, ramps 480 long, piers every 72), east side x 4300, then **EastTunnel** 485 (72 x 28 through the old east mountain) and **LoopLink** 760 to the Coast's NE corner (C173).
  **NJ_RampSW** 695. On it: East Toll (LP_TOLL, x 4300, z -2300), parking areas Northgate PA (LP_PA1, north side at x -1000) and West Gap PA (LP_PA2, west side at z -1900),
  14 gantries, sound walls south side x -500..210 and 990..1700, lamps every 60 both sides (staggered).
- **DivideRoad** 2,489, **WestRoad** 1,766, **EastRoad** 2,952: paved 36-wide country roads (were planned as dirt trails; user: "dont add those dirt roads make it just regular roads").
- **Railway** (`src\ReplicatedStorage\Shared\RailLine.lua`): old spur's rails made whole (4 end pieces), new line d 2450..7206.8: climb 4.1 %, Divide Tunnel d 2730..3160
  (22 x 22.8 clear), viaduct 28 up to the east buffer (2400, -3520); platforms Sports Park (-560, -2900) and Northgate (800, -3520), top 2.4 over the line.
- **Land**: rim mountains round west / north / east (foot 140 inside the bounds), 10 hills, 8 jump mounds, 170 rock outcrops (terrain), two new ridges closing the Divide
  (RidgeB: the pass; RidgeC: the tunnel), trees 2,378 (belts 1,380, stands 758, slopes 240; Tree1 60 % / Tree3 40 %, forest.lua's sizes), undergrowth 450, 2 plank kickers.

Folders: `Map.Roads.Expansion` (Chains, Junctions, Tunnels, Features, Rail; under Map.Roads so the police see road and WallFaces never climbs it),
`Map.Roads.ExpansionCuts` (8 kept barrier pieces), `Map.Expansion` (Forest, Undergrowth, Jumps), `ServerStorage.MapUpdateRemoved` (OldEdge, Cut, Props, TerrainBefore).

## Counts (workspace)
| | before | now (stop) |
|---|---|---|
| instances | 71,323 | 92,305 (+20,982) |
| BaseParts | 34,741 | 44,517 (+9,776) |
| MeshParts | 20,388 | 26,205 |
| lights (shadow casting) | 618 (0) | 1,405 (0) |
| SurfaceGuis | 2,802 | 3,727 (+925) |
| terrain cells | 45,743,008 | 79,140,108 |
| Persistent models (instances) | 14 (815) | 13 (805) |
| ServerStorage instances | 23,592 | 25,882 |
New: `Map.Roads.Expansion` 13,524 instances / 5,020 parts / 787 lights / 928 SurfaceGuis; `Map.Expansion` 8,993 / 6,157. Taken out: 1,065 edge parts, 144 props.

## Taken out (kept, never destroyed): `removed_props.txt`
- `MapUpdateRemoved.OldEdge`: Map.EdgeWall (810 parts: both walls whole), Map.EdgeWallNorth (246), Map.EdgeBlock (9). No sound wall kept: none stood beside a road that stays an edge.
- `MapUpdateRemoved.Cut`: 8 barrier / sound wall pieces across the three new junction mouths (RN_N north side, Coast C003, Coast C173); what is left of each is rebuilt in `Map.Roads.ExpansionCuts`.
- `MapUpdateRemoved.Props` 144: Tree1 88, Tree3 52, Bush 2, FallenTree 2. By reason: on the new ridges 52, SummitPass 29, OuterLoop 16, LoopLink 13, the three old-land stunt sites 12,
  NorthRoad 5, DivideRoad 5, WestRoad 4, NorthTunnel 4, the old railway's track 3 (two trees and the bush that stood on it; the tree overhanging it and two pines inside its
  clearance box are counted with the roads they were nearest), the new railway's embankment 1.
- `MapUpdateRemoved.TerrainBefore`: 722 terrain tiles (128 x 128 studs) exactly as they were.

## Countryside: old against new (tools\land_census.lua)
Old (old slab outside the city boxes, measured 2026-11-14): 26.0 x (1,000 x 1,000) of land; trees 1,950 = 75 per 1,000 x 1,000: Tree1 1,153 (59 %), Tree3 797 (41 %), mean scale 1.38
(`Map.Forest.Pines` holds 1,300 Tree1 + 884 Tree3: the old wild forest IS both kinds, `forest.lua`: 60 % Tree1); belts 41.8 per 1,000 studs of road (within 80 studs of it), open country 51 per
1,000 x 1,000; undergrowth 443 (17 per 1,000 x 1,000). Ground: Grass 86.4 %, Ground 7.2 % (road beds + the 4-stud strip), LeafyGrass 2.9 % (7 % where it clusters, patches 80-190 across),
Rock 1.2 %, Slate 1.1 %, Sand 1.0 %, Mud 0.2 %. Terrain.Decoration is off (no grass blades anywhere).
New, FIRST dressing (replaced): trees 2,075 = 78 per 1,000 x 1,000 but belts only 7.0 per 1,000 studs, open 86; Grass 76.5 %, LeafyGrass 11.3 %, Ground 5.4 %, Rock 5.0 %, Slate 1.7 %.
New, NOW (builder's own count; census to rerun): belts 33.1 per 1,000 studs of new road, stands 51 per 1,000 x 1,000 of open land, + 240 on slopes; same prototypes, kinds, sizes
(belts 1.0-1.6, stands 1.1-1.8) and palette (L.fallTree); materials by terrain.lua's rules (grass; a mountain rock only above 60 % of its height; leaf discs about 4 %).

## Stunt sites reserved (world.lua W.StuntSites): clear, level, no tree / rock / mound / road inside; nothing built in them
| # | name | centre x, z | size x by z | land | reached from | around |
|---|---|---|---|---|---|---|
| 1 | Valley South | -200, -2640 | 300 x 300 | new | SportsRoad (90 north) | 3rd Divide mountain's cliff 150 south: wall ride; open sky |
| 2 | Divide Gap | 1790, -2960 | 500 x 300 | new | DivideRoad (120 west), EastRoad (170 north) | long east-west run-up; a 45-high hill past its east end |
| 3 | North Plain | -1200, -3900 | 300 x 300 | new | SportsRoad, across the grass between the two sites | open plain: rings, a place to fly to |
| 4 | Rail Curve | -200, -3180 | 300 x 300 | new | SportsRoad (110 south) | inside the viaduct's curve (deck 28 up, 67+ clear): fly through the arches |
| 5 | North-East Plain | 2600, -3900 | 300 x 300 | new | EastRoad (600 south) | open, hills 450 either side: rings, fly to |
| 6 | East Plain | 3700, -2600 | 300 x 300 | new | EastRoad (250 south) | flat, a jump mound 70 away, the 6th mountain 300 south |
| 7 | East Road | 3980, -3350 | 300 x 300 | new | EastRoad (180 north), the loop (140 east) | seen from both roads |
| 8 | West Field | -2500, -3300 | 300 x 300 | new | SportsRoad (250 south, before its dip) | open sky, a jump mound to the south |
| 9 | Twin Hills | -2260, -4060 | 300 x 300 | new | none near (inside the loop's NW bend) | a saddle between two hills (70 / 60 high): long jump hill to hill |
| 10 | Tunnel Meadow | 90, -1430 | 300 x 250 | old | NorthRoad (95 east) | the new ridge's south face (125 high) 30 north: wall ride, hill climb |
| 11 | West Divide Foot | -1450, -1370 | 500 x 300 | old | WestRoad (250 west) | the 2nd mountain's 240-high cliff 80 north; long east-west run-up |
| 12 | East Divide Foot | 2650, -1400 | 500 x 300 | old | none near (900 from DivideRoad) | between the 5th and 6th mountain: fly to, long run-up |
| 13 | East Hidden Valley | 4330, 300 | 300 x 500 | new | none (fly in from the Coast's east side) | old mountain's cliff 45 west, the rim 80 east: wall rides both sides |
| 14 | West Hidden Valley | -3200, 300 | 300 x 500 | new | none (fly in from the Western Viaduct) | open, the rim 210 west, long north-south run-up |
Ground height: new-land sites are level at y -0.2 (the plain); old-land sites are the old land as it was (about -0.2; to measure, with the nearest road node, at resume).

## Material variants (the later materials pass re-skins by variant; nothing here adds or changes a variant or a terrain colour)
| surface | Material / MaterialVariant |
|---|---|
| road decks, junction pads, fillers, parking lots, toll aprons, lay-by, site aprons | Concrete / DP Road Wet |
| jersey barriers (roads, toll, viewpoint) | Concrete / DP Barrier |
| tunnel walls and roofs (4 tunnels) | Concrete / DP Tunnel |
| portals (lintel, pilasters, wings), tunnel walkways, toll islands and pylons, rest houses, platform walls | Concrete / DP Wall |
| piers and caps (roads, rail), viaduct deck, platform bases and legs, viewpoint legs, buffer | Concrete / Degraded Concrete |
| sidewalks, sidewalk corners, platforms | Cobblestone / Concrete 1 |
| sound walls, booths, canopy, rest-house roofs | Metal / Roof |
| kickers | WoodPlanks / Old Planks |
Bare (as their old equivalents are): lamp poles and heads (Metal), lamp / tunnel lenses and sign panels (SmoothPlastic), sign and gantry posts and beams (Metal),
glass (Glass), rail ballast (Pebble), sleepers (Wood), rails (Metal), the invisible bounds (SmoothPlastic). Terrain: Grass, LeafyGrass, Ground (road beds only), Rock, Slate, Snow.

## Standing corrections from the user (2026-11-14)
- No dirt roads: regular paved roads (done).
- The new land continues the existing map's look: the old countryside's grass mix and the old forest's trees and density (done by the old builders' own rules; to be judged after the reopen).
- Trees are the game's own models unchanged: `ServerStorage.MapProps.Fall` Tree1 / Tree3 through `L.fallTree`, forest.lua's size ranges and palette. No other model, no other scale range.
- The grass colour, MaterialVariants and lighting values that touch the old map are not ours to change (only the Day look in the copy's DayNightConfig, `50_look.lua`).
- Reserve the stunt sites; build no stunt pieces (the two plank kickers from before stay).
