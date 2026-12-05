## Rows (`improve\systems3\stage\src\Shared\BodyKits.lua`)

(Written by the Fable subagent; saved by the coordinator from its final message: its own Write of this file was refused.)

Entry: `screen = { at, yaw?, tilt?, width?, stalk? }`.
- `at` is the display's centre in the car frame.
- `yaw` is degrees toward the driver (nil = the Roadster's 22); `tilt` is degrees leaned back (nil = 12).
- `width` is held to 0.6–1.5 (nil = 1.3); height = width × 387 / 800.
- `stalk` is the stalk's far end; nil = no stalk.
- `BodyKits.screenFrame(row)` returns `{ cf, size, stalk }`.

| Car | Entry |
|---|---|
| Devlo | `at (0.4, 2.465, -3.553), yaw 0, tilt 21.8, width 1.2, stalk (0.4, 2.22, -3.86)` |
| Orbit | `at (0.3, 2.58, -0.76), yaw 18, tilt 12, width 1.25, stalk (0.15, 2.33, -1.16)` |
| Nightfall | `at (0.21, 2.68, -0.527), yaw 12, tilt 12, width 1.15, stalk (0.05, 2.3, -0.8)` |
| Solara | `at (0.15, 2.62, -0.73), yaw 16, tilt 12, width 1.25, stalk (0, 2.25, -1.03)` |

Devlo's screen lies on the dash's upper slope, which leans 21.8° back; its lower third hangs over the dash's knee, hence the stalk into the lower dash.

## Measured proof (section 8 of the check, rays on the built car's real meshes)

The Roadster's own screen by the same measures is the yardstick and the limit.

| Measure | Roadster | Devlo | Orbit | Nightfall | Solara |
|---|---|---|---|---|---|
| Display points hidden from the eye (of 50) | 0 | 0 | 0 | 0 | 0 |
| Distance from the eye (studs) | 2.57 | 2.35 | 2.60 | 2.30 | 2.42 |
| Degrees off the display's normal (limit 45) | 19.3 | 10.8 | 23.6 | 31.7 | 23.8 |
| Corners' reach in the rest picture, 16:9 / 19.5:9 (1 = edge) | 1.20 / 1.20 | 0.76 / 0.93 | 1.07 / 1.14 | 1.17 / 1.17 | 1.04 / 1.09 |
| Bezel rim into the road view (degrees, negative = under the car's own line) | -4.2 | -4.6 | -4.7 | -6.5 | -5.3 |
| Bezel points with the car in front of them (of 45) | – | 0 | 0 | 0 | 0 |
| Nearest gap behind the bezel | – | 0.019 | 0.012 | 0.049 | 0.021 |
| Clear of the yoke's swept solid (full turn) | – | no yoke on this row | 0.663 | 0.410 | 0.518 |
| Clear of the stand-in driver / passenger capsules | – | 1.736 | 0.195 | 0.095 | 0.201 |
| Clear of the real seated R15 dummy (stood `_New` car) | – | – | 0.395 | 0.166 | 0.235 |

- The rest camera is the game's: pitch -5°, 100° across.
- The road-view measure: the sight line through each rim point, carried on, must end on the car (dash, cowl or bonnet).
- Also proved per car:
  - the frame equals `screenFrame`;
  - the static picture matches the Roadster's piece for piece (34 pieces, canvas 800 × 387, Back face);
  - all three parts carry `Detail`;
  - the car with its screen parts removed equals the row built without `screen`.

## Cars without a screen

- **Cyclone:** eye (0, 3.02, -5.47) sees only bonnet; no Interior mesh; glass Transparency 0.
- **Solo:** `search_spot.lua` tried 26,928 places and poses for a 1.1-wide display. Only 4 pass every test, all on the wheel hub about 1.2 from the eye. The binnacle face is about 0.3 tall, room for a display about 0.6 wide.
- **NeonRider:** open bike.

## Changed lines

- **`Visuals.lua`** (pre `systems\`, 174,631 → 175,407 bytes):
  - line 2009–2013: `buildCenterScreen` builds the stalk only when `stalkTo` is given; the Roadster always passes one.
  - line 3714–3718: `Visuals.Kit.buildCenterScreen` exported.
- **`KitCar.lua`** (pre `systems2\`, 17,241 → 18,205):
  - header comment, lines 11–15.
  - lines 235–241: `BodyKits.screenFrame(row)`, then `K.buildCenterScreen` with `detail = true`, kept in `st.screen`.
- **`BodyKits.lua`** (pre `round15\`, 24,272 → 30,594), 62 lines added, none removed:
  - doc, lines 48–59.
  - the four entries with their measured comments.
  - "NO screen" notes on Cyclone, Solo and NeonRider.
  - `BodyKits.Screen` and `screenFrame`, lines 341–360.
- `Config` is unchanged. No client script was changed.

## Push (`tools\push_systems3.lua`, dry run first)

- First push:
  - BodyKits changed (27,345 bytes).
  - KitCar changed (18,205, sum 39234).
  - Visuals changed (175,407, sum 9386).
  - Config was already equal to disk (52,352).
- Second push (final numbers and comments; pre = `systems3\pushed\`): BodyKits 30,594 bytes, sum 32575; the others already equal.
- Read back afterwards: all three equal the staged files byte for byte.

## Checks (final run, after the sandbox was removed)

- `systems3\tools\kit_systems_check.lua`: **174 passed, 0 failed** (the old 111 plus 63 screen cases).
- `round2\tools\preview_check.lua` (Orbit, Nightfall, Solara): **60 / 0**.
- `round6\tools\shop_path_check.lua`: **25 / 0**.
- `systems3\tools\stood_check.lua`: **21 / 0**:
  - 1,309 MeshParts, 0 without an asset id.
  - 0 scripts under CarPreview.
  - No sandbox folder left in ServerStorage.
- The few lines of the old check that had to change are listed in `tools\build_check.py`: in section 2 a row whose only new field is `screen` is compared with that field taken off, and the test rows are built without it.

## In the place now

- The three rows' 12 kit cars were rebuilt in place (`tools\restand_rows.lua`), keeping names, wings, paint and dummies; the Roadsters and V2s were untouched.
- New folder `Workspace.CarPreview.Screens`: `Devlo_Screens`, `Cyclone_Screens`, `Solo_Screens`, anchored and kept, registered in `_G.S3_STAND` (not `_G.R2_STAND`).
- Camera restored to where it was. Nothing saved, played, uploaded or inserted.
- `_G.KIT_SYS_NEW_BODYKITS` was found set to round 12's folder and makes every kit build fail against the new KitCar. The systems3 check reads `_G.KIT_SYS3_NEW_BODYKITS` instead; I put the old value back as found.

## How the live display mounts (the place's copies)

- `CockpitScreenController:1526–1543`: takes `DriveController.getCar()`, then `CarVisualController.visualOf(car)`; mounts when the visual changes; live only when driving and `state.camera == "First"`.
- `:1207–1218`: `visual:FindFirstChild("CenterScreen", true)`, then `buildScreen`.
- `:261–267`: SurfaceGui in PlayerGui, Adornee = the part, Face Back, canvas 800 × 387 (`:61`).
- `:1179–1189`: sets `LiveScreen` and turns the part's own static gui off while live.
- `CarVisualController:138, 146, 579`: the three part names are in `DETAIL` and also carry `Detail`.
- `:202–214`: beyond `LOD_DISTANCE` 150 (`:123`) the parts and static picture hide; near, the static picture shows unless `LiveScreen` is set. So other players and far cars get the static picture, as for the Roadster.
- `DropFilmProps:1485` also finds the part on a kit car now; it reads the canvas from `Display`. Not run.

## Stills (`C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[UPDATE TREES\future-cars\improve\systems3\stills\`)

- `Devlo_fp_screen.jpg`, `Devlo_cabin_screen.jpg`
- `Orbit_fp_screen.jpg`, `Orbit_cabin_screen.jpg`
- `Nightfall_fp_screen.jpg`, `Nightfall_cabin_screen.jpg`
- `Solara_fp_screen.jpg`, `Solara_cabin_screen.jpg`
- `Solo_fp_no_screen.jpg`, `Cyclone_fp_no_screen.jpg`

First-person stills use the row's eye at pitch -5° and 100° across, glass hidden. Studio's viewport is 1089 × 761, so they show more above and below than a 16:9 screen. They show the static picture.

## Weak points and not verified

- The live display on a kit car has never run.
- On Orbit, Nightfall and Solara the right part of the screen lies past the 16:9 rest picture's edge, as the Roadster's own does (and further). It shows whole when the player looks right.
- Nightfall is the tightest: its dash face is only 0.36 ahead of the yoke hub, so the display is the narrowest (1.15), turned least and read at 31.7°.
- Occlusion was tested against the unturned yoke only. The clearances are geometric; whether the first-person arms pass in front of the screen at steering lock is not tested.
- The dashes' own recesses still show beside or below the floating screen (Solara below, Orbit left).
- The live screen's own-car picture is the controller's generic proxy car, not the kit body.
- From outside, the static picture sits behind dark glass on Nightfall and Solara and may barely show.
- From the passenger's eye the display's centre is seen but about 46–48° off its normal.
- Each screen adds 3 parts, one 34-piece SurfaceGui and one faint SurfaceLight per car, the same as a Roadster's.
- The check's BASE side is still `src\Shared\` as in systems2; it passes, but `src` has moved on.
- `require(ReplicatedStorage.Shared.BodyKits)` in this Studio session returns a stale cached table (Solara eye (-0.98, 2.623, 1.656)); the place's source is right and my tools use fresh clones.

## Files (all under `...\improve\systems3\`)

- `stage\src\Shared\` — `Visuals.lua`, `KitCar.lua`, `BodyKits.lua`
- `pushed\src\Shared\` — the text of the last push
- `tools\push_systems3.lua`
- `tools\kit_systems_check.lua`, built by `tools\build_check.py` from `tools\section8_screen.lua`
- `tools\measure_lib.lua`, `tools\search_spot.lua`
- `tools\restand_rows.lua`, `tools\stood_check.lua`, `tools\stills.lua`
- `stills\`
