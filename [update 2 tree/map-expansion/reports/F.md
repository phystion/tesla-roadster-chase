# Report F: the world map draws no road under a least width (contracts/F_maps_min_width.md)

Files only: no Studio, no MCP, no git, no agents. Nothing was run: there is no Luau compiler on this PC, so every line
was checked by reading only. `src\` and `build\` untouched.

## What I wrote
- `stage_maps\src\Client\UI\MapLayers.lua` (427 -> 531 lines; original in `stage_maps\pre\src\Client\UI\`).
- `stage_maps\src\Client\UI\WorldMap.lua` (one call + its comment, 1882 -> 1885 lines; original in `stage_maps\pre\...`).
- `94_map_check.lua` (294 -> 555 lines; original in `pre\before_min_width\94_map_check.lua`).
- `Minimap.lua` is NOT changed (it needs nothing: see below).

## How the canvas is scaled, and why this way
The world map's canvas is one Frame whose `Size` is `W * k` x `H * k` HUD units (`WorldMap.applyView`), inside a
panel under a `UIScale` of `ui.scale`. Every road is a rotated, fully rounded Frame sized and placed in **Scale** of
that canvas (`MapLayers:build`: `UDim2.fromScale((len + w) / W, w / H)`). So a zoom costs nothing in MapLayers today:
the canvas's size changes and every frame follows. `applyView` runs on every zoom change, which during a pinch or a
held LB / RB is every frame.

A least width in px is a width in studs that grows as the zoom shrinks, so the frames must be written again when the
zoom changes. Options weighed:
- **Rewrite widths on every zoom change:** every road frame on screen, every frame of a pinch. Refused by the contract.
- **A `UISizeConstraint` (MinSize) on every road frame:** no script work per zoom, but +1 instance per road frame
  (about doubles the frame count on phones), it only clamps the box, not the round caps' length (the rounded end
  moves in from the node by half the added width, so joins pinch), its MinSize under a parent `UIScale` and with
  `AnchorPoint` 0.5 is not something I can confirm without Studio, and the casing could not be kept "fill + 9 studs".
- **Chosen: widths in steps of the zoom.** `layers:zoom(px)` (called by `applyView`, every time, cheap) works out the
  zoom's step on a ladder of factor `LEAST.step` = 1.15. Only when the step changes do the least widths in studs
  change; the next `layers:show` (which `applyView` calls right after) writes them into the road frames of the tiles
  it shows, and only the frames whose width actually changes. A tile out of view keeps its old widths and catches up
  the next time `show` brings it into view (`cell.least ~= self.least`). No new instances; per road frame one small
  Lua table (`cell.roads`) so a tile can be fitted without walking its children.

### The rule, exactly (`MapLayers.lua`)
- `MapLayers.LEAST` (line 69): `highway = 2.0` px, `road = 1.0` px (every other kind: streets, boulevards, dirt,
  exits), `step = 1.15`.
- `MapLayers:zoom(px)` (line 366): `s = floor(log(px) / log(step))`; the widths are worked out for the step's LOWEST
  zoom `low = step ^ s` (<= px; line 378 guards a log rounded across the step): `least = LEAST / low` studs. So on
  screen a floored road is never under its least width and at most 1.15 times it. When both least widths are under
  the narrowest real road of their class (`self.narrowest`, from the roads), `least = nil`: no work and the frames
  exactly as before.
- `drawnWidth` (line 259): fill = `max(real, least)`; casing = `max(real + 9, least + 9)` = the drawn fill + 9 studs,
  the same 9-stud casing as today. With `least = nil` it returns the row's own width, the same number as before, so
  the frame is built by the same expression with the same value.
- `MapLayers:fit(cell)` (line 391): writes `Size` of a road frame only when its drawn width changed; counts the writes
  in `self.resized` (for the check).
- `WorldMap.applyView` (line 197): `S.layers:zoom(kz * S.scale)`: px per stud on screen = the canvas's units per stud
  x the panel's UIScale. `kz` (not `kx`) because a road's width is its frame's height (`w / H` of the canvas height).

### What the contract asked, point by point
- **Highways 2.0 px, other roads 1.0 px, one config table at the top of the file that owns them:** `MapLayers.LEAST`.
- **A highway always wider than a street:** a highway's real width (66 x 0.62 = 40.9 studs) is over every other
  road's in today's data (the widest others are 52 x 0.62 = 32.2) and its least width is twice a street's, so the
  drawn highway (`max(40.9, 2/low)`) is always over the drawn street (`max(<=32.2, 1/low)`). The check tests it.
- **Where the real width is larger, the picture is exactly today's:** per frame `max(real, least)`. One exception, by
  the step ladder: a road whose real width on screen is between its least width and 1.15 x it can be drawn up to
  1.15 x its least width (e.g. a highway really 2.1 px drawn up to 2.3 px). Making that exact needs a write per
  frame of a pinch; a smaller `step` narrows the band at the cost of more steps. The check counts every fill wider
  than least x step before and requires it unchanged.
- **Minimap identical, frame for frame:** the minimap never calls `zoom`, so `least` stays nil and every frame is
  built with the same numbers as before (`drawnWidth` returns `r[5]`). The only differences in memory: casing rows
  carry the road kind as a 6th field and each tile keeps its `cell.roads` list (Lua tables, no instances). The check
  compares every GuiObject on the minimap's canvas, before vs after, at Downtown, Halo City and Coral Key on the PC
  and the phone HUD.
- **Not every frame on every zoom step; only what is on screen, only when the zoom crosses a step:** as above.
- **Casings, lane paint, the elevated-road look, the names:** casings and the elevated casings stay "fill + 9
  studs" (never thinner than the fill; at the whole-world zoom 9 studs is ~0.1 px, as hidden as today). The maps draw
  no lane paint. Elevated roads (`elevCasing` / `elevFill`) follow the same rule by their kind. The road names
  (`MapRoadNames`) are placed on the road's centre line in fixed HUD-unit text sizes and never read a road's width;
  street names only show at `k >= 0.17`, far above any zoom where a street is floored (1 px needs k x scale < 0.045),
  so nothing about them changes. The boardwalk (`paths`) is not a road and is untouched.
- **Nothing else changes:** no new marker, badge, icon or instance.

## The cost (frames touched per zoom step, new instances)
- New instances: none. Per road frame one Lua table in its tile's `cell.roads`.
- Per frame of a pinch / held LB / RB: `zoom()` = one `math.log` and a compare; no writes.
- When the zoom crosses a step (every 15 % of zoom; a wheel notch or the + / - button, x1.25, crosses one or two):
  `show` walks the shown tiles' road frames and writes `Size` only on those whose width changes. The upper bound is
  every road frame (fills + casings) of the tiles in view; that happens only at the far zooms where the least widths
  bite, which are also where the most tiles are in view. **The real number is printed by the check** ("one zoom step
  in from the whole world: N road frames written"); I could not run it. The road frames on the whole map are the
  check's "items per layer" counts of casing + elevCasing + road + highway + dirt + elevFill (the last check: 2,687
  frames with every tile shown, ground and holders included).
- The check also prints how many steps lie between the whole-world zoom and the first zoom where no road is under
  its least width. Expect more for the 1 px class than for highways: the narrowest "road" edges set it (two edges of
  width 14 in RoadNetwork: 8.7 studs drawn, so floored up to ~0.115 px a stud).
- Panning at a far zoom: a tile entering the view after a step change is fitted once (its road frames, writes only
  where the width differs).

## The check (`94_map_check.lua`)
- `return C.run("94_map_check.lua")`: as before (Studio's scripts) + the new section for Studio's scripts alone.
- `return C.run("94_map_check.lua", "stage")`: `MapLayers` and `WorldMap` are fetched from
  `stage_maps/src/Client/UI/` through the relay (`C.fetch(C.BASE .. ...)`, the builders' way; `STAGED` at line ~70
  lists them); every existing section then measures the staged copies, and the new section shows before (Studio's)
  -> after (staged) side by side. Nothing is pushed or written by either mode.
- New section **LEAST ROAD WIDTHS** (line ~316): on this MapData and on a pretend world of 60,000 x 24,000 (the fakes
  allow it: the check hands the modules a MapData table, so `bounds` is set to `{ -30000, -12000, 30000, 12000 }`;
  the roads are today's RoadNetwork), on each of its three screens (PC 1920 x 1080, PC 1366 x 768, phone 852 x 393),
  at three views: the whole world (the zoom it fits at) and two zooms between it and the opening zoom (a third and
  two thirds of the way by ratio, centred on Coral Key). For each: the ring road CRing and the street CSt0_0 (fill and
  casing), the narrowest highway fill and other road fill shown, casings thinner than their fill. **Widths are read
  from the built frames** (`Size.Y.Scale` x the canvas height x the UIScale; the gui is never parented, so there is
  no `AbsoluteSize`), the chains' frames found by the centre `MapLayers:build` gives them.
  After vs before: fills that were wider than least x step before (no least width can reach them) must be unchanged;
  every outline (casing minus fill) must be as wide as before. With the staged MapLayers: the road frames written by
  one zoom step in from the whole world, the steps crossed, and the steps to the zoom where no road is floored.
  Minimap (mode "stage"): every GuiObject on its canvas (class, name, Size, Position, Rotation, Visible), before vs
  after, sorted and compared, at the three places on the PC and phone HUD.
- WRONG lines (after only): a highway fill under 2.0 px or another road's under 1.0 px; a casing thinner than its
  fill; the narrowest highway not wider than CSt0_0; a wide fill drawn otherwise; an outline of another width; any
  minimap frame different.

## Assumptions I could not check without Studio
1. **Thin rotated frames render.** A rotated Frame with a full `UICorner` at 1.0-2.3 GUI px wide: whether Roblox
   draws it as a visible, steady line (anti-aliasing, a pinch shimmer) is what the user will judge. The "px" are GUI
   px (the check's screens); on a phone a GUI px is 2-3 device pixels. (`MapLayers.lua` line 69.)
2. **px per stud = `kz * S.scale`** (`WorldMap.lua` line 197): assumes the panel's `UIScale` (`s.scale`) is the only
   scaling between the canvas and the screen (the panel ScreenGui uses `CoreUISafeInsets`, which offsets but does not
   scale). If another scale applies, the least widths are off by that factor.
3. **The cost of one step's writes on a low-end phone** (a burst of `Size` writes in one frame at the whole-world
   zoom) is unmeasured; the check only counts them (`MapLayers.lua` line 391).
4. **The check's frame keys** (`94_map_check.lua` `at()`, line ~334): a frame's centre as `%.9g` of its 32-bit
   `UDim2` Scale; a key made from a fresh `UDim2.fromScale` of the same numbers must give the same text. If it does
   not, the ring road / CSt0_0 columns read "none" (the narrowest-fill columns do not depend on it).
5. **The check still starts from `C.world()`** (`W.OldBounds`, `W.CityC`, `W.Island`, `W.Bridges`, `W.sdf`), as it
   did. Another session is turning `layout.lua` into a region loader; if those fields move, the check's first lines
   fail before reaching the new section. I did not touch that.
6. **The relay** serves `stage_maps/src/Client/UI/MapLayers.lua` / `WorldMap.lua` at
   `http://127.0.0.1:58761/%5Bupdate%202%20tree/map-expansion/stage_maps/...` (the builders' own base); mode "stage"
   fails at its first fetch if not.
7. **Never compiled.** Both staged scripts and the check were read line by line but no Luau parser ran on them.

## How to run the check (the planning session, main window, edit mode, no play test)
```lua
_G.MX_MAIN = true
local C = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/%5Bupdate%202%20tree/map-expansion/common.lua", true))()
return C.run("94_map_check.lua", "stage")   -- before (Studio's) -> after (staged); or no second argument for Studio's alone
```
Expect at the phone's whole-world zoom on this MapData: highway ~1.1 -> 2.0-2.3 px, CSt0_0 ~0.6 -> 1.0-1.15 px; on
the pretend world highway ~0.5 -> 2.0-2.3, CSt0_0 ~0.3 -> 1.0-1.15; on the PC 1080 at this MapData's whole world
(~0.07 px a stud) highways already over 2 px: no change, only narrow streets floored.

## Asked for and not done
- Nothing measured: every number above is the check's to print (no Studio for me).
- The minimap comparison runs on this MapData only, not on the pretend world (the minimap's scale is fixed by its
  range, so the pretend bounds change only its canvas size).
- No change to `Minimap.lua`: it needed none.
