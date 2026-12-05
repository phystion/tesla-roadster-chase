# hidebars1: the Lambro Solo's canopy frame as its own part, hidden in first person (cars2 only)

(Written by the Opus subagent; saved by the coordinator from its final message: its own Write of this file was refused.)

The user's go was "Yes, hide bars". All work was in Studio `instance:val-qt4` (cars2.rbxl, PlaceId 0). Every changed line is marked `HIDEBARS 2026-11-24`. There was no play test, no save, no publish and no upload.

## 1. Result first

- **The mechanism works:** in first person the Solo hides its Glass and its CanopyFrame, and out of first person both get their own transparency back (checks 11 and 13b).
- **The goal is not met: the bars the user sees are still there.** They are in `Solo3/Interior`, not in `Solo3/Frame`. Measured by `tools\which_bars.lua` (read-only, on the stood car, meshes read back by asset id):

| What | Number |
|---|---|
| Upper half of the first-person picture, Interior met first (glass left out, as the game draws it) | 0.493 |
| Upper half, CanopyFrame met first | 0.086 |
| Interior triangles met first there | 30, box x -1.60..1.54, y 2.98..4.23, z -5.04..0.06 |
| CanopyFrame triangles | 92, box x -1.69..1.63, y 2.93..4.24, z -5.24..0.08 |
| CanopyFrame triangles with an Interior surface within 0.1 along their normal | 81 |
| Interior triangles wholly above y 3.3 (the eye is at 3.759) | 95 of 697 |

- **Most likely cause:** the bars were modelled with two layers. The split moved one layer, probably the outer faces, into Frame and left the faces that look into the cabin in Interior. This is a reading of the numbers, not checked in Blender.
- **Fix:** split again, so that every bar triangle above the dash goes into Frame, including the 30 met first from the eye. Then upload, and run `hidebars_template.lua` with the new record ids; it swaps by `CreateMeshPartAsync`. The template part, the attribute and KitCar stay as they are.

## 2. Template (`tools\hidebars_template.lua`, applied)

- **Interior:** now `Solo3/Interior` 130725656595255, MeshSize 3.2761 × 3.1362 × 5.8113 (equal to its header), centre (-0.0297, 2.6576, -2.2955).
- **CanopyFrame (new):** `Solo3/Frame` 112287483740085, MeshSize 3.3246 × 1.3058 × 5.3185 (equal to its header), centre (-0.0289, 3.5829, -2.5772), `HideInside = true`.
  - It has every look property of the old Interior: SmoothPlastic, ffffff, shadow on, CanCollide / CanQuery / CanTouch off, fidelities as before, and no KitRole (the old part had none).
- **The template now:** 9 parts (8 MeshParts), 8 welds holding, 0 without an id, 0 scripts.
- **Backup:** `ServerStorage.CarTemplateBackups.Solo_before_frame_split_2026_11_24`.
- **The outside is unchanged:**
  - Solo3/Interior's 697 triangles plus Solo3/Frame's 92, in the car's frame, equal Solo2/Interior's 789 (tolerant match, largest corner difference 0.000006).
  - Vertex colours are all 1b2935.
  - The combined box equals the old one (check 13c: off 0.0000).
  - The built Solo from the backup equals the built Solo from the new template, every census row except the split parts (13c: 176 rows).

## 3. KitCar (the one script)

- **Staged:** `hidebars1\stage\src\Shared\KitCar.lua`, 18,853 bytes, made by `tools\make_kitcar.py` from systems3's 18,205.
  - Build loop: `if d.Material == Enum.Material.Glass or d:GetAttribute("HideInside") == true then st.glass[d] = d.Transparency end`
  - Plus comment lines in the header and before `setInteriorView`.
