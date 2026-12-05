# Contract Z: one city's structure, reworked (2026-11-22). Z1 = NEON HARBOR, Z2 = JACKPOT CITY.

Read `contracts\_COMMON_2026-11-22.md` first; its rules bind you. MX = `[update 2 tree\map-expansion\`. Your prompt
says which city is yours; the section for the other city is not yours and another agent is writing it now.

## The problem, measured
Every new city is a rectangular street grid inside a rectangular ring, filled from one catalogue with buildings
only along the street fronts: footprints cover 28 .. 34 % of each city's box, the block interiors are empty
(`MX\reports\open_space_2026-11-22.txt`). The user: "cities seem strcturally basic", "roads of cities can be more
complex, not just a copy of the main layout pasted, moreunique buildings layouts, remember i gave you referenced
things like the night city with its complex city layout", "cities need more diversity".
The Night City reference (NOTES.md lines 98-112; plan picture `MX\refs\nightcity_plan_6studs_px.png`, stills
`MX\refs\nightcity_*.jpg`: LOOK at them): a ring expressway, a grid BENT to the shore, a diagonal avenue, a STACKED
multi-level interchange and a shore expressway on a deck over the street below, slip roads everywhere, towers
packed close. Take the structure, never its meshes (none is solid).

## The rule that keeps this affordable: ADD, do not tear down
Quests, banks, stores, stunt pieces, sidewalks and lights stand on today's streets. So:
- Every standing chain keeps its nodes, names and positions. You ADD chains, and you may CLOSE a street stretch
  (turn it into a plaza, a park or a superblock) only where nothing depends on it; list what you checked: quest
  people and gates (`Shared/Missions/Places` in `src\`, the `MX QUESTS` blocks), the lots in `57_fill.lua`
  `TAKEN`, the banks, `62_roadstunts` pieces on the ring's outer side, slip sides, signals.
- Fill buildings a new road or place crosses are MOVED to `ServerStorage.MXRemoved.<your folder>` by your builder
  (undo puts them back), never deleted. Quest people stand on sidewalks: none may lose its sidewalk or get a road
  within 6 studs.

## What "structurally richer" must contain (your design within these; say what you chose and why)
1. **Roads on more than one level.** At least one elevated road through or along the city on a deck with piers
   (as the sea bridges are built: `40_roads.lua` and the layouts' height data), reached by ramps of at most 10 %,
   16+ studs clear over any road below, with at least two places where it crosses over streets; one real
   interchange where it meets the ring road or a trunk (exit + merge lanes by the slip-road path where it joins a
   highway).
2. **Streets that are not the grid.** Curved or bent streets, at least one more diagonal or crescent, one
   roundabout or circus with something in its middle, lanes and alleys through the long blocks (narrow, where the
   road kinds allow), short streets ending in a court. The result must not read as a regular grid from above:
   show it in your plan picture beside today's.
3. **Blocks that differ.** At least five block recipes used in different districts, e.g. a courtyard block (a
   ring of buildings round a paved court a car can enter), a podium with towers on it (drivable podium roof by a
   ramp: car parkour, each hop inside the game's reach rules or no hop at all), a market street of small fronts and
   crashable stalls, a parking deck with ramps to its roof, a plaza with a landmark, a park, a water basin or
   canal with small bridges. Interiors of blocks get used: lanes, courts, inner rows.
4. **Districts.** Three or four named districts in the city, each with its own recipe mix, heights and dressing,
   and one landmark each that can be seen down a street (made from parts by your code or from the catalogue,
   solid). Names are yours (plain, no real brands); they are not put on the map unless the planning session
   decides so.
5. **Budget:** at most 20,000 parts and 250 lights added; within 1,024 studs of any point of the city at most
   12,500 parts and 165 lights in all (today: Neon Harbor 6,630 / 107, Jackpot City 6,936 / 124). Lights only
   where a street lamp or a landmark needs one; neon by material, not by light.

## Z1: NEON HARBOR (region "west"; YOURS: `layouts\west.lua`, new `71_structure_NH.lua`, `tools\z1_*`)
The user's theme: New York; the closest to Night City. Standing: the ring road (box x -15,300 .. -10,900,
z -3,600 .. 0), 8 avenues x 11 streets of long narrow blocks, a central park, one diagonal avenue, three dock
roads, `FillNH` 403 buildings (style "harbor"), 542 palms, the Westway's sea bridge on the ring's east side, two
stunt pieces on the ring, people NIKO (-11196, -1060) and OPAL (-13345, -1950), quests CARGO SPILL (tokens on the
dock roads), BROADWAY (a ring gate over each stretch of the diagonal), LIGHTS OUT. Ideas that fit (not a list to
tick): a shore expressway on a deck over the dock-side avenue with a stacked junction at the bridge's landing;
finger piers with roads out over the water; alleys through the long blocks with inner rows; a second, shorter
diagonal making a square where it meets the first; an underpass under the park only if you can prove no terrain
ends over a road.

## Z2: JACKPOT CITY (region "main"; YOURS: `layouts\main.lua` INSIDE Jackpot City's box only (the Strip x 400,
## z -7,400 .. -4,200 and its side streets; the towns and trunks are not yours), new `71_structure_J.lua`, `tools\z2_*`)
The user's theme: the Las Vegas strip in a desert. Standing: the Strip and its side streets (no ring road), the
Mesa Road and North Spur beside it, `FillJ` 133 buildings (style "strip"), 282 palms, the bank at (360, -5626),
people ACE (433, -5923) and DICE (1021, -5513), quests CHIP RUN, HOT STREAK, NEON MILE (ten ring gates over the
Strip), LONG ODDS. Ideas that fit: the Strip as a divided boulevard with a planted median and a circus at each end;
resort superblocks with a forecourt loop drive and a parking deck whose roof is reachable; an old-town street under
a lit canopy the car drives beneath; a narrow elevated loop for cars round the resorts (the monorail idea, as a
road); back lots and motel courts toward the desert.

## How it is built (you prepare; the planning session runs it under the lock)
- Roads: added to your layout file so the standing builders lay them (`40_roads`, `60_world` "net" / "slip",
  `45_signals`, `50_sidewalks`, `75_map`): give the exact order, and prove offline that everything that stands
  comes out of the changed layout unchanged (chain by chain: same nodes, same parts plan).
- Everything else by your own `71_structure_<tag>.lua` (dry / apply / undo / check, one mode per kind of thing if
  that makes lock takes shorter). Do NOT edit `57_fill.lua` or any other shared builder (the other city's agent
  and the side-roads agent are working beside you): load what you need from it read-only, or carry your own copy
  of the few functions you use, and say what the planning session must add to `80_ridewalls.lua`'s list.
- Offline checks with real counts: layout loads in lune; no chain crosses another except at a declared junction;
  ramps' grades; deck clearances; new roads against every quest spot, gate, TAKEN lot, bank and stunt piece; every
  new building clear of every road and sidewalk by footprint; counts for the densest 1,024 circle; the reach rules
  for any car hop you rely on (`build\tools\` and `[UPDATE TREES\heist\` hold `world_reach`: find and use it).
