# Report B: the city kit of stage 1 (contract `contracts\B_city_kit.md`)

Files only. Nothing was run, in Studio or anywhere: no Studio call, no upload, no git, no agent. Plain ASCII, LF.

## The files (two lines each)
- `45_signals.lua`: City C's traffic lights and STOP signs by City 2's own builder (`C.city2("45_signals.lua", opts)`):
  lights at every W.Signals junction, a sign on each "stop" approach at the city's own crossings (nodes `MXC_`). "dry" / "apply" / "undo"; owns `Map.MXLand.SignalsC` / `StopSignsC`.
- `50_sidewalks.lua`: Downtown's sidewalk on City C's grid: per block one ring of 4 rectangles from the deck edges in,
  plus the same round the grid's outside (cut at the 6 links). 40 blocks x 4 + 10 = 170 parts. "dry" / "apply" / "undo"; owns `Map.MXLand.SidewalksC`.
- `55_buildings.lua`: the night tower (`nightTower`), the lots of every block, the kind / height pick, the parts and
  lights budget, and the placing through City 2's kit. "dry" / "apply" / "undo" / "sample" / "sample-undo"; background `_G.MX_Buildings`.
- `80_ridewalls.lua`: City 2's ride-walls pass told to pick `Map.MXBuildings.CityC` and `.Sample` too, so they get
  RideFaces and nothing else is un-tagged. "dry" / "apply" (background `_G.MX_RideWalls`).
- `92_solid_check.lua`: read only: per building the 5 x 5 roof rays, the wall rays from 40 out on its street sides, its
  base against the terrain at its corners, overlaps (GetPartsInPart). Background `_G.MX_SolidCheck`, report = counts + first 20 failures.

