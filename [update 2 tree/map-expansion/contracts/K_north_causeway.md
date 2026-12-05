# Contract K: the NORTH's frame (the Northern Causeway from Neon Harbor past the north cape to Summit City, its two rock islands, the north sea, the border's north run)

You write a region layout (Luau data) for Roblox Studio builders that already exist. You do NOT run anything in
Studio: the planning session reads every line, runs the builders itself and fixes what running shows.

Project root: `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape` (game "Tesla Roadster Chase").
Work folder: `[update 2 tree\map-expansion\`. **Read first:** `HANDOVER.md` (all of it: the rules, what stands, the
gotchas); `contracts\I_west_frame.md` and `J_east_frame.md` with their reports `reports\I.md` and `reports\J.md` (the
two regions built an hour ago, the shape your layout takes, how they were checked offline with a real Luau: Lune at
`C:\Users\physt\Desktop\Roblox Games\+1 Jump Verity\world2-work\tools\lune.exe`, another project's tool, execute only);
in `NOTES.md` the sections "TUNNELS", "THE WEST'S FRAME IS IN THE MAIN PLACE" and "THE EAST'S FRAME IS IN THE MAIN
PLACE"; `tools\frame_overview.py` (the approved picture's numbers: TRUNKS "NORTHERN CAUSEWAY", ROCKS, BORDER); then
**all of `layouts\west.lua`, `layouts\east.lua` and `layouts\main.lua`** (sea bridges with profiles, roads with
heights and their benches and the cutting, highways and joins, `W.Reshape` and the cuttings through ground that
stands, the closed border), `layout.lua`, `common.lua`, and the builders that read a layout: `10_clear.lua`,
`20_terrain.lua` (its "reshape" and "cut" modes), `40_roads.lua`, `60_world.lua`, `70_border.lua`, `75_map.lua`,
`90_check.lua`, with City 2's they run (`[update 2 tree\city2\20_terrain.lua`, `40_roads.lua`, `60_world.lua`).
`CLAUDE.md` in the root is 1.7 MB: never read it whole.

## What the user approved
A world of 60,000 x 24,000 with Downtown at its centre and a trunk highway across the north: "all around with sea
bridges". The NORTHERN CAUSEWAY runs from Neon Harbor (west) over the sea, through a rock island, to the mainland's
north cape (where the North Spur ends), on over the sea through a second rock island to Summit City (east). Highways:
ground level where there is ground, 66 wide, 6 lanes, 95, no breakdown lane; roads meet a highway only by an exit and
a merge lane. Tunnels through the two rock islands were picked by the user, but **the tunnel tubes are a later
contract**: here each island's road runs in an open cutting, marked `W.Tunnels` as the east's ring is.
Frames only: land, sea, roads, road data, border, the maps' data. No props, signs, buildings, trees.

## The region (file `layouts\north.lua`, region name `"north"`: `_G.MX_REGION = "north"`; built after the east)
World studs, +x east, +z south. `W.root = "MXNorth"`, `W.label = "MX North"`, `W.tag = "north"`; its road data block
`-- MX NORTH BEGIN / END` right after `-- MX EAST END` (its `wasNote` = the note the WorldBounds line carries now:
read `src\Shared\RoadNetwork.lua`, which equals Studio); records `NorthTerrain`, `NorthBeds`, `NorthBounds`,
`NorthWalls`; node prefix `MXNC_` (three digits where a chain has over 99 nodes).
- **The line** (the approved picture's, with its two city ends moved to where a junction can stand):
  Neon Harbor's ring road, north side, at its node **MXWR_08** (-23231, -3600: avenue 5's link meets it from the
  inside, the Causeway from the outside, as the Westway's bridge and street 6's link share MXWR_25) -> north over
  the west land to its north shore -> (-23000, -6300) -> the west rock island (-11500, -9900) -> (-900, -9100) ->
  the north cape (300, -9100), where the North Spur ends at its node (take its name from
  `src\Shared\RoadNetwork.lua`: the last node of chain `NorthSpurStub1`) -> (1500, -9100) -> the east rock island
  (11000, -10100) -> (21500, -7200) -> south over the east land to Summit City's ring road, north side, at its node
  **MXER_08** (21960, -3900: the west flank's north link meets it from the inside; the approved picture's (23500,
  -3900) lies in the middle of the ring's 90-deep cutting, where exit lanes have no room). Bends radius 600 or more.
  Check both ring nodes' places and names in the layouts and the road data before you use them.
- **Sea legs** are bridges as the west's and east's (their profile rule: level on land at each end, up at 4 % to y 57
  over the sea, one dip to 40 at each crossing's middle, piers every 160 on the sea floor, deck lamps every 300, every
  change of grade eased over 60). Four crossings: west land -> west rock, west rock -> north cape, north cape -> east
  rock, east rock -> east land.
- **Land legs:** on the west land (from the ring's north side to its north shore), across the north cape, on the east
  land (from its north shore to the ring): ground-level highway. That ground STANDS already (the west's and east's
  hills and snow, the cape's grass): shape it with the builders' own means for ground that stands (`W.Reshape` tiles
  and / or the cuttings of `20_terrain.lua` "cut", as `layouts\main.lua` does for its highways through the old
  hills), so the deck lies on a bed with a bench beside it and no ground stands through or over it. Lamps every 220
  on land (the rings'), none within 150 of a junction.
- **The two rock islands** (new land in the north sea): each a rounded island of bare rock, about 800 in radius at
  the approved place, its shore's beach and sea floor as the other lands', rising steeply to a rocky top (your
  numbers: tall enough that a tunnel through it reads as one, 120 to 180; material Rock if the tile writer's `MATS`
  table has it, else name the one you used and the line the planning session must add). The Causeway comes down from
  its bridge to the island's shore, runs through the island level in an open cutting (as the east ring's: the ground
  cut to the road's level across the deck + 14 each side, walls 1 : 1 or steeper if the rock allows), and climbs
  again. `W.Tunnels` lists both stretches. Not 1 : 1: the two islands differ in outline, height and where their
  top stands. Part of each island lies where sea tiles are already written (the mainland's slab reaches z -10,496
  and x -11,008): those tiles are reshaped, not written new.
- **The north cape:** the Causeway runs through along z -9,100; the North Spur lands on it at (300, -9100) by an
  exit and a merge lane (a `W.Slips` row with `road` = the Spur's last piece). Today the Spur's deck ends AT that
  node at full width with an end wall (`layouts\main.lua`: `endWall = true` on "NorthSpur"): it must end at the
  Causeway's deck edge instead. Say exactly how (a `W.EndWalls` row for `10_clear.lua` plus the smallest marked edit
  to `layouts\main.lua` and the one chain to lay again with `40_roads.lua` "apply" <chain>), and what that does to
  the mainland's own slip rows and traffic (nothing, if done right: prove it).
- **AI traffic** (gate G1's rule, HANDOVER "Gotchas"): two bands of highway traffic never meet. The Causeway's
  traffic stops short of each ring (no-traffic end pieces of 150, their own chains, as the bridges'); whether it is
  one route through the cape or two that each turn round short of it is yours to settle by the planner's own rules:
  run `src\Shared\Traffic.lua` offline as report I and G did and give the cars, routes, dropped and forced turns.
  `density = 0.35` on its traffic chains.
- **The rings' barriers:** each ring needs the opening a junction on its outside takes (the `mouths` row and the
  lamp gap that the Westway's bridge has at MXWR_25). That is one row in `layouts\west.lua` and one in
  `layouts\east.lua`: make those two marked edits (copy both files to `pre\before_K\` first; nothing else in them
  changes; both must still load and pass their own asserts) and name the chains to lay again (`WRing`, `ERing`).
- **Terrain written new** (`W.Slabs`): the north sea beyond what stands: x -30,208 .. -11,008 from z -12,032 to
  -8,448; x -11,008 .. 15,616 from z -12,032 to -10,496; x 15,616 .. 30,208 from z -12,032 to -8,704 (check these
  edges against the three layouts' slabs).
- **Border** (`W.Border`, closed, `W.BorderClosed = true`) = the east's line with its north run replaced by the
  approved one: between (-21800, -7700) and (22000, -8300) the corners are (-12000, -11300), (300, -10600),
  (11500, -11500) (every corner of today's line between those two goes). It must keep 600 or more off every shore
  and every pier. `W.Bounds` follows it (the builders' 12-stud margin: read how the others set it); `W.OldBounds` =
  the east's `W.Bounds`.
- `W.Map` (the maps: the two islands' shores and beaches, the sea north of today's bounds, the road's name "Northern
  Causeway" for every chain of it; `overBounds` as the west's and east's, with their caveat about `75_map.lua`'s one
  note), `W.Spots` (each island's middle, the cape's junction, both landings, the middle of the longest crossing),
  `W.Existing`, `W.Beds` / `W.EndWalls` as needed, `W.TrafficCap` = nil (the planning session's, after its gate),
  no `W.Grids`, no `W.Signals`.
- The layout's own asserts: the junction rule (140 of straight highway each side of a junction for its lanes); no
  deck overlaps but at shared nodes; no grade over 4 % on a bridge, 6 % on land; the ground under every node on land
  at the node's height less the game's bed; the border's distance from the shores.

## Files you own (touch nothing else; no Studio or MCP call; no git; no agents of your own; ASCII, LF)
`layouts\north.lua`, `reports\K.md`; and, each copied to `pre\before_K\` first and changed only by the marked lines
named above: `layouts\main.lua` (the Spur's end), `layouts\west.lua` and `layouts\east.lua` (one ring mouth each). If
a builder needs a change, do NOT make it: give the file, the line and the exact change in the report. Mind the Luau
slips that only Studio shows: an if-expression used as a value takes no `end`; `string.format("%d")` needs a whole
number. Write Python or Luau helper files with your file tool, never through a shell heredoc. Keep helpers in your
scratch folder, not in the project.

## Done means
`layouts\north.lua` loads and runs to its last line in real Luau (Lune) with every assert passing, and the three
edited layouts still do. `reports\K.md` opens with a section "STATE" (what is finished, what was not checked offline,
with line numbers) and gives: chains, studs per leg (bridge / land), nodes, slip rows, terrain tiles by kind (new /
reshaped), each bridge's profile knots, each island's numbers, lamps and an estimate of parts and lights, the
planner's offline numbers, the border's runs; every assumption that needs Studio, by line; the exact order to run the
builders with modes (region "north", after the east; the chains of other regions to lay again and when); what you
did not do. Write the report's STATE section early and keep it true as you go, so a cut-off costs nothing. Then stop.
