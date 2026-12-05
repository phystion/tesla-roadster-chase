# Contract E: the MAINLAND's frame (a region switch for the builders; land, sea, highways, Jackpot City's and three towns' streets, road data, border, checks)

You write Luau builder scripts for Roblox Studio. You do NOT run them: the planning session reads every line, runs them
in Studio itself and fixes what running shows. So write code that is correct by reading, small, and plain.

Project root: `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape` (game "Tesla Roadster Chase").
Work folder: `[update 2 tree\map-expansion\`. **Read first, in this order:** `HANDOVER.md`; `contracts\A_frame_roads.md`
(**its "Rules that hold for everything" hold here word for word**, with `MX = "main"` and the folders named below);
`reports\A.md`; `HIGHWAYS.md`; in `NOTES.md` the sections "GATE G1", "THE USER'S ANSWERS ON THE HIGHWAYS", "NO
BREAKDOWN LANES: DONE", "AFTER THE SHOULDERS" and "SECOND SESSION"; `tools\frame_overview.py` (the approved world
picture's numbers); then every builder of this folder you generalise, all of each (`common.lua`, `layout.lua`,
`10_clear.lua`, `20_terrain.lua`, `40_roads.lua`, `60_world.lua`, `70_border.lua`, `90_check.lua`), and City 2's that
they run (`[update 2 tree\city2\common.lua`, `layout.lua`, `20_terrain.lua`, `40_roads.lua`, `60_world.lua`,
`90_check.lua`), `build\map\sliproads.lua`, and `src\Shared\RoadNetwork.lua` (how `node`, `chain`, `SlipRoads`,
`Signals`, `WorldBounds` are written; the blocks `-- CITY2` and `-- MX SOUTH`). `CLAUDE.md` in the root is 1.7 MB:
never read it whole; grep it.

## What the user approved (2026-11-21)
The world is 60,000 x 24,000 with Downtown at its exact centre. This contract is the MAINLAND: the land round the old
map and Halo City, grown west, north and east, with JACKPOT CITY (a Las Vegas strip in a desert, north of Downtown),
three towns of houses, and the land parts of the new highways. Frames only: land, sea, roads, road data, border. No
buildings, no props, no tunnels (a later contract covers the cuttings you make with tubes), no sidewalks, signals or
signs (the city-kit builders do those from your data).
**Halo City (City 2) is being moved by another builder (`35_halo_move.lua`, contract D, another agent: never edit it)
by T = (+2,048, 0, -5,120).** After it: node `C2JW` is at (8998, 0, -4544), `C2BS_33` at (10948, 0, -3070), the
Midway ends at a new node `C2MW_61` at (6950, 0, 576). Your layout names those three as existing nodes.

## Facts measured in the main place (2026-11-21, read only)
- Terrain today, in 256 tiles: land from x -2,816 to 11,520 and z -2,560 to 2,304; south of z 2,304 the sea (floor
  -22, water to -3) down to z 3,600 west of x 4,000 and 3,744 east of it, then stage 1's sea and island to z 11,264
  (x -3,072 .. 16,384). **Nothing at all** west of x -2,816, north of z -2,560, east of x 11,520.
- **Backdrop mountains stand outside the old walls:** 100+ high in the band x -2,816 .. -2,300 down the old map's west
  side and in the band z -2,560 .. -1,792 along its north side (x -2,816 .. 3,600), with level gaps between them;
  City 2's hills (up to ~50) along z -2,560 .. -1,600 for x 4,800 .. 11,300. The old walls: `Map.EdgeWall` (1,314
  instances), `Map.EdgeWallNorth` (246), `Map.EdgeBlock` (16), `Map.Bounds` (33) along x -2,190 / -2,312 (west),
  z -1,540 / -1,562 (north), x 11,150 / 11,162 (east). Wherever this contract says the old walls, all four folders
  are meant.
- Along the lines (deck corridors read in the place): the North Spur's (x 320 .. 400) is level ground from the Ring
  to where the terrain ends at z -2,400, between two backdrop mountains, with 11 Forest trees and the north wall in
  it; the Halo Spur's (x 10,948) crosses City 2's hills, up to 30 high, between z -2,400 and -1,600.
- City 2's slab (its `W.Slab`): x 4,000 .. 11,424, z -2,400 .. 3,744. Its beltway today: box x 6,950 .. 10,850,
  z -1,050 .. 2,050 (`W.Belt`, `W.beltD` in its layout).
- The file relay serves the project root at `http://127.0.0.1:58761/` (how `C.fetch` loads these files).

## 1. The region switch (so one set of builders builds any region)
- `layout.lua` becomes a loader: region = `_G.MX_REGION` or `"south"`; it runs `layouts\<region>.lua` and returns its
  `W` with `W.region` set. **Move today's `layout.lua` to `layouts\south.lua`** with one change (section 6). With
  `_G.MX_REGION` unset every south builder must do exactly what it does today.
- Per region, from `W` (south's values = today's): `W.root` (`"MXSouth"` | `"MXMain"`), `W.label` (`"MX South"` |
  `"MX Main"`), `W.tag` (`"south"` | `"main"`: the value of attribute `MX`), `W.net = { name = "MX MAIN", after =
  "-- MX SOUTH END", prefix = ... }` for `60_world`, record folders under `ServerStorage.MXRemoved` named per region
  (`Terrain` stays south's; main's are `MainTerrain`, `MainBeds`, `MainBounds`, `MainWalls`, `MainCuts`), progress
  tables `_G.MX_<Name>` unchanged. `common.lua` reads them; no builder hard-codes "south" any more.
- Before you edit a file of this folder copy it to `pre\before_regions\<name>`. City 2's files: only options whose
  default leaves City 2's and south's runs unchanged, each first copied to `pre\city2_regions\<name>`.

## 2. `layouts\main.lua`: the mainland as data (same shape as south's `W`; every number below is world studs, +x east, +z south)
**Land.** `W.sdf` = signed distance to this polygon, corners rounded with radius 600 (south's method):
(-9000, 2290) (-9800, 300) (-9200, -2200) (-6500, -4200) (-4200, -6900) (-1600, -8400) (-900, -9500) (1500, -9500)
(2200, -8400) (6500, -8200) (12300, -7800) (14600, -5800) (14600, -2500) (14200, 2290). Its south side is the old
shore line z 2,290 carried west and east. Beach and sea floor outside it as south's island.
**What is written** (`W.Slabs`): x -11,008 .. 15,616, z -10,496 .. 3,744 less what holds terrain today, plus the strip
x -11,008 .. -3,072, z 3,744 .. 5,120 (sea). A tile that holds terrain today is kept whole (south's rule), with two
exceptions, each its own mode of `20_terrain.lua`:
- `"reshape"`: Halo City's OLD ground, the tiles within 520 of the old beltway (City 2's `W.beltD` <= 520) and east
  of x 6,400, are written again with this layout's height (the terraced hill goes; run by the planning session after
  the city has moved). No record is kept: its undo is City 2's own terrain builder (say so in the report).
- `"cut"`: section 4.
**Height and material** `W.height(x, z)`, in this order:
1. Sea: outside the land as south's (beach 36 wide to -4.6, then to the floor over 114).
2. **Halo City's new ground:** where City 2's `W.beltD(x - 2048, z + 5120) <= 500`, the height and material are
   exactly City 2's `W.height(x - 2048, z + 5120)` (load `[update 2 tree\city2\layout.lua` once; its terraces, its
   benches under its roads, its paved core); from 500 to 800 a smooth blend into rule 5. (The shift is whole tiles
   and puts that 500 just north of today's terrain, which ends at z -2,560: no tile of today's is involved.)
   Outside the beltway's own deck (`beltD > 45`) this layout's deck corridors (rule 3) win over it.
