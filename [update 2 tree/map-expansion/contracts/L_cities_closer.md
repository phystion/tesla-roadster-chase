# Contract L: THE CITIES PULLED IN (fourth world layout): new layouts for south, main, west and east

You rewrite four region layouts (Luau data) for Roblox Studio builders that already exist. You do NOT run anything in
Studio: the planning session reads every line, runs the builders itself and fixes what running shows.

Project root: `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape` (game "Tesla Roadster Chase").
Work folder: `[update 2 tree\map-expansion\`. **Read first:** `HANDOVER.md` (rules, what stands, gotchas); in
`NOTES.md` the sections "THE WEST'S FRAME IS IN THE MAIN PLACE", "THE EAST'S FRAME IS IN THE MAIN PLACE", "HOW FAR THE
CITIES ARE, AS BUILT" and "THE USER'S ANSWERS ON DISTANCE"; `tools\frame_overview_v4.py` and its picture
`frame_overview_v4_small.png` (THE APPROVED PICTURE: its numbers are this contract's); `reports\I.md` and
`reports\J.md` (how the west and east layouts were written and checked offline in a real Luau: Lune at
`C:\Users\physt\Desktop\Roblox Games\+1 Jump Verity\world2-work\tools\lune.exe`, another project's tool, execute
only; and the builders' quirks they found); then ALL of `layouts\south.lua`, `layouts\main.lua`, `layouts\west.lua`,
`layouts\east.lua`, `layout.lua`, `common.lua`, and the builders that read a layout (`10_clear.lua`, `20_terrain.lua`
with its "reshape" and "cut" modes, `40_roads.lua`, `60_world.lua`, `70_border.lua`, `75_map.lua`, `45_signals.lua`,
`50_sidewalks.lua`, `90_check.lua`, `94_map_check.lua`; City 2's they run: `[update 2 tree\city2\20_terrain.lua`,
`40_roads.lua`, `60_world.lua`). `CLAUDE.md` in the root is 1.7 MB: never read it whole.

## Why
The user drove the built frames: "neon harbor is way too far, summit city is too far too. same with coral loop a
little." Asked with the measured drives, they chose about 1 min 30 s from the old map's edge at stock top speed
(120 studs/s) for the two cities and about 35 s for Coral Key's bridge, and approved the picture: "Yes, rebuild like
this". The planning session takes the west, east and south frames down in Studio with the builders' own undo modes
(using today's `layouts\`), then lays them again from YOUR files.

## Where you write (IMPORTANT)
Today's `layouts\*.lua` must stay exactly as they are while the undo runs. Write the new ones into a NEW folder
`layouts_v4\` (`south.lua`, `main.lua`, `west.lua`, `east.lua`): start each as a copy of today's and change it there.
The planning session swaps the folders when the old frames are down. Your offline harness loads them by path.

## The approved numbers (world studs, +x east, +z south; `tools\frame_overview_v4.py` holds them all)
- **CORAL KEY (south):** the island, its ring road, grid, links, signals' and sidewalks' data moved as one by about
  (-800, -1800): as far north as its beach (150 off the shore) still lies inside south's own terrain slabs and 1,400
  or more of sea is left to the old south shore; say the shift you took (whole multiples of 50). The Coast Bridge
  keeps its start (Coast node C150 (3000, 2150)) and its first leg on today's land exactly, then goes to the ring's
  north side: about (3000, 2150) -> (3900, 2150) -> (5700, 3400) -> the ring; target 4,300 studs or less in all
  (it is 6,057). The Halo Bridge keeps its start MXHB_01 (8900, 2050) and its first leg, then to the ring's north
  side (about (7450, 3700) -> the ring). Both bridges: a sea bridge whose top is as high as the crossing allows (the
  profile rule's 4 % and eased grades, top at most 57, no dip when the crossing is too short for one). Node names
  made from places change with the shift: that is expected. The sample block of buildings is gone for good (the
  user: its textures were "completely messed up"): drop what only it needed if that is simple, else leave it unused.
- **THE MAINLAND (main): its empty west and east ends trimmed.** New land corners (the others unchanged):
  west (-7600, 2290), (-8300, 300), (-7700, -2200) in place of (-9000, 2290), (-9800, 300), (-9200, -2200); east
  (14600, -3300), (13000, -2600), (12300, -200), (12000, 2290) in place of (14600, -2500), (14200, 2290) (Halo
  City's cape stays; the coast south of it steps back west). The Westway ends at (-7950, 0) instead of (-9400, 0);
  the Eastway ends at (11900, 576) instead of (14150, 120) (its line straight on along z 576 from the Halo Spur's
  junction; the last 150 of each its no-traffic end piece as today). The west town, the Halo Spur's junction and
  everything else on the mainland stay where they are: prove that every other chain, node name, slip row and signal
  of the mainland comes out identical (a diff of the layout's dump, old against new). The ground that stops being
  land becomes sea (beach, sea floor): the tiles to write again are `W.Reshape`'s (they hold terrain today); say
  which tiles and how the planning session undoes that. The mainland's own border line and bounds stay as they are
  (the west's and the east's replace their runs).
- **NEON HARBOR (west): everything shifted by (+10,400, 0) as built** (land, ring road box x -15,300 .. -10,900,
  z -3,600 .. 0, grid, park, diagonal, links, dock roads, lights, kit data). The Westway's bridge: from the
  mainland's new Westway end (-7950, 0) (take the node's new name from your new `main.lua`) -> about (-8500, 0) ->
  (-10300, -1800) -> the ring's east side at street 6's node; about 3,700 studs; the sea crossing is only about
  1,600 wide, so its top is as high as the rule allows there (no dip). Its land now reaches into tiles the
  mainland's slabs already wrote as sea (x > -11,008): those tiles are reshaped, the rest written new; give slabs,
  reshape tiles and the undo. 1,400 or more of sea between the west land's shore and the mainland's new shore
  everywhere (assert it).
- **SUMMIT CITY (east): the ring road's box x 15,000 .. 19,600, z -1,700 .. 2,100** (everything inside and on it
  shifted by (-6,200, +2,200): flank grids, the three streets over the ridge, crest road, switchback, lights, kit
  data), the ridge along x 17,300 with its level crest from the ring's north side to its south side and its two
  ends running down inside the land. **Its land is redrawn smaller** (it sits between Halo City's cape and Coral
  Key): corners about (13900, 2400), (13900, -756), (15944, -2800), (21000, -3600), (23300, -1800), (23200, 2200),
  (20800, 4500), (16200, 4300): all snow as today; adjust them where your asserts need (1,300 or more of sea to the
  mainland's new shore and Halo's cape, 1,500 or more to Coral Key's new shore, 300 or more of land outside the ring
  road's deck and its benches everywhere, the ring's north cutting and south embankment wholly on land). The
  Eastway's bridge: from the mainland's new Eastway end (11900, 576) -> about (12500, 576) -> (14400, 200) -> the
  ring's west side at the boulevard's node (15000, 200); about 3,150 studs; a low sea bridge as the west's. Its
  land reaches into tiles the mainland's and south's slabs already wrote as sea: reshape those.
- **Borders** (each layout's `W.Border`, closed): the west's = the mainland's line with its west run round the new
  west land; the east's = the west's with its east run round the new east land; 600 or more off every shore and
  pier; `W.Bounds` / `W.OldBounds` to match (about x -19,300 .. 24,300). `frame_overview_v4.py` BORDER is a rough
  sketch only. The south's and the mainland's border lines stay as built.
- **Targets to prove offline** (the shortest way over the new road data, as NOTES.md measured the old): from C003 to
  Neon Harbor's ring at most 10,400 studs; from CO_HS to Summit City's ring at most 12,100; the Coast Bridge at most
  4,450. Give the three numbers.
- Everything the layouts assert today they still assert; the west's diagonal, park and docks and the east's ridge
  roads keep their designs (only moved); `W.TrafficCap` rows: leave the fields as they are (the planning session
  resets the caps after its gates) but say what each will need to read.
- `W.Map` of each region (the maps' data and check points) follows the new places.

## Files you own (touch nothing else; no Studio or MCP call; no git; no agents of your own; ASCII, LF)
`layouts_v4\south.lua`, `layouts_v4\main.lua`, `layouts_v4\west.lua`, `layouts_v4\east.lua`, `reports\L.md`. Do NOT
edit `layouts\` or any builder; if a builder needs a change, give file, line and the exact change in the report.
Helper scripts stay in a scratch folder outside the project; write them with your file tool, never through a shell
heredoc. Luau slips only Studio shows: an if-expression used as a value takes no `end`; `string.format("%d")` needs a
whole number.

## Done means
All four files load and run to their last line in real Luau (Lune) with every assert passing. `reports\L.md` opens
with "STATE" (finished / not checked offline, with line numbers; keep it true as you go, so a cut-off costs
nothing) and gives per region: what changed (a short diff summary), chains, studs, nodes, slip rows, terrain tiles
new / reshaped, bridge profiles' knots, the border's runs, the three target distances with times at 120 and 162
studs/s, the sea gaps between neighbours (the least, and where), the planner's offline numbers on the whole new
network; every assumption that needs Studio, by line; and THE EXACT ORDER TO RUN the builders with modes for the
rebuild, starting from this state: the west's and east's frames fully undone, the south's roads / terrain / kit
undone, the mainland standing as built (so: the mainland's partial steps: which tiles to reshape, which chains to
lay again with `40_roads.lua` "apply" <chain>, its "net" again, anything of `10_clear.lua`; then south, west, east).
Then stop.
