# Contract F: the maps draw a far road at a least width (so highways stay visible when the whole world is on screen)

You change one or two client scripts of the game "Tesla Roadster Chase" and extend one check tool. Files only: no
Roblox Studio or MCP call, no git, no agents of your own. The planning session reads every line, pushes and checks.

Project root: `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape`. Work folder:
`[update 2 tree\map-expansion\`. **Read first:** `HANDOVER.md` (the job and its rules); in `NOTES.md` the section
"THE MAPS REACH THE SOUTH" (the numbers the maps gave at the last check); `94_map_check.lua` and `75_map.lua` here;
then all of `src\Client\UI\MapLayers.lua`, `MapData.lua` (its head and `bounds`), `Minimap.lua`, and in
`src\Client\UI\WorldMap.lua` everything that builds, scales, pans or zooms the map canvas. `CLAUDE.md` in the root is
1.7 MB: never read it whole; grep it.

## Why
The world is growing from 17,700 x 12,300 studs (today's map bounds) to 60,000 x 24,000. Measured today with
`94_map_check.lua`: the whole world fits the world map at zoom 0.0468 on a PC and 0.0274 on a phone (852 x 393), where
a highway's fill draws 2.9 px and 1.1 px and a 36-wide street 0.6 px on the phone. At the full world the phone's zoom
falls to about 0.013: a highway about 0.5 px, a street 0.25 px: the road net disappears exactly when the player looks
at the whole map to find a far city.

## What to make
- On the WORLD MAP, at any zoom, a road's drawn width is never under a least width in screen pixels: highways 2.0 px,
  other roads 1.0 px (numbers in one config table at the top of the file that owns them; a highway must always read
  wider than a street). At zooms where the real scaled width is larger, nothing changes: the picture is exactly
  today's. The HUD minimap (fixed scale, about 0.29 px a stud on a PC and 0.15 on a phone) must come out identical to
  today, frame for frame.
- Find how the canvas is scaled (a UIScale on the canvas, or frames rebuilt per zoom, or sizes in scale units): choose
  the cheapest correct way for that structure and say why in the report. It must not rebuild every road frame on every
  zoom step: phones are the limit (the last check: 2,687 frames with every tile shown). If widths have to change
  with the zoom, change only what is on screen and only when the zoom crosses a step, never per frame.
- Road outlines / casings, lane paint, the elevated-road look and the names along roads keep their relation to the
  fill (no outline thinner than its fill; nothing that used to be hidden at far zoom becomes visible).
- Nothing else changes: no new marker, badge or icon (the user's rule: the maps mark only people, the bank, the garage
  and Home; names as text).

## Where to write (other sessions push `src\` files: you never touch `src\` or `build\`)
- Copy each script you change from `src\...` to `[update 2 tree\map-expansion\stage_maps\src\<same path>` and edit the
  copy; put the untouched originals in `stage_maps\pre\src\<same path>`. The planning session diffs, copies and
  pushes under the port lock.
- `[update 2 tree\map-expansion\94_map_check.lua`: add the numbers that prove it (copy the file to
  `pre\before_min_width\` first): at the whole-world zoom and at two zooms between, on the PC and the phone sizes it
  already uses, the drawn width in screen px of a highway and of a street (read from the built frames, not computed
  from the formula), before and after; the minimap's frames unchanged (count and sizes); and the same for a pretend
  world of 60,000 x 24,000 if the check's fakes allow setting the bounds (say so if they do not). The tool loads the
  map modules from Studio's scripts by default: give it an option to load the changed ones from `stage_maps\src\`
  through the relay (`http://127.0.0.1:58761/` serves the project root; see how the builders' `C.fetch` loads files),
  so both can be measured before anything is pushed.
- `[update 2 tree\map-expansion\reports\F.md`: what you changed and why that way; the cost (frames touched per zoom
  step, any new instances); every assumption you could not check without Studio, with its line; how to run the check;
  what you were asked for and did not do.

## Done means
The staged script(s), the check and the report exist and read cleanly. Then stop.