3. Under and beside this layout's decks (`W.roadGap < -5`): bare Ground 1.2 under `W.SURF`, as south's; within 90 of
   a deck's edge the ground is level at `W.SURF`.
4. Level pads at `W.SURF`: Jackpot City's box grown by 150 (material Sand; Pavement inside the box), each town's box
   grown by 80 (Grass), the north cape (x -900 .. 1,500, z -9,500 .. -8,600).
5. Elsewhere rolling hills: a smooth noise of your choosing in City 2's `W.hills` manner, 0 at 90 from any deck edge
   and at the pads' edges, full from 350; up to 45 high on grass; in the DESERT polygon ((-2600, -3300) (-3300, -6300)
   (-1500, -8000) (2000, -8000) (3900, -6500) (3600, -3500) (1500, -3100)) material Sand and at most 12 high (dunes);
   Sand within 14 of the shore. Never below `W.SURF` on land.
6. **The seam with today's terrain** (in `20_terrain.lua`, at apply time, because only Studio knows the old heights):
   for a new tile that touches a tile holding terrain today, read the old terrain's top along the shared edge (every
   16 studs) and add to rule 5's height that edge height falling off smoothly to 0 over 320 studs, so a backdrop
   mountain cut by the old edge runs out as a hill instead of ending in a wall. Deck corridors (rule 3) win.
