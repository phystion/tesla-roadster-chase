# maptest2: Loop 1 (local copy `[update 2 tree\maptest2.rbxl` only; never ported by us)

User, 2026-11-14: "connect to local file maptest2 when adding things not live game. understand size and pathing system in shuto
expressway ... expand the current map and roads to be more the size of shuto expressway, but you can make the road loop more, have
things off to side that are interactive like jumps, parkour, quests ... pull exsisting textures instead of making your own ... keep
things consistent the way they are now like trees, roaads". Agreed plan ("Yes, build loop 1"): Shuto's structure (long expressway
loops chained at junctions; Shuto itself is 71,000 x 110,000 studs, ~600,000 studs of route, sides not drivable) at a size where
every side is real ground. No agents (user: they burn usage); everything here was built directly.

## What is in the file (built 2026-11-14, NOT saved by us: the user saves)
- **World:** the old north edge is open (EdgeWallNorth, 3 EdgeBlock and 3 Bounds pieces in `ServerStorage.MT2Removed.OldEdge`).
  New north world x -5700..6900, z -14900..-1562 (joins the old map along z -1562 for x -2312..3612); 25 invisible boundary
  walls (copies of BoundaryWall, attribute MT2); Map attributes WorldMin / WorldMax; RoadNetwork.WorldBounds in the copy.
  Streaming: StreamOutBehavior Opportunistic, min 256, target 1024.
- **Terrain:** a flat grass plain as the old one (surface -0.2) + a mountain rim along the new edge (150-230 high, 320 wide).
  The seeded dome mountains / hills were built and then REMOVED (user: "stop doing these random weirld looking grass balls").
- **Roads, 52,400 studs** (`Map.Roads.Loop1`, the old highways' look: DP Road Wet deck, painted lines, DP Barrier, lamps every 120):
  - Loop1 34,976 (66 wide): Coast NW corner (node C011) north along x -2000, round by (-4600, -6400), (300, -13800), (5800, -6600),
    back down x 3300 to the Coast NE corner (C169).
  - CrossLink 10,830 (66 wide): L1_JW (-4490, -7572) -> X1_JC (700, -7600) -> L1_JE (5747, -7553). T junctions at grade.
  - CenterLink 6,613 (52 wide, 4 lanes): the Ring's north side at RN_N (359, -1150) through the flat gap in the old mountains to X1_JC.
- **Tunnel** on the east leg through the old north-east mountain: z -1524..-2194 (670 long), a COPY of the game's Coast tunnel
  (`Map.CityStunts.Loop1Tunnel`: curved wall-ride walls, lips, portals, lights), stretched by 170 (user: "use the walls with the lip
  used in the tunnel in this game already", "make sure the hole is poperly made on both sides").
- **Skate park monument** (`Map.Loop1Land.SkatePark`, an arena 1,300 x 1,000 at x -1100..200, z -3900..-2900, a driveway from the
  CenterLink; 936 parts). FOURTH layout (user: "add new and more cohesive assets for people to go left and right ... loops"; "not too
  big fan of dips, also use different assets to make it more cohesive still"; then "Skate park again"). Nothing sunk into the ground.
  The rim: the half pipe's curled wall along all four sides (open at the corners and the entrance). The middle, west from the
  entrance: a fun box (deck 200 x 160, 24 high, an incline on every side and corner) -> the wooden mega jump with a kicker either
  side -> the wall-ride tunnel. Left and right: two banked turns each way into a loop on each side lane, then a half pipe (north) /
  the Ring's wall-ride wall (south), out through the far corners. Copies of the game's own stunt pieces; new: the fun box, the four
  banked turns. Reference: "Midnight Skatepark V1.1.rbxl" (nothing copied out of it). No hoops / props. Not driven by anyone.
- **Trees:** 2,700 in stands beside the new roads and in the open land (`Map.Loop1Land.Trees`: Tree1 60 % / Tree3 40 %, the old
  forest's sizes and palette). breakables.lua re-run: 6,816 breakable units.
- **Road data:** the copy's RoadNetwork has a marked block (558 nodes, 3 chains; old edges keep their indices 1..538);
  ChaseConfig.Traffic.MaxCars 700 -> 1500 (copy only). Traffic.build on it: 872 cars (803 on highways), 1 dropped tour.
- Counts: workspace 34,741 -> about 47,800 parts, 71,323 -> about 101,000 instances.

## Checked by code
Every new chain sampled every 10 studs: a road surface within 0.05 of its level everywhere, nothing standing in a car's way
(5,461 samples, 0 problems). RoadNetwork requires and paths from A1 to X1_JC (78 nodes). Not played by anyone.

## Not done
Quests / people, parkour courses and more monuments along the loop; stunt gates (rings, rewards) and boost pads on the new pieces;
the minimap's baked ground layer (MapData bounds), road names, coins, spawns for the new land; wall riding in the new tunnel
not verified; the rim has gaps beside the old map's north corners (x -2800..-2312 and 3612..4100, invisible wall only).

## Rebuild from disk (each builder is idempotent; run in maptest2's command bar / MCP, edit mode)
```lua
local C = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/%5Bupdate%202%20tree/mt2/common.lua", true))()
return C.run("10_clear.lua", "dry")   -- then "apply" ("undo" puts everything back)
```
Order: `10_clear` apply -> `20_terrain` apply (background, _G.MT2_Terrain) -> `30_tunnel` (needs Map.Roads.Loop1.Tunnel's ZSouth
-1524 / ZNorth -2194 attributes: set them by hand on a fresh file) -> `40_roads` (background, _G.MT2_Roads) -> `50_land`
(background, _G.MT2_Land) -> `55_skate` -> `60_world` "edge", then "net" -> main's `build/map/breakables.lua`.
Files: `layout.lua` (the design: chains, bounds, rim), `common.lua` (loader, refuses any place but maptest2.rbxl).
