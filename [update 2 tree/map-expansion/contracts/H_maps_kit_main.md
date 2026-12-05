# Contract H: the maps and the street kit follow the regions (the mainland on both maps; signals, stop signs and sidewalks for Jackpot City and the towns)

Same rules as contract E (`contracts\E_mainland_frame.md`: files only, no Studio or MCP call, no git, no agents of your
own, ASCII, LF; the planning session reads every line and runs it). You wrote contract E's files and know the layout;
this is the next piece on the same region switch.

## State (2026-11-21 14:05Z, in the main place; NOTES.md's last two sections have the numbers)
The mainland's frame is built: its ground, Halo City moved by (+2,048, 0, -5,120), `Map.Roads.MXMain` (74 chains),
the road data block `-- MX MAIN` (WorldBounds x -10,712 .. 15,412, z -10,312 .. 10,712), 29 slip sides, the closed
border, every old edge wall out. Two things changed in your files since you wrote them (the planning session's small
fixes; keep them): `layouts\main.lua` lost one `end` after an if-expression in its checks (Luau: an if-expression has
no `end`; your Python mirror could not see it), and its `HW` carries `density = 0.35` with a `W.TrafficCap` for the
region; `..\city2\60_world.lua`'s `optsOf` writes a chain's `density`.

## 1. The maps (`75_map.lua`, `94_map_check.lua`)
Today `75_map.lua` is south's: it writes marked insertions into `UI/MapData`, `UI/MinimapPOI` DISTRICTS and
`UI/MapRoadNames` NAMES (and their copies in `ServerStorage.MT2Assets.MapOriginals`) between `--[[MXB]]` .. `--[[MXE]]`.
`UI/MapData`'s bounds still end at x -2,300 / z -1,550, so the mainland's north and west, Halo City's new place,
Jackpot City and the towns lie off both maps. Read all of `75_map.lua`, `94_map_check.lua` (another agent extended it
for the least road width: keep that part working), `contracts\C_map_data.md`, `reports\C.md`, and how `MapData` is read
(`src\Client\UI\MapLayers.lua`, `Minimap.lua`, `WorldMap.lua`, `MinimapPOI.lua`, `MapRoadNames.lua`).
- Make `75_map.lua` regional the way your builders are (the region's W says what to draw; south with `_G.MX_REGION`
  unset writes exactly what it writes today, byte for byte, into its own markers). The mainland's pieces go between
  markers of their own (`--[[MXMB]]` .. `--[[MXME]]`, or what fits the file's scheme: say which) so each region's
  "undo" takes out only its own, and the two can be run in either order.
- The mainland's data: bounds = `W.Bounds`; the SEA round the mainland as water rects (south's method: bands round
  the shore, and a ring along it), its beach as sand, the desert as sand (the DESERT polygon as rects), Jackpot
  City's paving as urban, the three towns' pads (decide from how the map draws Suburbs today: say what you chose);
  the land itself draws as the map's default ground. No building footprints (none are built). Halo City's footprints
  and its anchor were already moved in `MapData` by `35_halo_move.lua`: leave them.
- Names: `MinimapPOI` DISTRICTS gets **JACKPOT CITY** (the user's own name; anchor = Jackpot City's middle) as a name
  only, no badge, marker or icon (the user's rule: the maps mark only people, the bank, the garage and Home). The
  towns get NO name yet (the user has not named them). `MapRoadNames` NAMES: Eastway (its three chains), Westway,
  North Spur, Mesa Road, Halo Spur, Halo Bridge North = "Halo Bridge" (south's name for that bridge), the Strip
  (`JStrip` = "The Strip"). Only INSERT rows, never replace those files from stored text (NOTES.md "FROM THE
  COORDINATOR SESSION").
- `94_map_check.lua`: its numbers for whichever region is set (tiles, frames, zooms, the least-width table) and, for
  the mainland, that Halo City's new centre, Jackpot City's middle, each town's middle and each new highway's far end
  are on the canvas, that JACKPOT CITY's anchor is inside the bounds and on land, and that the new chains' names
  resolve.

## 2. The street kit (`45_signals.lua`, `50_sidewalks.lua`)
They were written for south's `W.CityC` (contract `contracts\B_city_kit.md`, report `reports\B.md`); they are yours
now. Make them build from `W.Grids` for whichever region is set: for each grid its signals at the crossings in
`W.Signals`, stop signs at the other crossings' minor approaches, and sidewalks (the grid's `sidewalk` widths: 14
beside a WIDE street, 12 beside a NARROW one) along both sides of every street of the grid, broken where a street
crosses or leaves, with the full grids' block interiors left open (no buildings yet). The towns' grids are not full
grids (a main street, residential streets across it, edge streets): their sidewalks follow each street, and a
residential street keeps 60 clear beyond its sidewalk for yards. South (`_G.MX_REGION` unset) must build exactly
what stands today (same parts, same places, same counts: say how you checked). Everything into the region's own
folders (`Map.MXLand.<...>` with a region part in the name, or attribute MX = the region's tag: follow what the files
do and keep each region's undo to its own).
- Sidewalk parts and poles are props a car can hit: say in the report which of them the game's breakables pass
  (`build\map\breakables.lua`) will tag as they are (the user: "make it so you can crash into fences , etc and other
  items whatever you use in the cities"); do not change that pass.
- The Midway's old stop line: where the Eastway carries on from the Midway (x 6,917, z 576) the Midway's last deck
  piece still has its stop line painted across a road that no longer ends there. If a clean, small way exists to take
  that one paint stroke out from this folder's builders (moved to `ServerStorage.MXRemoved.MainBeds`, restorable),
  add it as a mode of the right builder and say how to run it; if not, describe exactly what the planning session
  should remove by hand.

## Files you own for this contract
`75_map.lua`, `94_map_check.lua`, `45_signals.lua`, `50_sidewalks.lua`, `layouts\main.lua` and `layouts\south.lua`
(only what these builders need from them), `reports\H.md`; City 2's `45_signals.lua` only by default-off options;
backups of each file before in `pre\before_H\`. Not `55_buildings.lua`, not `src\`.

## Done means
The files read cleanly; `reports\H.md` holds what each does, the numbers (map items by kind for the mainland, signal
poles, stop signs, sidewalk parts per grid: from an offline mirror where you can), every assumption not checkable
without Studio with its line, the order to run with modes for both regions, and what you did not do. Check your Luau
for the if-expression mistake (an `if a then b else c` used as a value takes no `end`) before you finish. Then stop.
