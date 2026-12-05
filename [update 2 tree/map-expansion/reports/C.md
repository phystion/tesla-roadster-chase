# Report C: the minimap and the world map reach the new land (contract `contracts\C_map_data.md`)

Files only. Nothing was run in Studio: no Studio or MCP call, no play test, no git, no agent. Plain ASCII, LF.
Checked offline (Python, session scratchpad, not kept): a mirror of the builder's geometry with a coverage test on a 6-stud
grid, its text edits run on today's `src` scripts and on the files the MapOriginals were made from, and a block / bracket
balance check of both Luau files (the same checker passes 11 of the project's working scripts).

## The files (two lines each)
- `75_map.lua` (dry / apply / undo): into `UI/MapData` the new bounds and, between `--[[MXB]]` .. `--[[MXE]]`, the south sea,
  the island's beach, City C's paving, the MX buildings' footprints and CoralKey's anchor; one marked row into MinimapPOI's
  DISTRICTS (CORAL KEY) and one into MapRoadNames' NAMES (7 chains); each also into its MapOriginals copy where it exists.
  Every new text compiled and its data checked before the first write; waypoints round the writes.
- `94_map_check.lua` (read only): the place's own map modules from their editor source on fakes, run twice (MapData as it
  stands / without 75_map's pieces): items per layer, tiles, frames and build time; the minimap at Downtown, Halo City and
  Coral Key on a PC and a phone HUD; the world map on 1920 x 1080, 1366 x 768, 852 x 393; Coral Key's anchor; the 7 road
  names; a `WRONG` line for what is plainly wrong.
- `layout.lua`: `W.Island = { corners = ISLAND, round = ROUND }` (line 38) and `W.CityC.paved = PAVED` (line 117), nothing
  else; before: `pre\before_map\layout.lua`.

Run (as the other builders): `_G.MX_MAIN = true`, `local C = loadstring(game:GetService("HttpService"):GetAsync(
"http://127.0.0.1:58761/%5Bupdate%202%20tree/map-expansion/common.lua", true))()`, then `C.run("94_map_check.lua")`,
`C.run("75_map.lua", "dry")`, `"apply"`, `C.run("94_map_check.lua")` again; then the three scripts read back to `src\` and
packed, Studio = disk. Undo: `C.run("75_map.lua", "undo")` or the waypoints "Before MX South map data (apply)".

## What it draws (numbers from the offline mirror)
- **water +143**: 96 in bands (81 bands of 96 from z 2,950; 47 hold land: one rect west and one east of it; 2 runs without
  land, one rect each: z 2,950 .. 5,446 and 9,958 .. 10,712, full width) + 47 round the shore (a ring 20 .. 117 off it).
- **sand +47**: the beach (-14 .. 20 off the shore, 34 wide) as a ring along the outline: 8 sides + 39 corner pieces.
- **urban +1** (x 5,790 .. 10,710, z 6,690 .. 8,610), **buildings** = Map.MXBuildings' (the sample: 10), **CoralKey (8250,
  7650)** (the crossing of CAv5 and the Strip, the middle of the ring's box).
- Coverage: every grid point with W.sdf over 20.2 is under water; water lies over the beach only at the corners' chords (W.sdf
  down to 18.2); every beach point is sand but at the rects' 0.1 rounding (19.8 / -13.8); sand reaches at most 1.7 into land.
- Bytes: UI.MapData 26,242 -> 31,899 + the buildings' rows; MinimapPOI 23,849 -> 23,975; MapRoadNames 16,257 -> 16,528.
  Apply twice = the same text; undo gives the file back byte for byte (all three on src; MinimapPOI and MapRoadNames on the
  11-14 originals too; that MapData original predates City 2's bounds line, which MapOriginals.MapData has since).
- MapLayers' tiles from MapData's rects alone (roads come on top): 88 -> 134; in the PC minimap's view at Downtown 9 -> 10 and
  at Halo City 10 -> 11 (the north sea rect, 17,712 x 2,496, alone among MapData's rects in its tile, shows from everywhere:
  one frame).
- World map, by hand from WorldMap.lua:1176-1248 (the check measures it): PC 1920 and 1366 both lay out a 1184 x 574 window:
  kMin 0.0431 [old 0.0810], the whole world fits at 0.0468 [0.0880] = 0.070 / 0.050 px a stud, the ring road's fill 2.9 / 2.0
  px; phone 852 x 393: window 821 x 336, kMin 0.0252 [0.0562], fit 0.0274 [0.0610] = 0.0276 px a stud, ring road 1.13 px, a
  36 street 0.62 px. kMax 0.85 and the opening view (2,200 studs across) are unchanged; panning reaches every corner.
- Before "apply" the check prints three WRONG lines (the island's middle and both bridges' far ends off the canvas): the
  state this builder changes.

## The exact strings it anchors on (check against `src\Client\UI\`; in the builder: 75_map.lua:167-176)
Each line below is one string (a leading TAB written as `\t`, a newline as `\n`):
```
MapData (and MapOriginals.MapData)
  replaced:  bounds = { -2300, -1550, 11150, 2950 }, --[[C2 bounds: max x was 3600]]                (MapData.lua:20)
  by:        bounds = { -2300, -1550, 15412, 10712 }, --[[MX bounds: max x was 11150, max z 2950]]
  a block right after each of:  \n\twater = {  (:21)   \n\tsand = {  (:22)   \n\turban = {  (:25)   \n\tbuildings = {  (:26)
  right after \n\tdistricts = {  (:30):  --[[MXB]]CoralKey={8250,7650},--[[MXE]]
  undo: every --[[MXB]] .. --[[MXE]], and its own bounds line back to City 2's
MinimapPOI (and its MapOriginals copy): its row goes right after
  \t{ id = "HaloCity", label = "HALO CITY" }, -- CITY2 ([update 2 tree/city2/75_map.lua; anchor in MapData.districts)\n   (MinimapPOI.lua:92)
  else after  \t{ id = "Uptown", label = "UPTOWN" },\n   (:91)
  the row:    \t{ id = "CoralKey", label = "CORAL KEY" }, -- MX SOUTH ([update 2 tree/map-expansion/75_map.lua; anchor in MapData.districts)\n
MapRoadNames (and its MapOriginals copy, if there is one): its row goes before the } of
  \n}\nMapRoadNames.NAMES = NAMES\n   (MapRoadNames.lua:33-35)
  the row:    \tCoastBridge = "Coast Bridge", CoastBridgeStub0 = "Coast Bridge", CoastBridgeStub1 = "Coast Bridge", HaloBridge = "Halo Bridge", HaloBridgeStub0 = "Halo Bridge", HaloBridgeStub1 = "Halo Bridge", CRing = "Coral Loop", -- MX SOUTH ([update 2 tree/map-expansion/75_map.lua)\n
```
MinimapPOI's Marks and PLACES are not touched.
- `nameOf` does read a chain's name that way: RoadNetwork's `chain()` sets `road = name` on each of its edges
  (RoadNetwork.lua:116-121; the 7 chains: lines 1744 and 1822-1827) and `MapRoadNames.nameOf` returns `NAMES[e.road]` for
  every road but "City" (MapRoadNames.lua:59-71). No other route in is needed. Each bridge's three chains join into one
  named line on the map (MapRoadNames.roads joins a name's edges), the ring is walked as a loop.

## Assumptions not checked without Studio
- `75_map.lua:167`: MapOriginals.MapData holds City 2's bounds line too (City 2's 75_map wrote the same change into it; the
  originals were made from `backups\2026-11-14-map-port\pre\`, whose line is the 3600 one). If not, apply refuses, nothing written.
- `75_map.lua:170`: MapOriginals.MinimapPOI holds HALO CITY's row (it is src minus the four mid-map rows: 23,849 - 554 =
  23,295, the size CLAUDE.md gives for it).
- `75_map.lua:173`: MapOriginals.MapRoadNames, if it exists, is the 11-14 `pre` file (its NAMES ends the same: checked).
- `75_map.lua:151-158`: every MX building is a Model with C2Rect (City 2's `kit.remember`) somewhere under Map.MXBuildings.
- `75_map.lua:275`: GetEditorSource gives src's text (Studio = disk 284 / 284 at 10:48Z; no editor holds unsaved text).
- `75_map.lua:50-69`: W.sdf is a true signed distance to a convex shape (layout.lua:47-62), so convex along any line: the
  golden-section search relies on it. `75_map.lua:116`: the corner circles are layout.lua's CORE (same construction).
- Rotated rects draw true: MapLayers sizes them in canvas Scale (MapLayers.lua:360-364) and both canvases have the same px
  per stud both ways to rounding (Minimap.lua:104-106, WorldMap.lua:184-185).
- `94_map_check.lua:159-172`: WorldMap.preview with no view opens at the default zoom, and under a never-parented ScreenGui
  with `debugScreen` set it builds once (no AbsoluteSize signal). The screens are taken as the GUI's size: Roblox's top bar
  is not taken off (on a real screen the world map's window is that much shorter). `hud()` copies UIController:_resize's scale.
- `94_map_check.lua:99-118`: every piece MapLayers draws of a chain ends on two of its nodes (MapLayers.lua:197-201).
- Frames this big render: the minimap canvas 3,465 x 2,399 units (5,198 x 3,599 px at 1080p, about 10,400 x 7,200 at 4K);
  the world map's canvas at kMax 15,055 units wide (it was 11,432).
- ChangeHistory records UpdateSourceAsync and StringValue writes between the waypoints (City 2's 75_map relied on it too).
- This is stage 1's map step: the bounds line it writes is W.Bounds as the layout has it when run, and its undo looks for
  that exact line. If W.Bounds changes (NOTES: "Frame everywhere now"), run "undo" before the layout changes, then the
  next map step; else its "apply" / "undo" refuse at the bounds line (nothing written).

## UI/WorldMap, UI/Minimap, UI/MapLayers for a world this size (nothing applied)
**I expect none of the three to need a change.** kMin follows the bounds (WorldMap.lua:1246), kMax stays 0.85 (:1247), the
opening view stays 2,200 studs across (:1248), panning reaches every corner (applyView's clamps, :171-183), the minimap's
range and canvas follow the bounds (Minimap.lua:97, :104). Looked at and not proposed:
- MapLayers.lua:263 (with :244, :254-255): a tile counts as in view by its items' half-diagonals both ways, so a long thin
  band of sea makes its tile "in view" thousands of studs north or south of it. Old / new lines if wanted:
  `add(layer, r[1], r[2], math.sqrt(r[3] * r[3] + r[4] * r[4]) / 2, r)` ->
  `local c, s = math.abs(math.cos(math.rad(r[5]))), math.abs(math.sin(math.rad(r[5])))` +
  `add(layer, r[1], r[2], (r[3] * c + r[4] * s) / 2, r, (r[3] * s + r[4] * c) / 2)`, with `add(..., row: any, rz: number?)`
  and `cz - (rz or r)` / `cz + (rz or r)` in :254-255. Not proposed: from MapData's rects it saves 3 tiles at Downtown, 2 at
  Halo City, 6 tiles (9 rects) at Coral Key's middle (offline estimate, PC minimap): little.
- The whole-world view on a phone draws the ring road 1.13 px and streets 0.62 px wide (2.5 / 1.4 before): thin, not broken.
- Not a map script: the new highways draw as wide as the old ones (fill 40.9 studs + 9 casing): RoadNetwork gives them the
  default width 66 (60_world writes `{ kind = "highway" }`; MapLayers.lua:137 reads `e.width`). Their decks are 96 today;
  with the shoulders out (NOTES "SHOULDERS OUT", planned) they are 66 and the map matches them.

## City 2's 75_map.lua and mt2\mapdata.lua after this has run
- **City 2's 75_map.lua**: "apply" / "dry" refuse before writing anything: its strip no longer finds its own bounds line
  (this one replaced it) and its transform asserts the 3600 line ("MapData: the bounds line was not found"). To run it again:
  this "undo", City 2's, this "apply". Its "undo" takes out its `--[[C2B]]` blocks and its HALO CITY row but cannot put back
  its old bounds line (this one stands there), so undo in reverse order: this first, then City 2's. Its MinimapPOI anchor
  (the UPTOWN row) is unchanged; CORAL KEY's row keeps its place after HALO CITY's when City 2 puts its row back.
- **mt2\mapdata.lua**: it remakes all three scripts from MapOriginals, which hold this builder's pieces, so they survive its
  next run: MapData's rows, bounds and CoralKey as data (it writes every array afresh: no `--[[MXB]]` markers and no bounds
  note, as City 2's markers go), the CORAL KEY row and the road row as text. Its anchors (the STUNT PARK row; `EastViaduct =
  "East Viaduct", Ring = "Ring Hwy", Coast = "Coast Hwy",`) are untouched. After such a run this "undo" refuses before any
  write at UI.MapData ("MapData: the CoralKey anchor": the island's rows there are no longer marked as this builder's): undo
  this before running mt2 if the island's map data must go, else the waypoint. Not mine, seen on the way: its forest is
  recounted from Map.Forest.Pines alone (`data.forest = forest`), so a run would drop City 2's woods canopies (its
  `--[[C2B]]` forest rows).

## Asked for and not done, or done differently, plainly
- **sand**: not per-band strips plus column strips at the north and south ends. The beach is a ring of rects along the
  island's outline (`W.Island`, which the contract allows for the beach): 47 rects, 34 wide everywhere, following the round
  corners; strips of 96 would draw it in steps of up to 96 studs with about 280 rects.
- **water**: the bands exactly as asked, plus the ring of 47 rects round the shore, not asked. A band's rect stops where its
  land starts, so the bands alone leave about 1.2 million studs^2 of sea undrawn (it shows as grass), in wedges up to 88 off
  the shore and about 2,300 long by the flat north and south shores (measured offline).
- **Nothing north of z 2,950** (as asked): so x 11,150 .. 15,412, z -1,550 .. 2,950, inside the new bounds but outside the
  border, with nothing in the world there, draws as land on both maps. One water rect would fix it; not added.
- 94's "old one" for the "several times" lines is the same scripts without 75_map's pieces, worked out in the same run (no
  earlier run is stored). Its "96-stud highway" is the ring road as MapLayers draws it (width 66 in the road data).
- The bounds note keeps no City 2 text; "undo" puts City 2's line back word for word.
- Ran nothing (the planning session runs both).
