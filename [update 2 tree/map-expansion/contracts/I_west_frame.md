# Contract I: the WEST's frame (the west land, NEON HARBOR's ring road and streets, the Westway's sea bridge, the border round it)

You write a region layout (Luau data) for Roblox Studio builders that already exist. You do NOT run anything: the
planning session reads every line, runs the builders in Studio itself and fixes what running shows.

Project root: `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape` (game "Tesla Roadster Chase").
Work folder: `[update 2 tree\map-expansion\`. **Read first:** `HANDOVER.md`; `contracts\A_frame_roads.md` ("Rules that
hold for everything" hold here) and `contracts\E_mainland_frame.md` (the region switch you build on); `reports\E.md`;
in `NOTES.md` the sections from "SECOND SESSION" to the end (what stands in the place, and the lessons); `PLAN2.md`
(the cities' themes); `tools\frame_overview.py` (the approved world picture's numbers); then **all of
`layouts\south.lua` and `layouts\main.lua`** (your two models: a ring road with a grid and sea bridges with height
profiles; highways, grids, joins, pads, hills, the closed border), `layout.lua`, `common.lua`, and the builders that
read a layout: `10_clear.lua`, `20_terrain.lua`, `40_roads.lua`, `60_world.lua`, `70_border.lua`, `90_check.lua`,
with City 2's they run (`[update 2 tree\city2\20_terrain.lua`, `40_roads.lua`, `60_world.lua`) and City 2's
`layout.lua` for how roads that cross at angles are written. `CLAUDE.md` in the root is 1.7 MB: never read it whole.

## What the user approved
The world is 60,000 x 24,000 with Downtown at its centre. NEON HARBOR is the west city, 23,500 studs west of
Downtown: "new york": the densest and tallest, "a tight grid, one diagonal avenue, a central park, docks on its east
shore". Frames only: land, sea, roads, road data, border. No buildings, props, signals, signs or sidewalks (the kit
builds those from `W.Grids`); no tunnels; the underground level under its core is a later stage: leave room for it
(nothing to build now).

## The region (file `layouts\west.lua`, region name `"west"`: `_G.MX_REGION = "west"`)
World studs, +x east, +z south. Names: `W.root = "MXWest"`, `W.label = "MX West"`, `W.tag = "west"`; its road data
block `-- MX WEST BEGIN / END` right after `-- MX MAIN END` (read how main's `W.net` is made and what the WorldBounds
line's note is after main's "net": your `wasNote` is that note); records `WestTerrain`, `WestBeds`, `WestBounds`,
`WestWalls`; node prefixes below.
- **Land** (`W.sdf`, corners rounded 600, south's beach and sea floor): (-20200, -400) (-20500, -4300) (-22500, -6600)
  (-26000, -6400) (-28700, -3500) (-28500, 600) (-25500, 3000) (-21200, 2700). Level ground at `W.SURF` inside the
  ring road and within 250 of it; outside that, low rolling hills (main's rule 5 manner, at most 30 high), Sand
  within 14 of the shore, Grass elsewhere, Pavement inside the grid's box.
- **Terrain written** (`W.Slabs`): x -30,208 .. -11,008, z -8,448 .. 5,120 (everything west of main's slabs; nothing
  stands there today).
- **NEON HARBOR's ring road [MXWR_]:** the game's highway (66, 6 lanes, 95), closed, as south's CRing: box x -25,700 ..
  -21,300, z -3,600 .. 0, corner radius 700; lamps every 220.
- **The grid [MXW_x_z]** inside it, inset 320 (x -25,380 .. -21,620, z -3,280 .. -320): **long narrow blocks:** 8
  avenues north-south (7 equal gaps of about 537) and 11 streets east-west (10 equal gaps of 296). WIDE (south's
  boulevard, 52 / 4 lanes / 70): avenues 3 and 6 and street 6; the rest NARROW (36 / 2 / 55). District `"NeonHarbor"`,
  `PEDS = false` as south (sidewalk widths 14 / 12 in `W.Grids` only).
- **The central park:** no street inside the rectangle between avenues 4 and 6 and streets 4 and 8 (avenue 5 stops at
  streets 4 and 8; streets 5, 6, 7 stop at avenues 4 and 6: each such end a T on the park's edge street). Its ground
  Grass. Give it to the kit as `W.Grids[1].park = { x0, x1, z0, z1 }`.
- **The diagonal avenue ("Broadway" in comments only; chain names `WDiag...`), WIDE:** one straight line across the
  grid from near its south-west corner to its north-east part, **meeting the grid only at 4-way crossings of its
  own** (never through a grid node: three roads through one junction is not something the road layer or the traffic
  planner is known to take): choose its two end points so every crossing with an avenue or a street lies at least 90
  from the nearest grid node, cut it at the park (it stops at the park's edge streets), split it and the streets it
  crosses into chains the way City 2's layout writes roads that cross at an angle, and say in the report how a skew
  crossing is laid (junction boxes, stop lines) and what you could not verify. If the road layer cannot lay a skew
  crossing cleanly, say so plainly and give the best alternative in the report instead of forcing it.
- **Links to the ring** (each by an exit and a merge lane, `W.Slips`, south's `SLIP` numbers; a junction on a ring
  must lie on a straight side, 50+ clear of its corners): the WIDE avenues 3 and 6 north and south, the WIDE street 6
  west and east, and every second other avenue / street as south does. Lights (`W.Signals`) where a WIDE road is
  involved.
- **The docks:** between the ring's east side (x -21,300) and the east shore: three dock roads (NARROW) from the
  ring's east side (joins with lanes) east to 60 short of the shore, at z -3,000, -1,200 and -500; a level paved apron
  (Pavement) from the ring to the shore between z -3,300 and -300. No piers yet.
- **THE WESTWAY BRIDGE [MXWB_]:** from the mainland's Westway end (the last node of main's `WestwayStub1` at
  (-9400, 0): take its name from `layouts\main.lua`'s rules or `src\Shared\RoadNetwork.lua`) west: (-9400, 0) ->
  (-12000, 0) -> (-19500, -1800) -> the ring's east side at (-21300, -1800). A sea bridge as south's (its profile
  rules: level at each end on land, up at 4 % to 57 over the sea, dips to 40 between, piers every 160 on the sea
  floor, deck lamps every 300, bends radius 600); G1's no-traffic end pieces (150 each); it lands on the ring by an
  exit and a merge lane; at its start it carries straight on from main's deck (which ends there with an end wall,
  attribute `MXEnd`: your `W.Beds` / a field of your layout must tell `10_clear.lua` to take that end wall out; if
  10_clear cannot do that today, add the smallest option to it: you own `10_clear.lua` for this). `density = 0.35`
  on its traffic chain (as main's `HW`).
- **Border** (`W.Border`, closed, `W.BorderClosed = true`) = main's line with its west run replaced: (900, 9900)
  (2500, 10700) (13500, 10700) (15400, 9900) (15400, 6400) (15000, 2900) (15400, -2500) (15400, -6200) (12600, -8700)
  (6500, -8900) (2700, -9100) (1800, -10300) (-1200, -10300) (-2000, -9200) (-4900, -7500) (-7200, -4900)
  (-12000, -5400) (-21800, -7700) (-27000, -7300) (-29600, -3700) (-29300, 900) (-25800, 3900) (-21000, 3900)
  (-12000, 4300) (-2312, 4600). `W.Bounds` = x -29,612 .. 15,412, z -10,312 .. 10,712; `W.OldBounds` = main's.
  No old walls to open (`W.OldWalls` empty in the builders' terms).
- `W.Grids` (the grid with `park`, `links`, `paved`), `W.Spots` (the city's middle, the ring's four corners, the
  bridge's landing), `W.Existing`, `W.TrafficCap` = nil (the planning session sets the cap after its gate).
- The layout's own asserts as main's: junction rule, no deck overlaps but at shared nodes, the bridge's profile
  never over 4 %.

## Files you own (touch nothing else; no Studio or MCP call; no git; no agents of your own; ASCII, LF)
`layouts\west.lua`, `reports\I.md`, and `10_clear.lua` only for the end-wall option (copy it to
`pre\before_I\10_clear.lua` first; south and main must behave exactly as today). If you find you need any other
builder changed, do NOT change it: describe the exact change in the report. Another agent is editing `75_map.lua`,
`94_map_check.lua`, `45_signals.lua`, `50_sidewalks.lua`, `layouts\main.lua`, `layouts\south.lua`; a third is
writing `layouts\east.lua`: read them if useful, never edit them.

## Done means
`layouts\west.lua` reads cleanly top to bottom in Luau (mind: an if-expression `if a then b else c` used as a value
takes no `end`; `string.format("%d")` needs an integer). Check the geometry offline (a mirror) and give in
`reports\I.md`: chains, studs per road, nodes, junctions with lights, slip sides, tiles by kind, the bridge's profile
knots, the diagonal's crossings; every assumption not checkable without Studio with its line; the order to run the
builders with modes (region "west", after main); what you did not do. Then stop.
