# Contract C: the minimap and the world map reach the new land (stage 1, SOUTH)

You write Luau builder / check scripts for Roblox Studio. You do NOT run them and you make NO Studio call: the planning
session reads every line, runs them itself under the project's lock and fixes what running shows.

Project root: `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape` (game "Tesla Roadster Chase").
Work folder: `[update 2 tree\map-expansion\`.

## The user's words (2026-11-21)
"adjust map in top right so it adjust for new map". The HUD minimap (top right) and the full world map must draw the
expansion that now stands in the main place the way they draw the old map and Halo City: land and sea, roads, building
footprints, the place's name, bounds wide enough that driving there no longer runs off the map's edge.
Also the user's rule of the same day: the maps mark only people, the bank, the garage and Home: **no new badge, icon or
marker of any kind**. Names are text only.

## Read first, all of each
- `[update 2 tree\map-expansion\NOTES.md` (what is built; the section "FROM THE COORDINATOR SESSION" on the map UI),
  `STAGE1.md`, `HIGHWAYS.md`, `layout.lua`, `common.lua`, `70_border.lua`, `90_check.lua`.
- `[update 2 tree\city2\75_map.lua`: THE PATTERN YOU FOLLOW (marked insertions into the generated `UI/MapData`, the
  same change in the stored originals `ServerStorage.MT2Assets.MapOriginals`, a row in `UI/MinimapPOI`'s DISTRICTS;
  dry / apply / undo; the result compiled and sanity-checked before it is written).
- `src\Client\UI\MapData.lua` (generated data: its keys and rect form `{ cx, cz, w, h, rot }`), `MapLayers.lua`
  (how items are put into 768-stud tiles by their centre and radius; layer order; `MapLayers.world()`),
  `Minimap.lua`, `WorldMap.lua` (kMin / kMax, the opening view, `applyView`), `MinimapPOI.lua` (DISTRICTS, `anchor`,
  Marks, PLACES: changed today, start from the file as it is), `MapRoadNames.lua` (NAMES, `nameOf`).
- `[update 2 tree\mt2\mapdata.lua` (how it rebuilds MapData / MinimapPOI from the stored originals: your additions
  must survive its next run, as City 2's do).
- `backups\2026-11-21-getup-radio-admin\tools\map_marks_check.lua` (builds both maps from disk on fakes, in edit
  mode): the base of your check.
`CLAUDE.md` in the root is 1.7 MB: never read it whole; grep it.

## Rules
- **Touch only** new files in `[update 2 tree\map-expansion\` named below, and `layout.lua` there for the two small
  additions named below. Nothing in `src\`, `build\`, `backups\`, `CLAUDE.md`, memory, City 2's or mt2's folders. No
  Studio call of any kind, no git, no agents of your own. If a script in `src\` has to change beyond what the builder
  writes, do NOT change it: write the proposed change as a note in your report with the exact old and new lines.
- The builder: edit mode only; `common.lua`'s guard; modes "dry" (what it would write and the counts, writes nothing),
  "apply", "undo"; re-runnable (apply twice = the same text); ChangeHistory waypoints before and after; every inserted
  piece between its own markers `--[[MXB]]` .. `--[[MXE]]` (rows in other files: one marked line each) so undo takes
  out exactly its own; the new text of every script is compiled with `loadstring` and its data sanity-checked before
  anything is written (as City 2's does).
- Plain ASCII, LF. Comments say why. No dead code, no unused options, nothing speculative.

## Files to write
1. **`75_map.lua`** (`C, mode = ...`), writing through `ScriptEditorService:UpdateSourceAsync`:
   - **`UI/MapData`** (and the same change in `ServerStorage.MT2Assets.MapOriginals.MapData` when that StringValue
     exists):
     - `bounds`: the line as it stands today is exactly
       `bounds = { -2300, -1550, 11150, 2950 }, --[[C2 bounds: max x was 3600]]`; it becomes the layout's
       `W.Bounds` (x -2300 .. 15412, z -1550 .. 10712) with a marked note of what it was; undo restores that exact line.
     - `water`: the new sea, everything of the new bounds south of z 2,950 that is not the island: in bands 96 studs
       deep (z), per band at most one rect west of the island and one east of it, found from `W.sdf` (water where
       `W.sdf > 20`; the island is convex, so a band's land is one stretch); neighbouring bands with no land merged
       into one rect. Nothing north of z 2,950 is added.
     - `sand`: the island's beach: per band the two shore strips where `-14 < W.sdf <= 20` (a rect each, at least 24
       wide so it shows), and the same along the island's north and south ends.
     - `urban`: City C's paved box (expose it from `layout.lua` as `W.CityC.paved = { x0, x1, z0, z1 }`: the layout's
       own `PAVED`; this is the first of your two allowed layout additions).
     - `buildings`: every Model under `Map.MXBuildings` with attribute `C2Rect` ("cx,cz,ux,uz,hw,hd": City 2's form).
     - `districts`: `CoralKey = { x, z }` = the middle of the ring's box.
   - **`UI/MinimapPOI`** (and `MapOriginals.MinimapPOI` when it exists): ONE row in DISTRICTS,
     `{ id = "CoralKey", label = "CORAL KEY" }, -- MX SOUTH (...)`, inserted right after City 2's HALO CITY row (its
     exact text is in `city2\75_map.lua` `POI_ROW`); if that row is absent, after the UPTOWN row. Nothing else of that
     file changes; `Marks` and `PLACES` are not touched.
   - **`UI/MapRoadNames`** (and `MapOriginals.MapRoadNames` if such a value exists): names for the new highways only,
     as rows of `NAMES` on one marked line: the Coast Bridge's three chains (`CoastBridge`, `CoastBridgeStub0`,
     `CoastBridgeStub1`) = "Coast Bridge", the Halo Bridge's three = "Halo Bridge", `CRing` = "Coral Loop". Check
     `nameOf` really reads a chain's name that way (`edge.road`); if a name needs another route in, say so instead of
     guessing. The island's streets get no names in this step.
   - The report (every mode): per target its bytes before / after and the counts (water, sand, urban, buildings,
     shore points, bounds).
2. **`94_map_check.lua`** (read only; edit mode; creates nothing in the place: any GUI it builds lives under an
   unparented ScreenGui or is destroyed; reuse `map_marks_check.lua`'s way of loading the place's own modules on
   fakes): numbers for the report the user's coordinator asked for, each for the place's CURRENT scripts, so it can be
   run before and after "apply":
   - MapData: bounds; items per layer; the tiles that hold items (count) and how many frames `MapLayers` builds when
     every tile is shown (`layers:count()`), and the time that takes;
   - the minimap on a PC and a phone HUD size: canvas size in px, tiles shown and frames built with the player at
     Downtown (0, 0), at Halo City (8900, 576) and at Coral Key's middle; that the island's middle and the far end of
     each bridge lie inside the canvas;
   - the world map for 1920 x 1080, 1366 x 768 and a phone 852 x 393: `kMin`, `kMax`, the opening zoom, the zoom at
     which the whole world fits, px per stud there (how wide a 96-stud highway and a 36-stud street draw), and whether
     the opening view can still pan to every corner;
   - names: CORAL KEY's anchor inside the bounds and on the island (`W.sdf < 0`); the road names resolved for the
     seven chains.
   Returns one text report; no pass / fail theatre: numbers, and a line for anything that is plainly wrong (a tile
   count or frame count several times the old one, a fit zoom under which a highway is thinner than 1 px, an anchor
   off the land).
3. **`reports\C.md`**: what each file does in two lines; the exact strings the builder anchors on in each script (so
   the reviewer can check them against `src\`); every assumption you could not check without Studio (name the line);
   what in `UI/WorldMap`, `UI/Minimap` or `UI/MapLayers` you expect to need a change for a world this size, each as
   the exact old and new lines with the reason, NOT applied; how City 2's `75_map.lua` and `mt2\mapdata.lua` behave
   after yours has run (their anchors: the bounds line changes); what you were asked for and did not do.

## Allowed edits outside the new files
`[update 2 tree\map-expansion\layout.lua`: `W.CityC.paved` (above), and, only if you need the island's outline as
points for the beach, `W.Island = { corners = ISLAND, round = ROUND }`. Copy the file to `pre\before_map\layout.lua`
first. Nothing else in it changes.

## Done means
The three files exist, read cleanly top to bottom and follow the rules. Reply with a summary under 250 words: files
written, the anchor strings, assumptions not checked, proposed (unapplied) changes to the map UI, anything not done.
