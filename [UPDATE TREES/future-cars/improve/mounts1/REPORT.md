# Wing and licence-plate mounts: Devlo X, Lambro Solo, Lambro Cyclone (mounts1, 2026-11-24)

(Written by the Opus subagent; saved by the coordinator from its final message: its own Write of this file was refused.)

I worked only in `instance:val-qt4` (cars2.rbxl, PlaceId 0), in edit mode, with the place assert at the top of every run. I checked first that no play test was running. Nothing was saved, played, published, uploaded or taken from the Toolbox, and no window was minimized or restored. The only changed script is `Shared.BodyKits`. The user's word was "Yes, add mounts" for the Devlo X and Lambro Solo; the Cyclone is the coordinator's addition and has its own lines.

## 1. How each spot was found
**Method.** Everything was measured on the templates' real meshes, read back by asset id (`mounts1\tools\mounts_lib.lua`; rays hit both faces).
- **`mounts_search.lua` (plate):** for each height on a column, the tail point seen from straight behind, with the surface's plane taken from four rays around it. The whole plate (1.5 × 0.44) is then sampled at 9 × 5 points along that normal. The rules:
  - every point within ±0.03 of the surface;
  - every point on body (Paint, Trim, Interior or CabinTrim), never a lamp, the Accent light strips or glass;
  - nothing in front of the plate from straight behind;
  - the face turned at most about 45° from straight back.
- **`mounts_search.lua` (wing):** a height field of the deck (x step 0.1, z step 0.05). For each blade centre and width, `at.y` is the highest surface under the stowed blade. The game's wing posts sit at ±1.65 × width / 6.9, and their raised feet reach `at.y - 0.142`, so the deck under each post must be within about 0.14 of `at.y`. The raised endplates' bottoms sit at `at.y + 0.13` and must clear the body, and they must lie inside the body's outline.
- **`mounts_try.lua`:** builds each candidate the game's way, from a fresh clone of `Shared`. For every wing item stowed and raised, it measures how deep any car surface reaches into each shown wing part (WedgeParts tested as wedges). It also measures where each post's foot sits against the deck under it, and checks the plate part's box, its flatness against the panel and whether it is seen from behind.

**Devlo X**
- **Car's own wing:** a Trim blade at y 3.33 to 3.70 over z 6.05 to 7.25, carried on a centre fin at x 0 that runs from z 5.0 up to it.
- **Room under it:** 0.65 to 0.90 above the deck (deck 2.4 to 2.7, wing underside 3.33 to 3.36).
- **Best try ahead of it:** z 4.5, 3.4 wide, `at.y` 2.63.
  - Clears the body for every item and pose (0.000).
  - Posts 0.10 to 0.11 into Paint; the Admin wing's supports 0.04 into Paint.
  - **Rejected for doubling:** raised, its blade box is y 3.309 to 3.499 at z 4.04 to 4.95, against the car's own wing (top 3.37 to 3.42 inboard) whose leading edge is at z 6.06 to 6.28.
- **Plate on the centre line: none valid.** The flat band at z 6.45 spans only y 1.20 to 1.42; the exhaust housings stand up to 0.36 proud above it and a lip 0.66 proud sits below.
- **Plate off the centre line:** x ±2.3 is valid for y 1.50 to 1.80 (right side) or 1.55 to 1.75 (left side). Chosen: (2.3, 1.65) on the right-hand panel. Built: its back sits -0.002 to +0.013 against the panel, a body surface reaches 0.010 into its box, and 0 of 45 points are hidden.

**Lambro Solo**
- **Wing:** valid only at widths 2.6 to 2.7, at z 6.7 to 6.9.
  - The cover has a raised spine (3.2 to 3.5), louvre channels (3.03 to 3.17) and side panels (3.1 to 3.4).
  - Chosen: z 6.75, 2.6 wide, `at.y` 3.335 (highest point under the blade 3.332). Posts 0.040 into Paint; Admin supports 0.038 / 0.089 into Paint.
  - Wider tries leave the posts off the deck: 2.7 at z 6.80 → 0.026 in; 2.8 → 0.007 above; 3.0 → 0.05 above; 3.3 → 0.04 above.
  - Under the stowed blade the louvre channels leave a gap of up to 0.39 to 0.60.
- **Plate: no valid spot anywhere** (columns x −1.2 to 1.2 searched).
  - Least bad: the recessed face at z 5.44, y 1.08 to 1.47 (0.38 tall).
  - At y 1.265: back −0.002 to +0.034 against the face, 2 of 45 points hidden behind the light strip from straight behind.
  - At y 1.275: back up to 0.029, but 4 points hidden.

**Lambro Cyclone**
- **Wing:** the solid Paint deck lies at z 6.35 to 6.9 behind the Trim louvres, with raised outer ridges at |x| 1.6 to 2.2 and a ducktail rising at z 6.8 to 7.1.
  - Chosen: z 6.45, 3.0 wide, `at.y` 2.96 (highest point under the blade 2.957). Posts 0.024 / 0.025 into Paint.
  - Wider: 3.1 → 0.013 in; 3.2 → 0.002 above; 3.6 → 0.054 above; 4.0 → 0.13 above.
  - The Admin wing's supports land at z 5.46 on the Trim louvres, 0.19 / 0.195 in. They always sit about 1.0 ahead of the blade, so they can't reach the solid deck on this car.
- **Plate:** valid for y 1.90 to 2.02 on the Paint panel. Chosen: y 1.96. Built: flat to 0.002, 0 hidden.

## 2. Row diff
Staged as `mounts1\stage\src\Shared\BodyKits.lua`, made by `tools\make_bodykits.py` from `mounts1\pre_cars2\` (= `cabins2\pushed2\`). Every changed line is marked `MOUNTS 2026-11-24`, each with a comment giving the reasons and numbers.
- **Devlo:**
  - `plate = { at = Vector3.new(2.3, 1.65, 6.5765), normal = Vector3.new(-0.1645, 0.0013, 0.9864) }`
  - a comment saying why there is no `wing`
- **Solo:**
  - `wing = { at = Vector3.new(0, 3.335, 6.75), normal = Vector3.new(0, 1, 0), width = 2.6 }`
  - `plate = { at = Vector3.new(0, 1.265, 5.4389), normal = Vector3.new(0, 0, 1) }`
  - the plate's comment says plainly that it is not fully within the rule
- **Cyclone** (its own block; `make_bodykits.py --no-cyclone` builds the file without it):
  - `wing = { at = Vector3.new(0, 2.96, 6.45), normal = Vector3.new(0, 1, 0), width = 3.0 }`
  - `plate = { at = Vector3.new(0, 1.96, 6.8978), normal = Vector3.new(0, -0.3891, 0.9212) }`

## 3. Push
- **Tool:** `tools\push_mounts1.lua`, using `build\tools\push_files.lua`, with `pre` = `pre_cars2`.
- **Dry run:** BodyKits "would change"; Config, KitCar and Visuals were already equal to the disk.
- **Pushed:** `ok ReplicatedStorage.Shared.BodyKits: changed, 47289 bytes, sum 12811`, read back equal.
- **Undo dry run:** would restore 43,854 bytes, sum 65249.

## 4. Checks
- **`tools\seats_check.lua` (made by `make_checks.py`): 379 passed, 0 failed.**
  - Section I now reads mounts1's file, which equals the place's.
  - The Devlo's, Solo's and Cyclone's `wing` / `plate` are let through, and three new lines prove they are the staged numbers and that the Devlo has no wing.
  - Every other row's wing / plate is unchanged, compared by value.
- **`tools\kit_systems_check.lua`: 322 passed, 4 failed.**
  - **Changes to the check:**
    - NEW BodyKits = mounts1's file.
    - Section 9 lets the Cyclone's wing / plate through.
    - Section 11's cabin compares are made without the mounts.
    - The `__Plain` test row is stripped of the mounts.
  - **New section 12 (`section12_mounts.lua`):**
    - every template mesh read back;
    - every shop wing item and the Admin wing, stowed and raised: the deepest any body surface reaches into a shown wing part is **0.000** on the Solo and the Cyclone;
    - every post foot is into or on body;
    - the Devlo shows no Wing part for any item;
    - one LicensePlate at `plateFrame`;
    - "PLAYER" and a long name are written exactly as on the Roadster's own plate (the game shortens long names to "AVERYLONGO");
    - the VIP plate was tried on a detached test build only;
    - the rest of each car equals cabins2's row, with the rows sorted.
  - **The 4 failures:** the 3 known screen ones (Devlo rim 1 point, Solo width 0.8, Solo rim 7 points), plus **Solo plate: back +0.034, 2 of 45 hidden**.
- **`round6\tools\shop_path_check.lua`: 49 passed, 0 failed.** With Wing=Track the shop car shows Wing "Track" on the Solo and the Cyclone, and "None" on the Devlo.

## 5. Stills
All are JPEG, in `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[UPDATE TREES\future-cars\improve\mounts1\stills\`.

| Still | What it shows |
|---|---|
| `Devlo_rear.jpg` | The plate on the right tail panel beside the right exhaust: flush and readable; the car's own wing above. |
| `Devlo_side.jpg` | Left side, its own wing only (the plate is on the other side). |
| `Devlo_rejected_rear.jpg` | **The rejected try:** the shop blade raised just ahead of the car's own wing and level with it: a second wing. |
| `Devlo_rejected_side.jpg` | The same from the side: the shop wing's supports and endplate stand in tandem ahead of the car's own endplate. |
| `Devlo_rejected_rear_stowed.jpg` | The rejected blade stowed: a thin black bar on the deck ahead of the fin (acceptable stowed, but the game raises it at speed). |
| `Solo_rear.jpg` | The 2.6 wing raised, small but clean. The plate is half hidden behind the exhaust boxes' lower edge even from this low (camera about the car's own height). |
| `Solo_rear_high.jpg` | From higher up: the plate is fully hidden. |
| `Solo_plate_straight_behind.jpg` | Straight behind at plate height: "PLAYER" reads clearly under the exhaust boxes. |
| `Solo_rear_stowed.jpg` | The blade stowed on the cover; the plate half hidden as above. |
| `Solo_side.jpg` | The wing on the tail top, posts showing; small for the body. |
| `Cyclone_rear.jpg` | The 3.0 wing raised over the deck; centred plate under the lip, reads well. The wing is narrow for a 7.7-wide car. |
| `Cyclone_rear_stowed.jpg` | The stowed blade cannot be seen from this height (behind the ducktail lip); the plate is fine. |
| `Cyclone_side.jpg` | The wing ahead of the ducktail, posts on the deck. |

## 6. Standing in cars2
- `Workspace.CarPreview.Mounts` (new folder) holds:
  - `Devlo_Mounts` (-5600, -0.22, -2692);
  - `Solo_Mounts` (-5580);
  - `Cyclone_Mounts` (-5560).
- All three: default look (Paint b9bfca), Sport wing raised, plate "PLAYER", anchored, 0 scripts.
- Tool: `tools\stand_mounts1.lua`, with modes pose / rejected / unrejected / remove / clean.
- Save-safe: CarPreview 1,228 MeshParts, RoadsterAssets 331, CarTemplateBackups 82, all with an asset id; 0 scripts under CarPreview; only `ServerStorage._OldGame` remains as an underscore folder. The camera is restored exactly.

## 7. Undo in cars2
1. **Rows:** set `_G.MNT1_PUSH_UNDO = true`, then run `tools\push_mounts1.lua`. It pushes `pre_cars2`'s 43,854-byte BodyKits back (dry run confirmed).
2. **Stood cars:** set `_G.MNT1_STAND_ARGS = { mode = "remove" }`, then run `tools\stand_mounts1.lua`.

## 8. What a play test must still show
- The wing rising with speed and stowing on all three, and whether the Solo's 2.6 and the Cyclone's 3.0 blades read right in motion.
- The plate's owner name on other clients.
- The VIP shine on a real car.
- Whether the chase camera ever shows the Solo plate (by the stills: almost never).
- The Admin wing on the Cyclone with its supports in the louvres.

## 9. Port note for the main place (only on the user's word)
- **Template changes:** none; this is the one file, `Shared/BodyKits`.
- **Order:** mounts1's file contains cabins2's rows, which need seats2's code (`passenger = false`). It can only go in together with cabins2's port (the seats2 five files plus the Devlo / Solo templates).
- **Separable parts:** the Cyclone lines can be dropped (`--no-cyclone`); the Solo plate lines can also be dropped on their own.

## 10. Not verified
- Nothing was played.
- The Admin wing was only measured, not looked at.
- The stills are from the edit viewport with the static plate.

**Files** (all under `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[UPDATE TREES\future-cars\improve\mounts1\`):
- `stage\src\Shared\BodyKits.lua`, `pre_cars2\src\Shared\BodyKits.lua`
- `tools\`:
  - `mounts_lib.lua`, `mounts_search.lua`, `mounts_try.lua`, `make_bodykits.py`, `push_mounts1.lua`
  - `make_checks.py`, `section12_mounts.lua`, `seats_check.lua`, `kit_systems_check.lua`
  - `stand_mounts1.lua`, `stills_mounts1.lua`
- `stills\`