## Choices the contract left to me
- **Sidewalk ring = 4 mitre-free rectangles** (the two along the block's streets run its whole width, corners included;
  the two along its avenues fit between them): 4 parts a block instead of 8, nothing overlaps, every joint square (no
  coplanar overlap: Downtown's Corner parts lay on its slabs and had to be lifted 0.03-0.05). All named `Sidewalk`.
  Top = road top + 0.4 (Downtown 0.8 on 0.4), bottom 1 under `W.CityC.ground`; Cobblestone + `L.MV.Path` + `L.C.Sidewalk`
  (city.lua's), CastShadow off, tag `PerfNoRoadShadow` (what Downtown's carry; no code in `src` / `build\tools` reads a
  tag or a name off sidewalks: `Shared/Peds` walks the RoadNetwork's `sidewalk` widths, its feet find any floor by ray).
- **"about 66 blocks x 8"**: the grid of STAGE1 has 10 x 4 = 40 blocks; with 4 parts each and the outside, 170 parts.
- **The outermost blocks' outer sides**: read as the far side of the grid's outer streets (pedestrians walk both sides
  of every street with a `sidewalk` width), one strip per side between links: north / south 3 pieces, west / east 2.
- **Lots**: each street side (N, S) is split into 3 or 4 lots wall to wall; the two end lots are the corner lots. Each
  avenue side holds 1 or 2 lots between the corner lots; its span and the two corner lots' depths are drawn together so
  it fills exactly with 6-stud gaps. An avenue-side lot is never deeper than the corner lots' frontages, so it keeps 6+
  from each row's second lot. Middle of the block: 130+ studs each way left open.
- **Heights**: (60 + 360 x m) x (1 on a boulevard, 0.7 else) x 0.8..1.2, clamped 60..420; m = 0 at the ring, 1 on its
  middle line (box metric of the ring). A pack takes the model whose height, scaled down to fit the lot (never up), is
  nearest the wish and 60..420; if none, the lot becomes a night tower (counted in the dry report).
- **Budget**: planned before anything is built, with exact counts (night towers by formula, packs = their model's
  parts / lights, kit towers = an L.building built off the place and counted, + its Foundation). The block most over,
  that still has a pack, swaps its heaviest pack for a night tower; repeat; then every block centre is asserted.
- **The sample**: the full plan and budget run, then block (4, 2) alone is built; its south row's first three lots
  become the three variants in order: `C4_2_S1` Edges, `C4_2_S2` Crown, `C4_2_S3` Twin (the rest as planned).
- **Wall rays of the check**: from 40 out on each side that has a road deck there, at the side's middle and halfway to
  each end, at 6, 30, Height - 6 over the terrain, toward the building.

## The night tower (55_buildings.lua, `nightTower(parent, cf, w, d, h, rng, opts) -> Model`)
Parts = 2 + lines + one panel per lit face; SurfaceGuis = lit faces (1 on a mid-block lot, 2 on a corner lot, never 3
in this layout, asserted at most 3):
| variant | lines | parts (1 / 2 / 3 lit faces) | SurfaceGuis |
|---|---|---|---|
| Edges | 4 vertical edge lines, white | 7 / 8 / 9 | 1 / 2 / 3 |
| Crown | 4 crown lines round the top, cyan | 7 / 8 / 9 | 1 / 2 / 3 |
| Twin | 2 lines on the front corners, cyan | 5 / 6 / 7 | 1 / 2 / 3 |

What each piece is (all anchored, CanTouch off, Smooth; no Neon; no new asset id):
- `Shaft` (solid, the body, w x h x d): Glass in `L.C.Glass` (16, 20, 28), Reflectance 0.14 = `L.building`'s glass
  body (Downtown's showroom, City 2's Core towers); Crown variant: Concrete + `L.MV.DarkConcrete` ("Fine Particles
  Concrete": Uptown's planters, the Downtown parking garage's walls) in `L.C.Stucco[3]` (34, 36, 40), lib's dark-facade
  palette. Not named `Body`, so City 2's KIT_LIFT and stretched glass leave it alone.
- `RoofBox` (solid, half the footprint, 2.6 tall: under the check's 3): Metal + `L.MV.MetalSheet` ("Roof") in
  `L.C.Metal` = `L.building`'s PlantRoom.
- `TowerLight` / `Crown` lines (no collision, no shadow, 0.6 x 0.6 centred on the edge or face plane = 0.3 proud):
  SmoothPlastic in `L.C.LampCool` (225, 232, 255; the LED street lamps) or `L.C.Cyan` (95, 227, 255; the Roadster
  cyan). Tag NightLight; day look = finish.lua's for those very names: TowerLight SmoothPlastic (190, 190, 184) (also
  `C.lamp`'s glow by day), Crown Glass (28, 34, 44).
- `WindowCover` (no collision, no shadow, 0.2 thick, 0.3 off the face, over the window area): Glass (28, 34, 44),
  Reflectance 0.2 (finish.lua's lit-window day colour, L.building's window glass). Tag NightLight: Transparency 1 at night,
  0 by day.
- SurfaceGui `Windows` on the Shaft's street face: LightInfluence 0, Brightness `L.LIT_BRIGHTNESS` (1.15), MaxDistance
  1200 (both `L.litFinish`'s), PixelsPerStud 4. **No image**: none in the game fits (no tiled image in `src` or the
  builders), so the grid is built from at most 12 Frames a face: rows x bays (rows = window height / 40, bays = what is
  left of 12, each 14+ wide), each Frame cut by a UIGradient (Rotation 90) into four floor ribbons, 60 % of them lit,
  in `L.C.WindowWarm` (240, 168, 96) / `L.C.WindowCool` (186, 200, 228), lib's lit-window colours (one in five Frames
  takes the other). Tall towers come out as full-width ribbons (up to 48 storeys), low ones as a grid (up to 11 bays).
- **Why a panel**: `DayNightController.setNightLight` switches only Lights and BaseParts, never a SurfaceGui, so the
  SurfaceGui itself cannot be "tagged the way existing lit things are" to any effect. The always-lit gui sits behind a
  NightLight part that is dark glass by day and gone at night: +1 part per lit face, no change to `src`. (A controller
  change switching `SurfaceGui.Enabled` by the tag would save those parts; not mine to make.)
- Built in the night look, as `C.lamp` and finish.lua do: in edit mode and on the server the windows show lit.

## Options added to City 2 files (each copied first to `pre\city2\`)
- `city2\45_signals.lua`, second argument `opts` = { root, prefix, signals, stops, dry }. nil -> `{}` -> root "City2",
  prefix "C2" (`string.sub(jn, 1, #"C2")` = the old `string.sub(jn, 1, 2)`), folders "Signals" / "StopSigns", not dry:
  the same statements in the same order and the same report string. `dry` makes no folder and no part (counts only).
- `city2\55_buildings.lua`: mode **"kit"** returns `{ rect, free, span, foundation, remember, tower, pack, SIZE, SINK }`
  and builds nothing (no other mode reaches that return); `CX, CZ` moved below it (only core / market / band / shore /
  spire use them, all defined after it), because the new layout has no `W.City`. **`r.gap`**: `free` uses a rect's own
  clearance when it has one, else 14; City 2 never sets it. **`tower` / `pack` return their Model instead of `true`**
  (still `false` when there is no room): every City 2 caller only tests the result for truth or ignores it.
- `city2\80_ridewalls.lua`, second argument `more` = building folders as paths under Map. nil -> the injected text is
  the old one exactly, `tally` is the old counting loop over City2Buildings, the report string is unchanged.

## Assumptions not checked (no Studio)
- `55_buildings.lua:45`, `45_signals.lua:26`, `80_ridewalls.lua:32`: A's `common.lua` has `C.city2(path, ...)` (its
  contract's name) and City 2's C shape (`world`, `lib`, `map`, `landRoot`, `own`, `waypoint`, `count`, `with`,
  `groundY`, `fetch`, `ROOT`, `rootName`). A's files were not on disk while I wrote, so nothing of theirs was read.
- `45_signals.lua:8`: A's city chains carry `root = C.rootName` ("MXSouth") and its crossings are named `MXC_...`;
  otherwise "dry" reports 0 stop signs.
- `50_sidewalks.lua:33-34`: the city's chains carry `district = "CityC"` and `pts` (City 2's shape), all at one height.
- `50_sidewalks.lua:39`: the ground under the sidewalks is Pavement (`W.CityC.box`); if the outer strips lie outside
  the box on Grass, blades may show through (no terrain is capped here).
- `55_buildings.lua:182` / `196`: at least one Pack model has 26..29 BaseParts (asserted, the count of each is in the
  dry report); if few qualify the city has few pack designs: widen `PACK_PARTS`.
- City 2's `free` with A's layout: `W.sdf` negative inland and `W.roadGap` = studs to the nearest deck edge, as City 2's
  are; lot fronts stand 14 (16 on a boulevard) from the deck edge, its "road" test wants 12.
- `55_buildings.lua:75` (`COVER_OUT`): 0.3 of air is enough for the opaque panel to hide the gui by day at a distance,
  and a fully transparent panel is skipped by the renderer at night.
- `55_buildings.lua:96-122`: Rotation 90 runs a UIGradient top-down; keypoints 0.001 apart give sharp ribbon edges;
  `//` (floor division) parses in Studio's Luau.
- `55_buildings.lua:183`: "avenues 4-5, streets 2-3" taken in W.CityC's 1-based indexes: x 7278 .. 7764, z 7185 .. 7650,
  south side on the Strip, west side on boulevard avenue 4.
- `92_solid_check.lua`: rays and GetPartsInPart meet a pack's MeshParts by their collision geometry; a pack with a
  stepped or cluttered top can fail the strict roof test (it reports by name; night and kit towers should pass).

## Order to run (runner: `local C = loadstring(...GetAsync(BASE .. "common.lua"))()`, then `C.run(file, mode)`)
Sample first (G4), after A's terrain and roads stand (`span` needs the island's ground, the check needs the decks):
1. `55_buildings` "dry" (plan + budget) -> "sample" (poll `_G.MX_Buildings`)
2. `80_ridewalls` "apply" (poll `_G.MX_RideWalls`), then `92_solid_check` (poll `_G.MX_SolidCheck`)
3. the user's look; then `55_buildings` "sample-undo" ("apply" refuses while the sample stands)
For real, in stage 1's order, after A's `60_world` "net":
4. `45_signals` "dry" -> "apply"
5. `50_sidewalks` "dry" -> "apply"
6. `55_buildings` "dry" -> "apply" (poll)
7. (A's border, traffic, breakables) -> `80_ridewalls` "apply" (poll) -> `92_solid_check` (poll)
Undo: `55_buildings` "undo", `50_sidewalks` "undo", `45_signals` "undo"; the ride-walls pass by its own waypoint
"Before ride-walls pass (with City 2)" (it rewrites the whole map's tags, so it has no folder to remove).

## Asked for and not done, plainly
- Corner parts: none (4 rectangles a block, as the contract allowed); the count is 170 parts, not ~528.
- The window gui is not itself switched by day / night (the switch cannot do guis); a NightLight panel per lit face
  does it. No existing image was used (none fits).
- `footOf` is not in the kit's table: my builder never calls it; it works inside `foundation`, which is exposed.
- `80_ridewalls` has no "undo" mode (see above); `92_solid_check` has no modes and returns its report through
  `_G.MX_SolidCheck` (it runs in the background), not as the call's return value.
- The budget counts what the contract names: buildings + roads at 1,300 / 110. The sidewalks (170 parts in all) and the
  signal poles and stop signs (a few hundred parts, no lights) are not added on top; if they are not inside the measured
  "roads" share, the real figure round a block is that much higher.
- Not done because not asked: no terrain capping under the sidewalks, no props, no lamps of my own (the roads' lamps
  stand on the sidewalks, 3 in from the deck edge), no NightLight work outside my towers.
- Two leftovers of City 2's kit on my buildings: `remember` sets attribute `City2 = true` (read only on Map.Bounds /
  EdgeWall pieces, so harmless), and a kit tower keeps City 2's KIT_LIFT (5 up on its own Foundation).
- Watch-outs: from now on run this `80_ridewalls`, never City 2's alone (it would un-tag City C); re-running
  `build\map\finish.lua` would drop the window panels' NightLight tag (windows then lit by day too): re-run `55` after it.
