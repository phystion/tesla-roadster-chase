# Report H: the maps and the street kit follow the regions (contract `contracts\H_maps_kit_main.md`)

Files only: no Studio or MCP call, no play test, no git, no agent. ASCII, LF. Each file was copied first to
`pre\before_H\` (this folder's five builders and `10_clear.lua`, `layouts\main.lua`, `layouts\south.lua`, City 2's
`45_signals.lua`). The coordinator's fixes in `layouts\main.lua` (the if-expression `end`, `density = 0.35`,
`W.TrafficCap`) and in `..\city2\60_world.lua` are kept.
Checked offline in the session scratchpad
(`C:\Users\physt\AppData\Local\Temp\claude\b07dc0221fa454cb\a97a133f-102d-4c53-ae8f-953c4e45b1e8\scratchpad\`):
`mirror_map.py` (75_map's pieces for both regions, against the old 75_map for south, a coverage test, and the MapData
text edits of both regions in every order on today's `src\Client\UI\MapData.lua`), `mirror_kit.py` (50_sidewalks
against the old block algorithm, the mainland's sidewalks, signals and stop signs by City 2's and RoadNetwork's rules),
and `luacheck.py`. That last one is a block checker that tells if-expressions from if-statements. It passes 7 working
scripts of the project and catches the `end` the coordinator removed. All 16 of my Luau files pass it.

## The files (two lines each)
- `75_map.lua` (dry / apply / undo): regional. What a region draws is its layout's `W.Map`. Its pieces go between its
  own markers: south `--[[MXB]] .. --[[MXE]]` (as before), the mainland `--[[MXMB]] .. --[[MXME]]`. Its rows in
  MinimapPOI / MapRoadNames carry the comment `-- MX SOUTH` / `-- MX MAIN`. Each "undo" takes out only its own, in
  either order (the bounds line: below).
- `94_map_check.lua` (read only): the same numbers for whichever region is set (`W.Map.check`: where the minimap is
  looked at, what the canvas must hold, the highway and street whose widths are read; brackets = without that
  region's markers). Its LEAST ROAD WIDTHS part and "stage" mode are as before, centred on the region's name.
- `45_signals.lua`: per grid of `W.Grids`, City 2's builder with that grid's prefix, its own lights (W.Signals by
  prefix) and folders `Map.MXLand.Signals<tag>` / `StopSigns<tag>` (south's: SignalsC / StopSignsC). Undo removes the
  region's grids' folders.
- `50_sidewalks.lua`: per grid, both sides of every street, broken where a street crosses or leaves. The grid's runs
  own the corner squares (south's City C, given as xs / zs: its east-west streets). A joining run starts 100 along,
  past its exit / merge lanes; links break the outside strip. Folders `Map.MXLand.Sidewalks<tag>`.
- `10_clear.lua`: the layout's `W.PaintOut`, the old roads' paint a new road makes wrong (the Midway's stop line),
  found by geometry and moved into `MXRemoved.<beds>` in an ObjectValue "PaintOut" that keeps its SurfaceGui. This is
  part of "dry" / "apply" / "undo", plus a new mode "paint" (only the strokes).
- `layouts\main.lua`: `W.Map` (over-boxes, desert and its grass pads, JACKPOT CITY, 17 road names, the check's places),
  `W.PaintOut`, `FAR` (each highway's last vert), `joinClear` in `W.Grids`, Jackpot's east link (the Mesa Road, 70
  wide with its barriers). `layouts\south.lua`: `W.Map` (south's values as 75_map had them) and
  `W.CityC.prefix / district`.
- `..\city2\45_signals.lua`: option `lights` (the junctions to light; nil = W.Signals, so City 2's own run is unchanged).

## The bounds line (MapData and MapOriginals.MapData)
- Base: `bounds = { -2300, -1550, 11150, 2950 }, --[[C2 bounds: max x was 3600]]`.
- South alone: its line as today, `bounds = { -2300, -1550, 15412, 10712 }, --[[MX bounds: max x was 11150, max z 2950]]`.
- The mainland lays its numbers over whatever stands and ends the line with a note of those under them. Today (south
  on) the line becomes:
  `bounds = { -10712, -10312, 15412, 10712 }, --[[MX bounds: max x was 11150, max z 2950]]--[[MXM bounds: under them -2300, -1550, 15412, 10712]]`
  The mainland's "undo" puts the noted numbers back. South's "apply" / "undo" lift that note, do their own swap and lay
  it again, so the order of the four runs does not matter.
- Mirror, on today's file: the mainland's apply then undo gives it back byte for byte. Applying twice gives the same
  text. In either order, both on gives the same data. Each undo leaves exactly the other region's data, and both undone
  give the base.

## The numbers
**The mainland's map items** (mirror_map.py on `layouts\main.lua`'s W): it draws only in three boxes (`over`): west
of x -2,300 (every z), north of z -1,550, and x 11,150 .. 15,412 down to z 2,950. Inside them, the old map's MapData
and south's sea do not draw.

| kind | count | what |
|---|---|---|
| water | 317 | 253 in bands: 234 bands with land, 4 runs with none (each one rect); 64 round the shore. The south side's strip (straight along z 2,290) is cut at the old map's box, the rest lie whole in the boxes. |
| sand | 125 | 64 the beach (the same ring nearer in), 61 the desert (bands + its 7 sides' strips, less the grass pads) |
| urban | 1 | Jackpot City's paved box, x -300 .. 1,300, z -7,400 .. -4,200 |
| buildings | 0 | none are built |
| districts | 1 | `JackpotCity = {500, -5800}` |

- MapData rows: water 190 -> 507, sand 89 -> 214, urban 152 -> 153; 32,651 -> 45,422 bytes.
- MinimapPOI gets one row (131 bytes): `{ id = "JackpotCity", label = "JACKPOT CITY" }`. MapRoadNames gets one row
  (507 bytes, 17 chains): Eastway x3, Halo Bridge North = "Halo Bridge", Halo Spur x3, Mesa Road x3, North Spur x3,
  Westway x3, `JStrip = "The Strip"`. The towns have no name.
- MapLayers tiles holding MapData's rects (roads not counted): 92 (base), 139 (south on, today), 241 (both on).
- Coverage, a 23-stud grid of 664,154 points over the three boxes:
  - water: every point with W.sdf over 21 is under water; water lies on the shore band at 9 points only (W.sdf down
    to 18.2: the arcs' chords, as south's).
  - beach: every point of -13 .. 19 is sand; sand reaches at most 1.3 further inland (-15.3) at chords.
  - desert: every point 1 or more inside it is sand, but two slivers by the north town's pad (a 7-stud grid finds 10
    points, at x 618 .. 620 and 1,983 .. 1,990, z -3,200 .. -3,150). No sand on a grass pad.
  - the two inward (sharp) corners at the north cape: no water piece's corner is nearer the shore than 20.00.
- The march along the lines: 114,914 steps, 1 s in Python.

**South is unchanged.** The regional code's south water (143) and sand (47) rows are string for string the old
code's, and the place's own text. So south's "apply" run again writes today's MapData byte for byte; its "dry" should
show `UI.MapData: 32651 -> 32651 bytes`.

**Sidewalks** (mirror_kit.py):

| grid | parts | notes |
|---|---|---|
| J (Jackpot City) | 49 | 10 blocks x 4 + 9 round the outside: west broken at the 4 links, east at the Mesa Road |
| TW (west town) | 29 | |
| TE (east town) | 29 | |
| TN (north town) | 55 | |
| mainland | 162 | |

- No two overlap. None lies on a road deck (tested against every chain's trimmed deck). The longest is 1,915 (part
  limit 2,048).
- In the towns, no sidewalk part lies in the 60-stud yard strip beyond a residential street's sidewalk. With
  east-west owners (south's rule) TW and TE had 18 each: the main street's sidewalks ran through the corner yards;
  hence corners owned by the runs.
- South: 180, the same 180 rects as the old block algorithm (an exact set match; south's links became 16 on 11-21,
  HIGHWAYS.md "170 -> 180", so 180 stand today).

**Lights and stop signs** (City 2's builder rules, RoadNetwork.approachControl on the mainland's network):
- Jackpot City: lights at 8 junctions, 30 poles (one per approach).
- Stop signs, 16 on the mainland:
  - Jackpot City 3 (MXJ_1300_m4840 / m6120 / m6760: the T's where cross streets end on the back street);
  - west town 1 (MXTW_m6800_1000) and east town 1 (MXTE_7900_1600), where each main street ends;
  - north town 11 (the T's on its two edge streets, and the main street's end MXTN_1900_m2950).
- The towns' 4-way crossings get none: approachControl gives "stop" only to an approach with no straight-through
  partner, so AI traffic does not stop there either.
- The three towns get empty `Signals<tag>` folders: City 2's builder makes both of its folders.
- South's "dry" should read as today: grid C, lights 76 poles at 19 junctions, stop signs 8.

## Breakables (`build\map\breakables.lua`, not changed)
- **Sidewalk parts: not breakable.** They are plain Parts named Sidewalk; the pass tags only Models of its kinds (Tree,
  Lamp, PowerPole, Bench, BeachUmbrella) and escapes' single-part Breakables. They are pavement 0.4 over the road, as
  Downtown's.
- **Signal poles and stop signs: breakable as built.** City 2's 45_signals tags each model Breakable itself (Kind Signal
  / Sign, Base, HitRadius, CoreTop, Height, OwnBreakable, pivot at its base). The pass clears only Model tags without
  OwnBreakable and its kinds do not match them (no Head / Glow), so it leaves them as they are.
- **The street lamps on the sidewalks** (the road layer's: Pole + Head + Glow) are the pass's Lamp. It ran after the
  mainland's roads (6,099 tags), so they are tagged already.
- No fences or yard props are built here (the user's "crash into fences" is for the houses to come): the yards are
  left clear for them.

## The Midway's old stop line (`10_clear.lua`, mainland)
- `W.PaintOut` (`layouts\main.lua:332-346`): from City 2's own Midway chain, the stop bar 2.5 before its deck's end
  (trim1 33), from 1.6 to 31.8 right of travel, 1.2 wide: x 6,914.5, z 577.6 .. 607.8.
- 10_clear finds every frame "Line" in a SurfaceGui "Paint" on an old road part there whose centre lies on that line
  and whose long axis runs across the road. Its place is worked back from lib's paintSeg.
- It moves the frames into `ServerStorage.MXRemoved.MainBeds` in an ObjectValue "PaintOut" whose Value is their
  SurfaceGui: the deck parts are all named "Deck", so a name path could put them back on the wrong one.
- To run, with `_G.MX_REGION = "main"`: `C.run("10_clear.lua", "dry")` lists the stroke(s) ("paint (the Midway's old
  stop line) a stroke on ...Deck at (6914, 0, 593)"); then `C.run("10_clear.lua", "paint")`.
- Undo: the waypoint "Before MX Main clear (paint)" for the stroke alone, or 10_clear "undo" (every MainBeds thing
  back). A fresh "apply" includes it.

## Assumptions not checked without Studio (file:line)
- `75_map.lua:384`, `:387-388`: the bounds line in UI/MapData and MapOriginals.MapData is
  `\tbounds = { <4 integers> }, <comment>`, today south's (its 75_map wrote both).
- `75_map.lua:112-146` with `layouts\main.lua:820, 844-848`: MapData's own rects draw x -2,300 .. 11,150, z -1,550 .. 2,950,
  and south's sea from z 2,950. Two strips of old terrain in the mainland's boxes draw by the mainland's shore (z 2,290):
  x -2,800 .. -2,300, where the old shore is about 2,332 (MapData's shore line at x -2,300), and City 2's slab
  x 11,150 .. 11,424 (its shore 2,326). Up to 42 studs off, along 500 and 274 studs.
- `75_map.lua:81-107`: W.sdf is a true distance (layouts\main.lua polyD), so a step of its value cannot cross the
  shore. No land or water of the layout is under 1 stud.
- `75_map.lua:169-172`: the land's two inward corners stay sharp (the layout's rounding: its comment, CORE).
- `75_map.lua:231-354` + `layouts\main.lua` (DESERT, PADS): the ground's sand is the DESERT polygon less the grass pads
  (rule 4 before the desert in W.height) and the shore band.
- `75_map.lua:390`, `:394`: MinimapPOI holds HALO CITY's row (src line 92) and MapRoadNames ends NAMES as before. The
  mainland's row goes after HALO CITY's too, so with both regions the order of the two rows follows the runs.
- `10_clear.lua:93-118`: the Midway's last stretch runs due east into (6950, 0, 576) and its stop bar is one or two
  frames on its last deck part(s) (City 2's 40_roads: `bars` at total - 2.5, side 1, lanesW 66 for a highway). If none
  matches, "dry" lists none and "paint" moves 0.
- `10_clear.lua:53-55`: an ObjectValue keeps its Value while in ServerStorage and across a save.
- `45_signals.lua:31-37`: each grid's node names begin with its prefix (layouts' nodeName / crossName).
- `50_sidewalks.lua:86` (`joinClear` = reach + 20 = 100): the slip lanes reach no further along a joining run than its
  `reach` (RoadNetwork.lua:2665, "reaching its lane `reach` studs along it"). There the run's lamps start.
- `50_sidewalks.lua:143-150`: every grid's chains carry its district and stand at one height.
- `94_map_check.lua`: the chains `Eastway` and `TWSt0_0` are in RoadNetwork under those names (60_world wrote them).
  The brackets' bounds are W.OldBounds: for the mainland, south's, right while south's pieces stand (they do).

## Order to run (main place; runner as before, `_G.MX_MAIN = true`)
Mainland (`_G.MX_REGION = "main"`):
1. `94_map_check.lua` (before), `75_map.lua` "dry" -> "apply", `94_map_check.lua` again. Then the three UI scripts
   read back to `src\` and `pack.py`.
2. `45_signals.lua` "dry" -> "apply".
3. `50_sidewalks.lua` "dry" -> "apply".
4. `10_clear.lua` "dry" -> "paint".
5. `90_check.lua` "count" (parts / lights near Jackpot City and the towns). The breakables pass need not run again:
   the poles tag themselves.

South (`_G.MX_REGION` unset): nothing has to run. As a check that the regional builders reproduce it: `75_map.lua`
"dry" (32,651 -> 32,651), `45_signals.lua` "dry" (76 / 19 / 8), `50_sidewalks.lua` "dry" (180).

Undo, mainland: `10_clear` "undo" (or the "paint" waypoint), `50_sidewalks` "undo", `45_signals` "undo", `75_map`
"undo" (then read back). The two regions' 75_map runs undo in either order.

## Asked for and not done, or done differently, plainly
- **The towns' pads on the maps: nothing drawn.** The Suburbs draw today as the default ground (grass) with their
  houses' footprints, no pad, and the towns' pads are grass. Footprints come with the houses.
- **Jackpot City's paving** is the world's paved box (the edge streets' centre lines, `JACKPOT`), as the ground has
  it. The outer halves of its edge streets and their outer sidewalks stand on its sand pad.
- **The sea** is south's method made general:
  - bands per box, with the land's stretches marched for (the mainland is not convex) instead of south's
    golden-section search, which south keeps;
  - a ring along the shore whose sides stop where their inner edges meet at the two inward corners;
  - ring pieces cut to the boxes (only the straight south side needs it).
- **Corner ownership**: runs own the corners (not east-west streets, as south's City C keeps), so the towns'
  residential streets keep their 60 clear.
- **Stop signs** stand only where the game's own rule puts them; the towns' 4-way residential crossings have none.
- **"Mesa Road"** is the new highway's map name as asked; the old map already names West3 "Mesa Rd". Two roads with
  nearly one name: for the user to judge.
- **reports\E.md** line references into `layouts\main.lua` are a few lines off since the coordinator's and these
  additions; not rewritten.
- `mt2\mapdata.lua` (remakes the scripts from MapOriginals) would keep both regions' pieces as data but drop their
  markers and the bounds note, after which each region's "undo" refuses at MapData. Undo both before such a run if
  their map data must go. City 2's own 75_map still refuses while south's line stands (report C).
- Not verified at all: anything in Studio, either map on screen, the strokes' frames as they really lie.
