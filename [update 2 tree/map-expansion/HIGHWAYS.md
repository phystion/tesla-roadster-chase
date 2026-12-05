# The highways: what the user decided (2026-11-21) and what is built

## The user's words, in order
1. With stage 1's first two bridges standing: **"can you make highways more complex like the highway map -> you dont
   even have it open either"**.
2. On my first proposal (raised rings, spiral ramps, stacked upper decks, a cable-stayed span: what the Highway map's
   stills show), typed into another session and forwarded: **"need more highway merging , doesnt have to be off the
   ground like that though it should be more realistic in a city since the game isnt just a highway our game is the
   entire map"**.
3. Asked how highways should meet streets and each other: **"Ground-level merges"** (highways at street level through
   the cities; an exit lane and a merge lane wherever a street or another highway meets one; raised only over water or
   where one road must cross another; no spiral ramps, raised rings or upper decks).
4. How many: **"Every boulevard + every 2nd street"**.
5. The old Ring's nine exit / merge pairs of 2026-10-27 (switched off that day): **"New roads only"** (they stay off).
6. What else from the Highway map (winding S-bends, a cable-stayed bridge): **"just lane merging onto highways and
   exits like actual highways"**. So: nothing else. The bridges stay as plain as they are.

**So the first proposal (the earlier text of this file: raised decks, spirals, upper decks, landmark spans, winding
lines) is dropped.**

## What the Highway map is (seen in Studio 2026-11-21, look only; pictures in `refs\highway_*`)
S-bends everywhere, stacked and split decks (31 places with two road levels, 5.5 % of its road), interchanges with
spiral and fork ramps, the highway raised between a city's towers, a cable-stayed bridge. Its buildings and ground are
pictures on meshes. What is taken from it: roads never meet a highway square on; they leave it and join it in lanes.

## How it is built: the game's own slip roads
`RoadNetwork.SlipRoads` (made 2026-10-27, off since): per junction side, the highway's kerb lane leaves `exit` studs
before the junction and curves into the road, the road's lane curves out and joins the kerb lane `merge` studs after
it; `build\map\sliproads.lua` lays the lanes along exactly those curves, trims the highway's barrier only where a lane
crosses it, closes the old flat mouth with a nose barrier, paints the lanes' edge lines. Right in / right out: each
junction serves the carriageway on its own side.
- `layout.lua` `W.Slips` -> `60_world.lua` "slip" writes them into `RoadNetwork.SlipRoads` (marked `-- MX SOUTH`; the
  old map's nine stay out) -> `build\map\sliproads.lua` (unchanged) lays them into `Map.Roads.SlipRoads`.
- Numbers: exit 110, merge 110, reach 80 (the old Ring's own). Longer lanes = those three numbers in `layout.lua`
  (`SLIP`), then `60_world` "slip" and the builder again.

## Built in the main place (stage 1, 2026-11-21 10:40-10:46Z, under the lock)
- **The island's ring road has 16 joins to its streets** (it had 6, each a flat mouth with a stop line): avenues 2, 4,
  6, 8, 10 north and south, streets 2, 3, 4 west and east (streets 1 and 5 would meet the ring inside its rounded
  corners). **Each is an exit lane + a merge lane; no stop line, no flat crossing of the ring anywhere.**
- **Both bridges land on the ring the same way,** and the **Halo Bridge leaves Halo City's beltway by an exit and a
  merge lane** (the beltway's barrier, opened 104 wide in the first build, is closed again but for the two lanes).
  The Coast Bridge forks off the Coast highway (its lanes run straight on): unchanged.
- 19 sides: 196 lane pieces, 19 noses, 44 barrier pieces trimmed (80 lengths re-laid; the originals in
  `ServerStorage.TrafficOverhaul2026_10_27_Removed`, the builder's own store), 810 paint strokes.
  `Map.Roads.SlipRoads`: 215 parts, 182 SurfaceGuis. The ring's lamps keep 150 clear of every junction.
- Stop signs on the island: 18 -> 8 (none at the ring). Sidewalk parts 170 -> 180 (broken at every link).
- **AI traffic (the planner on the place's own modules): 1,469 cars, 47 routes, 0 dropped, 0 forced turns;** the old
  routes as before (Ring 97, Coast 174 + 170, beltway 126 + 124), the island's ring 156 + 159, Coast Bridge 120, Halo
  Bridge 91, its streets 105 on 14 routes.
- Checks: 21,447 road surface samples 0 off level, 0 car boxes blocked; all 79 chain ends reached from Downtown;
  border closed. Still: `stills\stage1_exit_merge_boulevard_at_ring.jpg`.

## No breakdown lane (the user, 2026-11-21; built 11:48-11:51Z)
Every highway of this job and of Halo City is 66 wide: six lanes, the barrier at their edge. At each junction the
highway's barrier has a flat opening (half the meeting road + 10) that the slip-road builder's nose fills; the lanes
leave and join through the trimmed barrier beside it. After the rebuild: 385 lane pieces, 19 noses, 44 barrier pieces
trimmed; traffic 1,469 cars, 0 dropped. The numbers under "Built in the main place" above are the 96-wide build's.

## What it does not do (the planner's limits, measured)
- **AI cars do not take the exits or the merge lanes.** Highway traffic is one band per direction that never leaves
  highways; street cars turn round where their street ends. The lanes are for players and police (police routes
  follow the slip curves). Changing that is a change to `Shared/Traffic`.
- A bridge's own AI traffic still turns round 150 studs before each end (two bands of traffic cannot meet: gate G1).
- A junction serves one side of the highway (right in / right out); crossing to the other carriageway is the player's
  own move over the centre line (the game's highways have no median barrier).
- Streets 1 and 5 have no west / east join (the ring's corners).

## Still to judge by eye (the user's)
The lanes' length and curve at speed, the nose at each closed mouth, the Halo Bridge's start beside the beltway, and
whether 16 joins on one ring feel right.
