# Contract: the Lambro Solo's canopy frame as its own part, hidden in first person (cars2 only)

Same builder, same place, same rules as `BRIEF_Cabins2.md` / `BRIEF_Mounts.md` (cars2 only, the assert in every run, no play test /
save / publish / upload / Toolbox, no writes while a test runs, waypoints, fresh module clones, save-safe, do not minimize or restore
windows: the cars2 window is restored, captures work). New folder: `improve\hidebars1\` (`stage\src\Shared\KitCar.lua`, `pre_cars2\`,
`tools\`, `stills\`). Mark every changed line `HIDEBARS 2026-11-24`.

## The user's words
- Shown the Solo's first person (`cabins2\stills\Solo_fp.jpg`: four canopy frame bars across the road view) and told: "They are in the
  same mesh as the cockpit, so the game can't hide them on their own. Splitting them into their own part would let first person hide
  them the way it hides glass, with the outside look unchanged." Asked "Hide the Lambro Solo's canopy bars in first person?":
  **"Yes, hide bars"**.

## What exists (the coordinator, a moment ago)
- The uploaded one-seat Interior (`Solo2/Interior`, 789 triangles) was split by `improve\Solo\tools\split_frame.py` into two files that
  together are that mesh triangle for triangle (proved: 0 unmatched, 0 left over, the largest corner difference 0.000005); the frame
  shares no corner with the rest. Both uploaded to the group and read back "ok":
  - `Solo3/Frame` = **112287483740085** (92 triangles, 1 colour; `..\upload\Solo3\Frame.obj`, `# center -0.028920 3.582907 -2.577155`,
    `# size 3.324620 1.305840 5.318510`): the canopy frame alone.
  - `Solo3/Interior` = **130725656595255** (697 triangles, 1 colour; `..\upload\Solo3\Interior.obj`, `# center -0.029650 2.657587
    -2.295485`, `# size 3.276140 3.136160 5.811350`): the cockpit without the frame.
- cars2: `Shared.BodyKits` 47,289 bytes = `mounts1\stage\`; `Shared.KitCar` 18,205 = `systems3\stage\src\Shared\KitCar.lua`; the Solo
  template's Interior is 130738486882991 (Solo2). `KitCar` hides in first person every part whose Material is Glass
  (`st.glass[d] = d.Transparency` in the build loop; `KitCar.setInteriorView`).

## What to build
1. **Template `RoadsterAssets.Bodies.Solo`** (backup first: `CarTemplateBackups.Solo_before_frame_split_2026_11_24`): the `Interior`
   part's mesh becomes 130725656595255 at its header's centre; a NEW part `CanopyFrame` = 112287483740085 at its header's centre, every
   look property the Interior's (SmoothPlastic, white, the mesh's own vertex colour, shadows, collision / query / touch flags, no
   KitRole), welded to the root like the others, with the attribute **`HideInside = true`**. Your `cabins2\tools\cabins2_template.lua`
   as a copy. Sizes equal to the headers within 0.02; say what you measured. From OUTSIDE the built car must be what it was: prove it
   (the two parts' triangles in the car frame = the old Interior's, e.g. by reading both back, or by your outline / pixel method).
2. **`KitCar` (ONE small generic change, staged on systems3's file):** a part with the attribute `HideInside` is hidden in first person
   and gets its own transparency back, exactly as a Glass part is (the same table, the same call; no new function, nothing per frame).
   Say it in the comment beside the glass line and in KitCar's header where the template's attributes are listed. A template without the
   attribute must behave bit for bit as before. Look for every OTHER reader that hides or shows glass for the inside view (search the
   place's scripts: `setInteriorView`, `Material.Glass`, `LocalTransparencyModifier` on car parts, `VisualsV2`, `CameraController`,
   `LocalHide`): list what you looked at; if any other script would have to change, STOP and report, do not change it.
3. **Push** the one script (dry run first; `pre` = systems3's KitCar, kept as `hidebars1\pre_cars2\`).
4. **Measure** from the Solo's row eye with the glass and the frame hidden (real meshes): what opaque thing is still in the picture's
   upper half, the nearest opaque surface to the eye, the road share at pitch -8 and -5 by the modeller's measure if you can reproduce
   it (before: 0.132 / 0.182 with the bars standing in the view). And with the frame SHOWN (outside view): nothing changed.
5. **Checks:** copies of `mounts1\tools\kit_systems_check.lua` and `seats_check.lua` in `hidebars1\tools\` with a new section: on the
   Solo, first person hides the Glass parts AND `CanopyFrame` and puts each one's own transparency back; on every other car the hidden
   set is exactly its Glass parts as before (no `HideInside` anywhere else); the built Solo = mounts1's built Solo but for the split.
   Expected: the 4 known failures stay (3 screen ones, the Solo plate), nothing new. `round6\tools\shop_path_check.lua`: 0 failed.
6. **Re-stand** the three stood Solo cars from the new template (`Screens.Solo_Cabin2`, `Solo_Cabin2_Dummy` with the dummy's tint kept
   (Torso blue (40, 120, 220), Leg / Foot green (60, 170, 90), the rest yellow (245, 205, 48)), `Mounts.Solo_Mounts`), nothing else moved.
7. **Stills** (JPEG, `hidebars1\stills\`): `Solo_fp.jpg` and `Solo_fp_right.jpg` (the row's eye, the game's first-person view, cropped
   to its 16:9 band as before: now with the frame hidden), `Solo_out.jpg` (front three-quarter, the frame shown: unchanged),
   `Solo_cabin.jpg` (from above with the glass hidden but the frame SHOWN, the tinted dummy inside). Look at each and say plainly what
   looks wrong (for example: does the open cockpit now read as too bare, does anything else still stand in the road view).

## Final message
A short summary first, then the full report under a line `===== REPORT.md =====`: the template change (ids, sizes), the outside proof,
the KitCar diff, the other readers you looked at, the push result, the measurements, each check's totals, the stills' full paths with
one honest line each, how to undo in cars2 (the backup + `pre_cars2`), and a port note. State plainly anything not verified.
