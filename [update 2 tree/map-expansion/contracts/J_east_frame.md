# Contract J: the EAST's frame (the snowy east land, SUMMIT CITY on its ridge, the Eastway's sea bridge, the border round it)

You write a region layout (Luau data) for Roblox Studio builders that already exist. You do NOT run anything: the
planning session reads every line, runs the builders in Studio itself and fixes what running shows.

Project root: `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape` (game "Tesla Roadster Chase").
Work folder: `[update 2 tree\map-expansion\`. **Read first:** `HANDOVER.md`; `contracts\A_frame_roads.md` ("Rules that
hold for everything" hold here) and `contracts\E_mainland_frame.md` (the region switch you build on); `reports\E.md`;
in `NOTES.md` the sections from "SECOND SESSION" to the end (what stands in the place, and the lessons); `PLAN2.md`
(the cities' themes); `tools\frame_overview.py` (the approved world picture's numbers); `contracts\I_west_frame.md`
(the west's contract: the same shape, written by another agent at the same time); then **all of `layouts\south.lua`
and `layouts\main.lua`** (your models: a ring road with a grid and sea bridges with height profiles; highways, grids,
joins, pads, hills, the closed border), `layout.lua`, `common.lua`, the builders that read a layout (`10_clear.lua`,
`20_terrain.lua`, `40_roads.lua`, `60_world.lua`, `70_border.lua`, `90_check.lua`) with City 2's they run
(`[update 2 tree\city2\20_terrain.lua`, `40_roads.lua`, `60_world.lua`), and **City 2's `layout.lua`** closely: it is
the game's one city on a hill (terraces, roads with heights, `W.roadLevel`, `W.bench`, the Summit Road's switchback,
how the ground is benched under roads that climb). `CLAUDE.md` in the root is 1.7 MB: never read it whole.

## What the user approved
The world is 60,000 x 24,000 with Downtown at its centre. SUMMIT CITY is the east city, 23,500 studs east of
Downtown: "a snowy city that is snowing", on a ridge: "two halves on the flanks of a ridge, a crest road,
switchbacks, a ridge tunnel"; earlier, of this city: streets that climb and drop. Frames only: land, sea, roads, road
data, border. No buildings, props, signals, signs or sidewalks (the kit builds those from `W.Grids`); no tunnel tube
(a later contract covers the cutting you leave); no falling snow (client code, later).

## The region (file `layouts\east.lua`, region name `"east"`: `_G.MX_REGION = "east"`; it is built AFTER the west)
World studs, +x east, +z south. Names: `W.root = "MXEast"`, `W.label = "MX East"`, `W.tag = "east"`; its road data
block `-- MX EAST BEGIN / END` right after `-- MX WEST END` (read how main's `W.net` is made; your `wasNote` is the
note the WorldBounds line carries after the west's "net": the west's layout, `layouts\west.lua`, is being written
now: if it is not there when you need it, state the note you assumed); records `EastTerrain`, `EastBeds`,
`EastBounds`, `EastWalls`.
- **Land** (`W.sdf`, corners rounded 600, south's beach and sea floor): (19000, -800) (19600, -5000) (21800, -7300)
  (26300, -7100) (28800, -4000) (28700, 800) (26000, 3300) (21000, 3000). **All of it snow:** the ground's material is
  `"Snow"` everywhere on land but under decks (bare Ground, as elsewhere) and the beach (Sand within 14 of the shore).
  (City 2's tile writer knows the material names in its `MATS` table; the planning session adds `Snow` there: do not
  edit that file.)
- **Terrain written** (`W.Slabs`): x 15,616 .. 30,208, z -8,704 .. 5,120 (everything east of main's slabs).
- **The ridge:** north-south along x 23,500 through the whole land, 90 high on its crest between z -5,200 and 1,200,
  its flanks falling to the plain over 1,100 studs each side (a smooth profile: the steepest slope about 12 %), its
  two ends running down to the plain over 900. Outside the city low rolling hills (at most 30) as main's rule 5.
  Under and beside every road the ground is benched to the road's own height (City 2's manner), so no street lies in
  a trench or on a ledge that a car cannot leave.
- **SUMMIT CITY's ring road [MXER_]:** the game's highway, closed, box x 21,200 .. 25,800, z -3,900 .. -100, corner
  radius 700, lamps every 220. **Its south side climbs over the ridge** (at most 6 %, eased as the bridges' profiles
  are, a level crest of 200 on top). **Its north side goes THROUGH the ridge level at y 0 in an open cutting** (the
  ground cut to the road's level across the deck + 14 each side, the walls sloping out 1 : 1: the layout's height
  function does this: the land is new, no "cut" mode is needed); mark that stretch `W.Tunnels = { { chain, from,
  to } }` for the later tunnel contract.
- **The streets [MXE_x_z]** (district `"SummitCity"`, WIDE / NARROW as south's, `PEDS = false`): two flank grids and
  the roads that join them over the ridge:
  - west flank: avenues at x 21,520, 21,960 and 22,400 (the ridge's foot); east flank: x 24,600 (the foot), 25,040,
    25,480; each from z -3,580 to -420;
  - nine streets east-west at z -3,580 .. -420 (eight equal gaps of 395) between each flank's three avenues;
  - **three of them cross the ridge** from foot avenue to foot avenue: z -3,185 and z -815 (NARROW) and the middle
    one, z -2,000 (WIDE: the main boulevard), each following the ridge's own profile (so they climb and drop at up to
    about 12 %), nodes close enough that the deck follows the curve (at most 60 apart on the slope);
  - **the crest road** (NARROW) along x 23,500 from z -3,185 to -815 at the crest's height, crossing the middle
    boulevard and ending on the two outer crossing streets;
  - **one switchback** (NARROW) on the east flank between the middle boulevard and the north crossing street: from
    the foot avenue (x 24,600) up to the crest road in three legs, grades at most 8 %, hairpins of radius 60 or more,
    its bench cut into the slope;
  - links from the flank grids to the ring by exit and merge lanes (`W.Slips`, south's `SLIP`; a junction on a ring
    lies on a straight side, 50+ clear of the corners, and where the ring is LEVEL: none on the south side's climb):
    the middle boulevard west and east, avenues 21,960 and 25,040 north, and what else fits the rule;
  - lights (`W.Signals`) where the WIDE boulevard is involved.
- **THE EASTWAY BRIDGE [MXEB_]:** from the mainland's Eastway end (the last node of main's `EastwayStub1` at
  (14150, 120): take its name from `layouts\main.lua`'s rules or `src\Shared\RoadNetwork.lua`) east: (14150, 120) ->
  (16500, -250) -> (20000, -2000) -> the ring's west side at (21200, -2000). A sea bridge as south's (level at each
  end on land, up at 4 % to 57 over the sea, a dip to 40 between, piers every 160 on the sea floor, deck lamps every
  300, bends radius 600); G1's no-traffic end pieces (150 each); it lands on the ring by an exit and a merge lane; at
  its start it carries straight on from main's deck, which ends there with an end wall (attribute `MXEnd`): the west's
  agent is adding an option to `10_clear.lua` that takes such an end wall out from a field of the layout: read
  `contracts\I_west_frame.md` and `layouts\west.lua` / `10_clear.lua` when they are there and use the same field; if
  they are not there yet, name the field you assumed in the report. `density = 0.35` on its traffic chain.
- **Border** (`W.Border`, closed, `W.BorderClosed = true`) = the west's line with its east run replaced: (900, 9900)
  (2500, 10700) (13500, 10700) (15400, 9900) (15400, 6400) (17000, 4300) (21500, 4000) (26500, 4200) (29500, 1200)
  (29600, -4200) (26800, -7900) (22000, -8300) (16500, -7500) (12600, -8700) (6500, -8900) (2700, -9100)
  (1800, -10300) (-1200, -10300) (-2000, -9200) (-4900, -7500) (-7200, -4900) (-12000, -5400) (-21800, -7700)
  (-27000, -7300) (-29600, -3700) (-29300, 900) (-25800, 3900) (-21000, 3900) (-12000, 4300) (-2312, 4600).
  `W.Bounds` = x -29,612 .. 29,612, z -10,312 .. 10,712; `W.OldBounds` = the west's `W.Bounds` (x -29,612 .. 15,412).
- `W.Grids` (the two flank grids and the crossing roads, in a shape the kit can follow: say what you chose),
  `W.Spots` (the city's middle on the crest, each flank's middle, the ring's four corners, the bridge's landing),
  `W.Existing`, `W.TrafficCap` = nil.
- The layout's own asserts: the junction rule; no deck overlaps but at shared nodes; no grade over 6 % on a highway,
  12.5 % on a street, 8 % on the switchback; the ground under every node within 0.05 of the node's height less the
  game's bed.

## Files you own (touch nothing else; no Studio or MCP call; no git; no agents of your own; ASCII, LF)
`layouts\east.lua`, `reports\J.md`. If you find you need a builder changed (the road layer on slopes, the terrain
writer, the checks), do NOT change it: describe the exact change, with the line, in the report. Other agents are
editing `75_map.lua`, `94_map_check.lua`, `45_signals.lua`, `50_sidewalks.lua`, `layouts\main.lua`,
`layouts\south.lua`, `layouts\west.lua`, `10_clear.lua`: read them if useful, never edit them.

## Done means
`layouts\east.lua` reads cleanly top to bottom in Luau (mind: an if-expression `if a then b else c` used as a value
takes no `end`; `string.format("%d")` needs an integer). Check the geometry offline (a mirror) and give in
`reports\J.md`: chains, studs per road, nodes, junctions with lights, slip sides, tiles by kind, the steepest grade
per road kind, the bridge's and the ring's profile knots; every assumption not checkable without Studio with its
line; the order to run the builders with modes (region "east", after the west); what you did not do. Then stop.
