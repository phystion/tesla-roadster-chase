# Contract T: THE FILL BUILDER'S KERB TREES STAND ON THE KERB IN EVERY CITY

You change ONE existing Roblox Studio builder (Luau), `57_fill.lua`, and write a report. You do NOT run anything in
Studio and use no MCP: the planning session reads every changed line, runs it and fixes what running shows. Files
only, no git, no agents of your own.

Project root: `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape` (game "Tesla Roadster Chase").
Work folder: `[update 2 tree\map-expansion\`.

## Read first
- `57_fill.lua` (the whole file: it lays a city's buildings along each block's street sides in a STYLE per grid, and
  palms or trees along the kerbs: the part from "palms / trees along the kerbs" on), `50_sidewalks.lua` (where a
  grid's sidewalks really are: the same grid data), `common.lua`, `layout.lua`, and the four layouts in `layouts\`
  (`W.Grids`: south "C", main "J" / "TW" / "TE" / "TN", west "NH" with a diagonal avenue, east "EW" / "EE" / "ER").
- `HANDOVER.md` for the rules (never read the root's `CLAUDE.md` whole: 1.7 MB).

## The faults (found in the place on 2026-11-22)
1. **Summit City (grids EW and EE, style "summit", `trees = 190`):** all 240 kerb trees stood IN THE LANES: the road
   check reported trunks 7 studs either side of an avenue's centre line (`EWAv1`: "in the way at 90 studs, -7 across:
   Map.MXLand.PalmsEW.Tree1.Trunk"). They were removed by hand. The east grids differ from the others: they lie on
   the flanks of a ridge (their streets climb), their avenues' widths and the grid's `runs` / `crosses` rows may be
   written differently (read `layouts\east.lua` from "EW" on, and what `57_fill.lua`'s `half` / `inset` make of them).
   Also there: every kerb tree is planted at y 2 whatever the ground's height (`V3(k.x, 2, k.z)`), which is wrong on a
   slope.
2. **Neon Harbor (grid NH, style "harbor", `palms = 150`):** 45 of 587 palms stood on the diagonal avenue's decks
   (the grid's lines do not know the diagonal: `grid.diagonal`, `50_sidewalks.lua` reads its `cuts`). Removed by hand.
3. A kerb tree in snow should not be an autumn tree or a palm: for the "summit" style use the game's pine if
   `ServerStorage.MapProps` holds one (the builder may look for it at run time by name: `Pine`, `Pine1` ...; say in
   the report what it looks for) and otherwise plant none.

## What to change
- The kerb line: a kerb tree stands on the sidewalk, on its road-side edge, in EVERY grid of the four layouts,
  computed from the same data `50_sidewalks.lua` lays the sidewalk from; its height is the sidewalk's top there (at
  "apply" time: a ray down onto the part named `Sidewalk`; no sidewalk under it = no tree).
- None on or within 6 studs of any road deck: at "apply" time each planned tree is checked against `Map.Roads` (a
  small box query) and dropped if a part named `Deck` or `Barrier` or anything under `Map.Roads.SlipRoads` is there;
  the report line says how many were dropped and why.
- None across a diagonal avenue (`grid.diagonal`), none on a lot in `TAKEN`.
- Nothing else changes: the buildings' placement and styles, the seeds (a re-run must lay the same buildings as today
  in every grid: prove it offline by comparing the plan before and after your change for each tag), `TAKEN`.
- Add a mode: `C.run("57_fill.lua", "trees", tag)` = take out and plant again ONLY the kerb trees of that grid
  (folder `Map.MXLand.Palms<tag>`), leaving its buildings as they stand; "dry-trees" = its plan without writing.

## Done means
`57_fill.lua` compiles in a real Luau (Lune at `C:\Users\physt\Desktop\Roblox Games\+1 Jump Verity\world2-work\tools\
lune.exe`, another project's tool, execute only: `require("@lune/luau").compile(source)`); you ran the kerb plan
offline for every grid of the four layouts on stand-ins and can say, per grid: how many trees, the least distance of
any from a road's edge, and that the building plan is unchanged; `reports\T.md` opens with STATE (kept true as you
go) and gives the cause of each fault with its line, each change with its lines, the offline numbers, every
assumption that needs Studio with its line, and how to run it. Files you own: `57_fill.lua`, `reports\T.md`. Touch
nothing else. Helper scripts stay outside the project; write files with your file tool, never a shell heredoc.