**Roads** (all at y 0; highways `kind = "highway", width = 66, lanes = 6, speed = 95`, lamps every 300, G1's rule: the
first and the last 150 studs of each highway are their own chains with `traffic = false`; bends by south's `fillet`,
radius 600, straights cut at most 300 apart; node name prefixes in brackets):
- **EASTWAY [MXEW_]:** from existing node `C2MW_61` (6950, 576) due east along z 576 to (11400, 576), then (13000, 300),
  ending at (14150, 120), 150 short of the east shore (section 5). Named nodes on the straight at x 7,900 (the east
  town), x 8,900 (the Halo Bridge) and x 10,948 (the Halo Spur). It continues the Midway: its first deck piece starts
  at the node, the Midway's width, no stop line.
- **HALO BRIDGE NORTH [MXHN_]:** (8900, 576) south to south's node `MXHB_01` (8900, 2050) (section 6); `traffic = false`.
- **HALO SPUR [MXHS_]:** (10948, 576) due north to existing node `C2BS_33` (10948, -3070).
- **MESA ROAD [MXMR_]:** existing node `C2JW` (8998, -4544) -> due west to (7200, -4544) -> (4600, -5480) -> due
  west to (1300, -5480) =
  Jackpot City's east back street, where it ends flat at a junction with lights. At `C2JW` it arrives as the Midway
  did before the move (City 2's beltway has the opening and the flat junction there): read how City 2's layout ends
  the Midway and do the same.
- **NORTH SPUR [MXNS_]:** from the old Ring's north side at (360, -1150) (find that node's name in RoadNetwork; if no
  node stands there, say so and use the nearest on the straight) -> (360, -3500) -> (-700, -4300) -> (-700, -7900) ->
  (300, -8700) -> ending at (300, -9100) on the north cape.
- **WESTWAY [MXWW_]:** from the old Coast highway's west side (the straight x -2,000) at the node nearest z 1,150
  (it must lie in z 1,050 .. 1,250: measured, that band alone has neither a backdrop mountain nor a stunt course west
  of the highway; at z 612, the plan's first point, a wall-ride course and a 190-high mountain stand) -> due west
  along that node's z to x -4,000 -> (-5400, 0) -> due west along z 0 -> ending at (-9400, 0), short of the west
  shore. A named node at x -6,800.
- **JACKPOT CITY** (district `"Jackpot"`, node names `MXJ_<x>_<z>` like south's `MXC_`; WIDE = south's boulevard 52 /
  4 lanes / 70, NARROW = south's street 36 / 2 lanes / 55; `PEDS = false` as south, sidewalk widths 14 / 12 in
  `W.Grids` only): the STRIP at x 400 from z -4,200 to -7,400 (WIDE); a west frontage street at x -300 and an east
  back street at x 1,300 (NARROW), same span; six cross streets at z -4,200, -4,840, -5,480 (WIDE), -6,120, -6,760,
  -7,400 from x -300 to x 1,300; chains split and trimmed as south's grid (one chain per avenue through its
  crossings, one per block of a cross street). Links from the frontage street on to the North Spur (x -700) at
  z -4,840, -5,480, -6,120, -6,760, each by an exit and a merge lane. Lights where the Strip or the WIDE cross street
  is involved; the rest get stop signs from the kit.