- **Push:** `tools\push_hidebars1.lua`, dry run first, `pre` = `hidebars1\pre_cars2\` (systems3's KitCar).
  - Result: `ok ReplicatedStorage.Shared.KitCar: changed, 18853 bytes, sum 27593`.
  - BodyKits (mounts1), Config (round18) and Visuals (systems3) were already equal to the disk.
- **Other readers: none needed a change.**
  - Visuals / VisualsV2 `setInteriorView` hand kit cars to KitCar.
  - These callers now also hide the frame: CarVisualController (638, 713), TalkController (1123, 1588), Showroom (423, 510), ItemVisual (201), CineDirector (1345), DropFilmProps (1730).
  - CarVisualController's Detail and ghost rules use LocalTransparencyModifier, which is separate from Transparency.
  - TalkController's `seeThrough` treats transparency over 0.1 as see-through, which is consistent.
  - ItemVisual:984's shop cabin view thins only Glass or "Glass"-named parts, so the frame stays shown there.
  - LocalHide, Cinematic, PoliceCar, DriverPoseController, OnFootController, ArrestPoseController, PedController and SoccerController all use LocalTransparencyModifier on other objects.

## 4. Measurements from the eye (`tools\measure_eye.lua`, the built Solo, 96 × 54 rays, 100° × 67.7°)

| Pitch | Frame | Upper half covered | Road share | Nearest surface |
|---|---|---|---|---|
| -5 | hidden (first person) | Interior 0.499 | 0.128 | 0.525 (Interior) |
| -8 | hidden (first person) | Interior 0.483 | 0.129 | 0.525 (Interior) |
| -5 | shown | Glass 0.461, Interior 0.456, CanopyFrame 0.083 | 0.000 (the glass counts as opaque in this measure) | 0.442 (Glass) |
| -8 | shown | Glass 0.485, Interior 0.441, CanopyFrame 0.074 | 0.000 | 0.442 (Glass) |

The modeller's road share was 0.182 / 0.132, against 0.128 / 0.129 here.

## 5. Checks (in cars2, after the push)

- **`tools\kit_systems_check.lua`: 334 passed, 4 failed.** These are the 4 known failures, nothing new:
  - 8: Devlo seated
  - 8: Solo display 0.800 wide
  - 8: Solo seated
  - 12: Solo plate +0.034
- **How the copy differs from mounts1's (made by `tools\make_checks.py`):**
  - NEW KitCar = the hidebars1 stage.
  - Section 11's Solo template row is Solo3, with CanopyFrame checked against the record `Solo3/Frame`.
  - Section 11's first person now expects [CanopyFrame, Glass] on the Solo; it passes.
  - New section 13 (`tools\section13_hidebars.lua`), all passing:
    - 13a: `HideInside` is only on `Bodies.Solo.CanopyFrame`, and both ids match their records.
    - 13b: on every kit row (NeonRider, Solara, Devlo, Orbit, Nightfall, Solo, Cyclone), first person hides exactly the template's Glass / HideInside parts and nothing else, and everything comes back. Only the Solo has a HideInside part. KitCar's own centre screen has a Glass face and stays shown, as before.
    - 13c: the backup comparison in section 2 above. The temporary `RoadsterAssets._HB1Backup` was removed.
- **`tools\seats_check.lua`: 379 passed, 0 failed.** It is a copy of mounts1's; it never reads KitCar or templates.
- **`round6\tools\shop_path_check.lua`** for Devlo, Solo, Cyclone, Orbit, Nightfall and Solara: **49 passed, 0 failed.** The Solo dress-up car is 59 parts.

## 6. Re-stood cars (`tools\restand_solo.lua`)

Each car was rebuilt the game's way at its old pivot. Each has CanopyFrame with `HideInside` true and 0 MeshParts without an id.

- `CarPreview.Screens.Solo_Cabin2`: 59 parts.
- `Screens.Solo_Cabin2_Dummy`: 75 parts, with the tinted SeatedDummy moved over.
- `Mounts.Solo_Mounts`: 59 parts, Wing Track.

## 7. Stills (`...\improve\hidebars1\stills\`)

- `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[UPDATE TREES\future-cars\improve\hidebars1\stills\Solo_fp.jpg`: first person (row eye, 100° across, pitch -5, cropped to the 16:9 band, frame hidden). **The full dark cage is still overhead and down the A-pillars**; the road shows only through the openings.
- `...\stills\Solo_fp_right.jpg`: the same view turned 20° right. The same bars.
- `...\stills\Solo_out.jpg`: front three-quarter, frame shown. Looks as before.
- `...\stills\Solo_cabin.jpg`: from above, glass hidden, frame shown, tinted dummy inside.
- Extra diagnostics:
  - `...\stills\Solo_cabin_frame_hidden_diag.jpg`: the same cabin view with the frame hidden too. It looks almost the same.
  - `...\stills\Solo_cabin_frame_marked_diag.jpg`: red marks where the two cabin views differ (9,914 of 828,729 pixels, only along the edges of the bars). This shows the frame is a thin skin.
  - Made by `tools\diff_cabin.py`.

## 8. Clean-up

- `_HideBars1Stand`, `_HideBars1Eye`, `_KitSys` and `_HB1Backup` are gone. ServerStorage has no sandbox folder, and Workspace has no `_` folders.
- MeshParts without an asset id: 0 in CarPreview (1,231 MeshParts), 0 in RoadsterAssets (332) and 0 in CarTemplateBackups (89).
- Scripts under CarPreview: 0.
- The user's camera is back at (12387.97, 337.28, -4910.28), FOV 70, Fixed.
- `_G.R6_MESHES` (the cached EditableMeshes) is left in the session, as in earlier rounds.

## 9. Undo

1. `_G.HB1_TPL = { mode = "undo" }` and run `tools\hidebars_template.lua`. This puts back a clone of the backup as `Bodies.Solo`.
2. `_G.HB1_PUSH_UNDO = true` and run `tools\push_hidebars1.lua` (dry run first with `_G.HB1_PUSH_DRY = true`). The dry run was checked: it would go back to 18,205 bytes, sum 39234.
3. Re-stand the cars with `tools\restand_solo.lua`, then `_G.HB1_RESTAND = { mode = "clean" }` and run it again.

## 10. Port note (do not port before the re-split)

The port would carry the template's Solo parts (Interior + CanopyFrame with `HideInside`) and `Shared/KitCar`. It depends on the cabins2 / seats2 / mounts1 port order, because KitCar is systems3's plus one line, and the Solo template carries cabins2's Interior lineage.

## 11. Not verified

- No play test: the live CarVisualController camera switching first person on and off, a passenger's view, the shop and showroom views of the frame, and low graphics are unseen.
- The first-person stills come from the edit camera at the row's eye with the game's FOV, not from the game's camera.
- The readers in section 3 were read, not run (except `setInteriorView` itself, in checks 11 and 13b).
- The two-layer cause is inferred from the mesh numbers.
- Which triangles the re-split should move is a lead (the 30 first-met triangles and the boxes in section 1), not a proven list.

## 12. Files (`C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[UPDATE TREES\future-cars\improve\hidebars1\`)

- `stage\src\Shared\KitCar.lua`
- `pre_cars2\src\Shared\KitCar.lua`
- `tools\make_kitcar.py`
- `tools\hidebars_template.lua`
- `tools\push_hidebars1.lua`
- `tools\measure_eye.lua`
- `tools\which_bars.lua`
- `tools\restand_solo.lua`
- `tools\stills_hidebars1.lua`
- `tools\diff_cabin.py`
- `tools\make_checks.py`
- `tools\section13_hidebars.lua`
- `tools\kit_systems_check.lua`
- `tools\seats_check.lua`
- `stills\` (6 images)
