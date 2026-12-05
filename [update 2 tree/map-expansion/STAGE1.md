# Stage 1 (SOUTH): the design in numbers (2026-11-21). The contracts in `contracts\` build exactly this.

Region: the south sea, the SOUTH ISLAND, CITY C on it, the COAST BRIDGE and the HALO BRIDGE, the south border.
Everything is in world studs; +x east, +z south; y: road tops are the game's `W.TOP` 0.4 over their node's y.
World constants as City 2's (`..\city2\layout.lua`): TOP 0.4, SURF -0.2 (visible ground of the plain), SEA -3,
FLOOR -22 (sea floor).

## What stands there today (measured 11-21, read only)
- Sea (terrain water) from x -2,768 to 11,408, south to z 3,580 (old map) / 3,740 (east of x 4,000); nothing beyond.
- The south shore is the straight line z 2,290. World bounds: invisible walls at x -2,312 / 11,162, z -1,562 / 2,962
  (`Map.Bounds.BoundaryWall`, 1,020 tall, 24 thick, pieces under 2,048 long).
- The Coast highway's south side is beach + boardwalk + harbour from x -1,700 to 3,000 (nothing may be cut there).
  **Clear:** its south-east corner. Coast nodes: C149 (2980, 0, 2150), **C150 (3000, 0, 2150)** = where its bend north
  begins (radius 300: C151 (3058, 2144), C152 (3114, 2127), C153 (3166, 2099), C154 (3212, 2062), C155 (3249, 2016)).
  East of it along z 2,150: level ground (terrain y -0.2) to x 5,000, 25 parts in the box x 3,100..3,600, z 2,080..
  2,280 (the Coast deck's own Parts / Wedges, 1 highway lamp, 6 pine trunks), 3 pine trunks to x 4,100, 1 tree after.
- Halo City's beltway, south side: z 2,050, straight from C2BS_27 (9676) to C2BS_41 (7863); **C2BS_33 (8900, 0, 2050)**
  is mid-way between the two link mouths (C2G8370_2050, C2G9430_2050). At (8900, 2050): 2 decks, 4 barriers, 1 highway
  lamp; south of it to the shore (240 studs): nothing.

## Land and sea
- **Terrain area written:** x -3,072 .. 16,384, z 3,584 .. 11,264 as new tiles of 256 (the old sea's last 4 studs at
  z 3,580 / 3,740 are joined: the builder starts at z 3,584 west of x 4,096 and at z 3,744 east of it, and never
  rewrites a tile that holds land today). Sea tile = sand floor at FLOOR + water to SEA (City 2's two FillBlocks).
- **The island** (polygon, corners rounded with radius 500; a sand beach 36 wide sloping to -4.6, then to FLOOR over
  114, as `W.height` does for City 2's shore): (1800, 6900) (3200, 5700) (8000, 5500) (13000, 5800) (14600, 7300)
  (13200, 9500) (7500, 9900) (3000, 9300). Ground: level at SURF everywhere (City C is the level one); Pavement
  inside the grid's box, Grass elsewhere, Sand within 14 of the shore.
- No trees in stage 1 (groves come with the trees pass after the user's look).

## Roads (all in `W.Chains`, root `"MXSouth"` -> `Map.Roads.MXSouth`)
- **CRing** (the island's ring expressway): the game's highway, **96 wall to wall, 6 lanes in the data (66)**, speed
  95, y 0, closed loop, clockwise from its north-west corner; box x 5,500 .. 11,000, z 6,400 .. 8,900, corner radius
  600; lamps every 220. A named node and an opening in the INNER barrier (half 26) at each link; an opening in the
  OUTER barrier (half 52) at each trunk mouth.
- **The grid** inside it, inset 320: avenues (north-south) at x = 5,820 + 486 k, k = 0..10; streets (east-west) at
  z = 6,720 + 465 k, k = 0..4. **Avenues 3 and 7 (x 7,278 and 9,222) and street 2 (z 7,650, "the Strip") are 4-lane
  boulevards, 52 wide, speed 70; the rest 2-lane streets, 36 wide, speed 55.** Sidewalks: 14 on the boulevards, 12 on
  the streets (`sidewalk =` in the road data, `district = "CityC"`).
- **Links** (4-lane, 52): avenue 3 and avenue 7 on to the ring's north (z 6,400) and south (z 8,900) sides; the Strip
  on to its west (x 5,500) and east (x 11,000) sides. Six links, each 320 long, a STOP line at the ring.
- **Lights** at every crossing where a boulevard is involved: 19 crossings (11 on the Strip, 5 on each of avenues 3
  and 7, less the two shared). STOP signs at every other crossing's minor approaches (as Halo City's outer streets).
- **COAST BRIDGE:** (3000, 2150) = node C150 -> east to (3900, 2150) -> bend (radius 600) -> (6500, 5200) -> bend ->
  south to the ring at (6500, 6400). 6,108 long. Highway, 96 wall to wall. Its deck starts where it is clear of the
  Coast highway's own deck (about 250 along; the bend's outer barrier is opened there). **Its first 450 studs and
  its last 150 carry no AI traffic** (their own chains in the road data).
- **HALO BRIDGE:** (8900, 2050) = node C2BS_33 -> south to (8900, 2700) -> bend -> (8250, 5400) -> bend -> south to
  the ring at (8250, 6400). 4,427 long. **Its first and last 150 studs carry no AI traffic.** The beltway's outer
  barrier is opened 52 each side of x 8,900.
- **Bridge profile (both):** level with the road it leaves for the first 200; climbs at up to 4 % to a level top
  **60 over the sea (y 57)**, a dip to y 40 at the middle of the crossing and back to 57 (the Highway map's rising
  and dipping decks), down at up to 4 % to y 0 at least 150 before the island's shore; eased over 60 studs at every
  change of grade; a node at most every 150 on straights, 80 in bends, 60 where the grade changes. Raised
  (`raised = true`), piers every 160 (`pierStep`), deck lamps every 300 (`deckLamps`), barriers both sides.

## AI traffic (gate G1, NOTES.md)
Stage 1 measured on the game's planner: 1,433 cars (today 832), 42 routes, 0 dropped, 0.8 s of CPU. The ring is a
closed loop of highway (151 + 155 cars); each bridge is its own route turning round short of its ends (114 and 89);
the island's streets 97 cars on 12 routes; every old route as today. `ChaseConfig.Traffic.MaxCars` 900 -> 1,600.

## The border for stage 1 (`Map.Bounds` + a visible sea wall)
Polyline, in the sea: from the old west bound (-2312, 2962) -> (-2312, 4600) -> (900, 9900) -> (2500, 10700) ->
(13500, 10700) -> (15400, 9900) -> (15400, 6400) -> (11162, 3000) -> (11162, 2962) = the old east bound.
(Stage 3 / 5 move its west and east ends out; the middle stays.) Per straight run of at most 2,000: one unseen
wall as `bounds.lua`'s (Transparency 1, CanCollide, CanQuery / CanTouch off, no shadow, 1,020 tall from y -60),
and in front of it (inside) one visible sea wall part: concrete (`C.WALL`), 6 thick, from the sea floor to 12 over
the water. The old south bound's 7 pieces (z 2,962) move to ServerStorage.MXRemoved (attribute MXParent).
`RoadNetwork.WorldBounds` and the Map attributes WorldMin / WorldMax become x -2,300 .. 15,412, z -1,550 .. 10,712.

## Buildings (City C): after the user has seen the sample block (gate G4)
Each block (between street centres 486 x 465; inside the sidewalks about 436 x 421) holds lots along its four street
sides. Kinds, all solid, all tagged RideWall, bases at the ground: the game's pack buildings (26-29 parts), `L.building`
towers, and the new night tower (about 10 parts). Limits: at most 6,500 parts and 150 lights within 1,024 studs of
any point of the island (Downtown today: 14,816 / 228).

## Checks before the user is asked to drive (each a number in NOTES.md)
Road surface samples 0 off level / 0 car boxes blocked; every chain end reached from Downtown; Traffic.build as above;
the pedestrians' plan valid; every building solid from above and from the street; no overlaps; parts / lights within
1,024; the border closed; Studio = disk for every script touched.