- **THREE TOWNS** (district `"TownWest"` / `"TownEast"` / `"TownNorth"`; all NARROW; node names `MXT<W|E|N>_<x>_<z>`):
  each a main street from its highway (an exit and a merge lane there) through the town's middle, and residential
  streets across it every 200 with one street along each long edge, in a box 1,200 x 800:
  west: box x -7,400 .. -6,200, z 200 .. 1,000, main street x -6,800 from the Westway (z 0) south to z 1,000;
  east: box x 7,300 .. 8,500, z 800 .. 1,600, main street x 7,900 from the Eastway (z 576) south to z 1,600;
  north: box x 700 .. 1,900, z -3,500 .. -2,700, main street z -2,950 from the North Spur (x 360) east to x 1,900.
  (The user: "if you make a neighborhood make it so you can crash into fences": props come later; leave each
  residential street 36 wide with 60 clear on both sides for yards.)
- `W.Slips` for every place a road or highway meets a highway (south's `SLIP` numbers), `W.Signals`, `W.Grids` = a
  list of what the kit needs per grid (south's `W.CityC` shape; add south's as `W.Grids[1]` there too, keeping
  `W.CityC`), `W.Existing`, `W.Bounds` = x -10,712 .. 15,412, z -10,312 .. 10,712, `W.OldBounds` = south's `W.Bounds`.
- Assert in the layout: every junction on a highway lies on a straight, 50+ clear of any bend; no two decks of this
  layout overlap except at their shared nodes; no deck of this layout comes within 40 of an existing road's line other
  than at its named start (give the existing lines you need as data read from `src\Shared\RoadNetwork.lua`, or say in
  the report that this check is left to the Studio dry run).

## 3. `10_clear.lua` (region main)
What stands in the new decks' beds on today's land: trees, lamps, barrier pieces of the Ring's north side and the
Coast's west side where the North Spur and the Westway leave (openings as the Halo Bridge's at the beltway: read how
south's does it), Halo City's leftovers on its old ground along the Eastway and the Halo Bridge North (trees of
`Map.City2Land.Woods`), and whatever of the old walls stands in a bed. Moves to `ServerStorage.MXRemoved.MainBeds`,
never destroys; "dry" lists each thing with its path and place, and, per bed, the tallest thing or terrain found over
the deck's line (so the planning session sees a mountain in the way before it applies).

## 4. The cuttings (`20_terrain.lua` mode `"cut"` / `"cut-undo"`)
Where a new deck crosses terrain that stands today (the North Spur through the band north of the Ring, the Westway
through the band west of the Coast, the Eastway and the Halo Bridge North over Halo's old ground after "reshape"):
clear the terrain over the deck to 40 above it, across the deck + 14 each side, with side walls sloping out 1 : 1
above 12, and write the bed under the deck as rule 3 does. Before clearing, each stretch's voxels are kept with
`Terrain:CopyRegion` as a TerrainRegion under `ServerStorage.MXRemoved.MainCuts` (named by chain and index, attribute
`Corner` = where to paste it), so "cut-undo" pastes every one back. "dry" gives per stretch its length and the volume
it would clear.

## 5. `70_border.lua` (region main) and the trunks' open ends
- `W.Border`, closed: (900, 9900) (2500, 10700) (13500, 10700) (15400, 9900) (15400, 6400) (15000, 2900)
  (15400, -2500) (15400, -6200) (12600, -8700) (6500, -8900) (2700, -9100) (1800, -10300) (-1200, -10300)
  (-2000, -9200) (-4900, -7500) (-7200, -4900) (-10000, -2700) (-10700, 300) (-9600, 3300) (-2312, 4600). The first
  five points are south's own (kept where they stand).
- "apply": every border piece any region of this job laid (attribute `MX`) that is not on the new line is removed;
  the new line's runs are laid as south's are; the OLD walls that the new land opens are taken out to
  `ServerStorage.MXRemoved.MainWalls` with `C.takeOut`: every part of `Map.EdgeWall`, `Map.EdgeBlock` and
  `Map.Bounds` (and City 2's pieces among them) lying on the old west, north and east lines listed under "Facts".
  Map attributes WorldMin / WorldMax follow `W.Bounds`. "undo" restores all of it, south's border included.
- Each highway that ends short of a shore (Eastway, Westway, North Spur) gets one end wall across its deck at its last
  node: the highway barrier's own look, in the road's folder, attribute `MXEnd = true` (a later stage removes it when
  the bridge goes on).

## 6. The one change to south (`layouts\south.lua`)
The Halo Bridge no longer leaves the beltway (the beltway moves away): its first node becomes its own, `MXHB_01` at
(8900, 0, 2050) (no `from`, no entry in `W.Existing`, no slip road at its start, no opening in a beltway barrier in
`W.Bridges`); its first deck piece starts at that node at full width with both barriers (no `trim0`). Everything
else about the bridge, its nodes' places and names from `MXHB_02` on, stays byte for byte. Say in the report which
south builders must be run again for it and in which modes.

## 7. `40_roads.lua`, `60_world.lua`, `90_check.lua`
- `40_roads.lua`: the road layer on the region's layout into `Map.Roads.<W.root>`; modes as today.
- `60_world.lua`: "net" writes the block `-- MX MAIN BEGIN` .. `-- MX MAIN END` right after `-- MX SOUTH END`
  (every older edge keeps its index), WorldBounds, Signals appended; "slip" adds this region's `W.Slips` to
  `RoadNetwork.SlipRoads` marked `-- MX MAIN` without touching south's rows; "net-undo" / "slip-undo" take out only
  this region's. "traffic" is not needed (the cap is the planning session's after its traffic gate).
- `90_check.lua`: road / net / traffic / border / count on the region; "count" also within 1,024 of Jackpot City's
  middle and of each town's.

## Files you own (touch nothing else; no Studio or MCP call; no git; no agents of your own; ASCII only, LF)
`layout.lua`, `layouts\south.lua`, `layouts\main.lua`, `common.lua`, `10_clear.lua`, `20_terrain.lua`, `40_roads.lua`,
`60_world.lua`, `70_border.lua`, `90_check.lua`, `reports\E.md`, the backups named above, and City 2's five files
under the rule in section 1. NOT yours: `35_halo_move.lua`, `45_signals.lua`, `50_sidewalks.lua`, `55_buildings.lua`,
`75_map.lua`, `80_ridewalls.lua`, `92_solid_check.lua`, `94_map_check.lua`, anything in `src\` or `build\`.

## Done means
Every file reads cleanly top to bottom and follows the rules. `reports\E.md` holds: what each file does in two lines;
the numbers the layout gives (chains, studs per road, nodes, junctions with lights, slip sides, tiles by kind: check
them offline as report A did, with a mirror of the layout if that is what it takes); every option added to a City 2
file and why its default is safe; every assumption you could not check without Studio, with its line; the order to
run the builders in with their modes, both for the main region and for south's one change, given that the planning
session will run: main terrain "apply" -> slip roads reverted -> `35_halo_move` apply + data -> south's change ->
main terrain "reshape" -> main `10_clear` -> "cut" -> roads -> net + slip -> border; what you were asked for and did
not do, plainly. Then stop: do not build anything else.
