# Map expansion: the plan (2026-11-21; APPROVED by the user the same day: "Yes, build it"; border "Outside the outer shores"; first region "South island"; names "You suggest names". What is built: NOTES.md)

Picture: `plan_overview.png` (drawn by `tools\plan_overview.py`, which also holds every coordinate below and prints the
lengths). The references and the user's words: `NOTES.md`. The brief: `prompts\map-expansion.md`.

## In short
- The world grows from 13,450 x 4,500 studs to **60,000 x 24,000** (the user's size C), with today's map in the middle.
- **Three new cities** (west, east, and one on an island in the south sea), each inside its own ring expressway, in
  Night City's structure and look, built only from solid buildings the Roadster can drive up and land on.
- **Eight new highways, about 144,000 studs, 98,000 of it as sea bridges**, joining the cities in loops so there are
  always two ways round (the Highway map's shape: loops at the ends, long trunks between). West to east is about
  4.5 minutes at top speed either way.
- **A border in the sea** all the way round: a low sea wall with an unseen full-height block over it. Nothing drives or
  flies past it.
- Built straight in the main place, one region at a time; a region opens only when it is finished, so the place can be
  published between stages. Low-end phones stay the limit: no place may put more round the player than Downtown does.

## My readings of your answers (say if one is wrong)
1. "expand way more ... make it like those" + "halo city is okay": **Halo City stays exactly as built**; the growth is
   everything round it. It is not reworked and gets no sidewalks in this job.
2. "the best is the main city we have in the middle": **Downtown is the standard** for a city street: sidewalks,
   corners, lights at crossings, pedestrians. The new cities are built to it.
3. "theres a boarder in place so players cant goo over the water anymore": **the border stands in the sea outside the
   outermost shores and bridges** (the red line in the picture). The water between the lands, under the bridges, stays
   open: a flying Roadster can still cross it. (The other reading, a wall along every shore so bridges are the only way
   over water, is possible but puts unseen walls beside every bridge; asked below.)
4. No dealership; the garage and bank stay; nothing is copied from the reference maps.

## The world in numbers (today -> planned)
| | Today (measured 11-21) | Planned |
|---|---|---|
| World box | 13,450 x 4,500 | 60,000 x 24,000 (x -22,000 .. 38,000, z -13,000 .. 11,000) |
| Area a player can reach | 60 M studs2 | 976 M inside the border (16x) |
| Land | 52 M | 387 M (mainland 151, west 86, east 104, island 46) |
| Road | 105,289 studs (highway 41,844) | about 478,000 (highway about 231,000) |
| For scale | | Night City 152,000; the Highway map 617,000 |
| Workspace parts | 50,713 | about 108,000 |
| Instances | 103,041 | about 225,000 (the two reference maps: 210,000 and 281,000) |
| Lights | 1,254 | about 3,100 |
| SurfaceGuis (road paint, signs) | 5,024 | about 16,500 |
| AI traffic cars | 832 (cap 900) | set by gate G1 below; aim about 2,400 |
| Parts within streaming range (1,024) | Downtown 14,816; Halo City 4,694 | each new city at most 6,500 |
| Lights within streaming range | Downtown 228 | each new city at most 150 |

## The places
**Cities** (named by the user 2026-11-21: City A = NEON HARBOR, City B = SUMMIT CITY, City C = CORAL KEY; the builders keep A / B / C):
| | Where (ring expressway's box) | Ground | What makes it its own |
|---|---|---|---|
| CITY A, west | x -17,200 .. -12,800, z -3,600 .. 0 | level, a harbour along its east shore | the closest to Night City: the densest towers, a stacked shore expressway over the harbour street, one diagonal avenue |
| CITY B, east | x 28,200 .. 32,800, z -4,100 .. -300 | a ridge 90 high through its middle | streets that climb and drop (your GTA ask), a switchback up the ridge, towers stepping up it |
| CITY C, island | x 5,500 .. 11,000, z 6,400 .. 8,900 | level, sea on every side | one long main strip 5,500 end to end, a shore road, the two bridges from the old coast and from Halo City landing on it |

Each: blocks 500 x 420 between street centres (Night City's are ~370; ours are a little bigger so six solid buildings
fit a block), 66 to 81 blocks, 52,000 to 67,000 studs of street, avenues 52 wide with 4 lanes, streets 36 wide with 2,
sidewalks 12 / 14 as Downtown and Uptown, lights at the avenue crossings (about 20 a city), STOP signs at the rest,
a ring expressway (the game's highway, 96 wall to wall, level crossings with the avenues as at Halo City's beltway).

**Highways** (the game's highway look: 6 lanes, 96 wall to wall, barriers, lamps):
| | From -> to | Length | Of it sea bridge | At 190 studs/s |
|---|---|---|---|---|
| Westway | old Coast highway (-2000, 612) -> City A | 11,100 | 5,000 | 59 s |
| Eastway | Halo City's east junction (10850, 576) -> City B | 17,600 | 8,200 | 93 s |
| North Spur | the Ring's north side (360, -1150) -> the first rock island | 9,400 | 5,100 | 50 s |
| Northern Causeway | City A -> two rock islands (a tunnel through each) -> City B | 50,300 | 43,400 | 4 min 25 s |
| Coast Bridge | old Coast highway (700, 2150) -> City C's north side (6500, 6400) | 7,200 | 5,700 | 38 s |
| Halo Bridge | Halo City's beltway (9800, 2050) -> City C | 4,800 | 3,600 | 25 s |
| Bayshore West | City C -> City A | 22,400 | 14,400 | 1 min 58 s |
| Bayshore East | City C -> City B | 21,600 | 13,800 | 1 min 54 s |
| | | 144,000 | 98,400 | |

Bends of radius 500+; bridges rise to 40 .. 90 over the water and dip again (grades up to 4 %; the Highway map's median
is 2.8 %), a pier every 160, a lamp every 300; the two tunnels are short copies of the game's own tunnel.

**The mainland** grows north to z -5,400, west to x -4,200 and east to x 16,800: rolling hills as round the Midway,
trees in groves, the North Spur and both ends of the Westway / Eastway on it. The old edge walls (west x -2,190, north
z -1,540, east x 11,150) move to ServerStorage when the land behind each opens, as the old east wall did.

**The border:** 137,500 studs round, 75 straight runs. Each run: one low sea wall part (12 over the water, the edge
wall's concrete) and one unseen full-height block (bounds.lua's kind) = about 150 parts for the whole world. The world
bounds, the server's put-back net, the free cam and the flight ceiling follow it.

## What it is made of (no new props, no decoration)
- **Roads, bridges, lamps, signals, signs, sidewalks:** the City 2 builders and `build\map\lib.lua` (same road layer,
  lamp, signal). New: a bridge pier (1 part) and a sidewalk pass for whole grids. Measured cost of Halo City's roads:
  0.074 parts, 0.010 lights and 0.030 paint SurfaceGuis per stud of road; used for the table above.
- **Buildings, all solid, all RideWall:** (1) the game's pack buildings (26-29 parts) and `L.building` towers as in
  Downtown and Halo City; (2) **a new night tower in Night City's style, made the same way:** one solid body, a lit
  window grid on its street faces that comes on at night (one SurfaceGui a face, tag NightLight), thin light lines on
  edges and crown, a roof box: about 10 parts, 60 .. 420 tall, foot at the ground (the 11-18 foundation rule on
  slopes). About 1,250 buildings in all, about 20,000 parts. **One sample block is built first for you to look at
  before any city is filled.**
- **Land:** terrain by the City 2 terrain builder (a height function per region), 5,100 land tiles of 256 (City 2 was
  696) and about 11,500 flat sea tiles. Trees: the game's own, in groves, about 800 a landmass, no shadows.

## Gates: measured before the thing they decide is built (each can change the plan; you are told the number)
- **G1 AI traffic: PASSED 2026-11-21 (NOTES.md).** The game's planner on today's roads + the whole planned network:
  69 routes, 0 dropped, 1.5 s of CPU (today 0.6). It holds only with this rule: **a trunk highway's traffic stops 150
  studs before each end and turns round there; ring expressways are closed loops; no band of traffic meets another**
  (a flat join between two highways with traffic empties both). Unthinned the planner puts 5,113 cars on it: the long
  trunks get their own thinner spacing before stage 2 (a small change in `Shared/Traffic`, measured first). Stage 1:
  about 1,424 cars, cap 1,600.
- **G2 Terrain.** 20 tiles are timed first; the full write runs in the background in slices, never while someone is
  play-testing in that Studio.
- **G3 Maps.** The world map and minimap are checked at 60,000 x 24,000 (road frames, zoom, fit) before stage 1 ends.
- **G4 Look.** The sample block (above) and 600 studs of sample bridge: your eyes, before the rest.

## Stages (each is built, checked by code, noted in CLAUDE.md, and leaves the place publishable)
0. **Groundwork:** `layout.lua` from the picture's numbers (height function, chains), the gates G1-G3, the night tower
   and the bridge kit, the sample block and bridge (G4).
1. **South:** Coast Bridge, Halo Bridge, the island, City C, the south border. Smallest region, nearest Downtown; it
   proves the bridge, the city kit and the border.
2. **East:** the mainland's east part, Eastway, the east land, City B, the east border; the old east wall goes.
3. **West:** Westway, the west land, City A, the west border; the old west wall goes.
4. **North:** the mainland's north part, North Spur, the Northern Causeway and its two rock islands, the north
   border; the old north wall goes.
5. **Bayshore West and East** (the south trunk; can be dropped if the map is big enough by then).
6. **Quests:** two or three per new city in the game's own structure (tokens, rings, a delivery, a chase), and one of
   its own where the place gives one (a bridge run; the ridge climb). They go in with each city's stage.
Within a stage the order is City 2's: clear -> terrain -> road data -> roads -> signals and signs -> sidewalks ->
buildings -> border and bounds -> traffic check -> trees -> map data and names -> breakables -> ride walls -> checks.

**How it is run:** I plan and check; Opus 5.5 subagents at max effort write each builder from a written contract and
I read every line before it runs (your rule for this job). Every write to Studio or `src\` is under
`build\PORT_LOCK.txt` with undo waypoints; nothing is saved or published by me; no heavy pass while a play test runs
in that window. Each builder is re-runnable with dry-run and undo, and records what it moved.

## Everything that follows the new land (ticked off per stage in NOTES.md)
`RoadNetwork` (nodes, chains, Signals, WorldBounds, sidewalk widths, districts), `ChaseConfig.Traffic` (cap, roads
without traffic), `UI/MapData` + `MinimapPOI` districts + `MapRoadNames` (+ the originals in
`ServerStorage.MT2Assets.MapOriginals`), `Map.EdgeWall` / `EdgeBlock` / `Bounds`, WallFaces never-climb names, terrain
and sea level, NightLight tags, breakables, the ride-walls pass (`80_ridewalls`, never the stock one), safe zones,
TELEPORT TO ROAD, police routes and helicopter heights over the new towers and bridges, the free cam's range, coins
and money drops, pedestrians (new sidewalks join the walk graph by themselves; the number of people is PedConfig's,
which another session is editing now: agreed with it at that stage). Races and missions that exist: untouched.

## Checks by code before you are asked to drive a stage
Road surface samples (0 off level, 0 car boxes blocked); every chain end reachable from Downtown with the drive time;
`Traffic.build` (cars, routes, 0 dropped, time); pedestrians' plan valid on the bigger graph; no building in the
ground or floating; **every building solid: rays from above hit its roof, rays along streets hit its walls (the test
that found 0 solid towers in Night City)**; overlaps and coplanar faces 0; parts and lights within 1,024 of every city
centre against the table; the border closed (a walk round it finds no gap); map bounds; before / after counts.

## What nobody will have seen until you drive it
All of it: I check by code and edit-view stills only. Most of all: how long empty bridges feel at speed, the night
towers' look by day, traffic density on the trunks, far cities appearing (the map streams 1,024 studs round the
player, so a city shows up as you arrive, not from across the sea), phones, a live server.

## Open, for your answer
- The border's reading (point 3 above).
- Which region first (I suggest the south: stage 1).
- Names for the three cities.
- Whether Bayshore West / East stay in (they are a third of the bridge length).
