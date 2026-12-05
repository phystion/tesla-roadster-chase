# maptest2: the compact plan (replaces Loop 1; local copy only, never ported by us)

**Loop 1 is rejected and is NOT in the file.** Studio crashed before the user saved (2026-11-14 ~09:1x local); the file on disk is
the clean copy of the live game. User, after the crash: "this map was not good since the things were spaced too far from each
other and too much open space with nothing going on", "you also didnt add the skatepark from the referneced file". Loop 1's
builders (`layout.lua`, `10_clear` .. `60_world`, `55_skate`) and NOTES.md stay on disk as a record; do not re-run them.

## What is in the file now (built 2026-11-14 by `north_park.lua`; NOT saved by us: the user saves)
- **No new land.** The north wall and its invisible walls moved back 780 studs (z -1540 -> -2320); the west / east walls are
  continued north. The strip behind the old wall is land the map already had: the six existing mountains, their forest, five
  flat gaps between them. Map attribute WorldMin and the copy's RoadNetwork.WorldBounds: z min -2330.
- **Park Road** (`Map.Roads.ParkRoad`, in the copy's RoadNetwork as nodes PR_1..PR_3): 36 wide, 417 long, from the Ring's RN_N
  junction (359, -1150) north to the skate park; the Ring's north barrier and sound wall opened at the mouth
  (the old pieces and 9 trees are in `ServerStorage.MT2Removed.ParkRoad`).
- **The Midnight Skatepark's own pieces at car size** (`Map.NorthPark.Skatepark`, 14 MeshParts exported from
  "Midnight Skatepark V1.1.rbxl" as `skatepark_ref.rbxm`, scaled x4): the floor, the kidney bowl (316 x 263, 35 deep under the
  plaza, a 23-high bank round it; collision set to PreciseConvexDecomposition), the wooden DoubleRamp and InclineRamp, four yellow
  rails (not solid: a car passes), the graffiti wall and the concrete side walls. Plaza x 95..623, z -2005..-1600, open to the
  south where the road arrives. `Map.NorthPark.SkateparkBuilt`: a solid slab under the floor mesh, 6 lamps. Not taken from the
  reference: its court, hoops, DJ sets, buildings, train, bus, boxes, trees, lamps.
- The meshes and textures are another creator's (they load in this Studio); whether they load in the published group game is
  not checked.

## The other gaps (built 2026-11-14 by `strip.lua` on the user's "Yes, fill the gaps"; NOT saved by us)
- **Strip Road** (`Map.Roads.StripRoad`; RoadNetwork nodes SR_*, junction SR_J with Park Road at (359, -1575)): 36 wide, 4,050 long,
  z -1575, x -1100 .. 2950, lamps every 120. Park Road and Strip Road carry no AI traffic (dead ends, `traffic = false`);
  Traffic.build on the copy's network: 500 cars, 0 dropped tours, as before.
- **Soccer** (`Map.NorthPark.Soccer`, gap x -1060..-640): pitch 300 x 460 with painted lines, boards 14 high (open at the two
  south corners), two goals 90 x 30 with nets, a scoreboard over each, a 14-stud ball (light, bouncy, three black bands).
  `Soccer.SoccerBall` is a plain server Script in the model (not one of the game's Services): a ball in a goal counts on that
  goal's board and goes back to the centre; a ball outside the field goes back. Never run by us.
- **Stunt yard** (`Map.NorthPark.StuntYard`, gap x 1200..1750): two loops side by side, the wooden mega jump between them, a
  fun box behind, the half pipe's curled wall on three sides. Copies of Map.StuntPark's pieces; the fun box is new.
- **Jump yard** (`Map.NorthPark.JumpYard`, gap x 2400..2950): the beach's kicker-loop-landing line, a half pipe, the wall-ride
  tunnel, a wooden kicker.
- The mountains' feet were cut back where they stood inside a plaza (stunt yard, jump yard, skate park): vertical rock faces
  at those edges; a few 2-stud lumps remain at the foot of the faces.
- The gap by x -1900 is only 150-250 wide between its mountains: nothing built there.
- Counts: workspace 34,741 -> 35,678 parts, 71,323 -> 72,539 instances.
- Rebuild: `C.run("strip.lua", "road")`, `"soccer"`, `"stunt"`, `"jump"`, `"net"` (after north_park.lua's steps).

## Not done / next
The other four flat gaps in the north strip (about x -2100..-1700, -1150..-650, 1250..1700, 2400..2950) are empty: places for
more monuments close to the Ring. Minimap ground picture, coins and spawns do not know the strip yet. Nothing driven.

## Rebuild (edit mode, maptest2 only)
`C.run("north_park.lua", "edge")` -> `"road"` -> import `skatepark_ref.rbxm` under Workspace.Map -> `"place"` -> `"net"`.
